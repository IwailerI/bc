package elf

import "base:intrinsics"
import "base:runtime"
import "core:log"
import "core:slice"

format :: proc(f: File) -> []byte {
	dst: [dynamic]byte = make([dynamic]byte, 0, 10 << 10)

	EH_OFF :: 0
	PH_OFF :: EH_OFF + size_of(RawHeader)
	SH_OFF := PH_OFF + size_of(RawProgramHeader) * len(f.program_headers)
	HEADERS_SIZE := SH_OFF + size_of(RawSectionHeader) * (len(f.sections) + 1)

	resize_log(&dst, HEADERS_SIZE)

	header := cast(^RawHeader)raw_data(dst[EH_OFF:])
	program_headers := cast([^]RawProgramHeader)raw_data(dst[PH_OFF:])
	sections := cast([^]RawSectionHeader)raw_data(dst[SH_OFF:])

	header^ = RawHeader {
		os_abi        = f.os_abi,
		abi_version   = f.abi_version,
		type          = f.type,
		machine       = f.machine,
		version       = u32le(f.version),
		entry         = u64le(f.entry),
		flags         = u32le(f.flags),
		magic         = MAGIC,
		class         = .CLASS64,
		data          = .LITTLE_ENDIAN,
		magic_version = 1,
		eh_size       = size_of(RawHeader),
		sh_ent_size   = u16le(size_of(RawSectionHeader)),
		sh_num        = u16le(len(f.sections)) + 1,
		sh_str_ndx    = u16le(len(f.sections)),
		sh_off        = u64le(SH_OFF),
		ph_ent_size   = size_of(RawProgramHeader),
		ph_num        = u16le(len(f.program_headers)),
		ph_off        = PH_OFF if len(f.program_headers) > 0 else 0,
	}

	for ph, idx in f.program_headers {
		raw := &program_headers[idx]

		raw^ = {
			align  = u64le(ph.align),
			filesz = u64le(len(ph.data)),
			flags  = transmute_bitsets(ph.flags, bit_set[PFlag;u32le]),
			memsz  = u64le(max(ph.memsz, u64(len(ph.data)))),
			offset = u64le(len(dst)) if len(ph.data) > 0 else 0,
			paddr  = u64le(ph.paddr),
			type   = ph.type,
			vaddr  = u64le(ph.vaddr),
		}

		resize_log(&dst, len(dst) + len(ph.data))

		buf := dst[len(dst) - len(ph.data):]
		n := copy(buf, ph.data)
		assert(n == len(ph.data))
	}

	stab := string_tab_make()
	defer string_tab_destroy(stab)

	scratch: [dynamic]byte
	defer delete(scratch)

	for sh, idx in f.sections {
		raw := &sections[idx]

		raw^ = {
			name       = u32le(string_tab_get(&stab, sh.name)),
			type       = sh.type,
			flag       = transmute_bitsets(sh.flags, bit_set[SHFlag;u64le]),
			addr       = u64le(sh.addr),
			link       = u32le(sh.link),
			info       = u32le(sh.info),
			addr_align = u64le(sh.addr_align),
			ent_size   = u64le(sh.ent_size),
			offset     = u64le(len(dst)),
		}

		assert(int(len(sh.rela) > 0) + int(len(sh.symtab) > 0) <= 1)

		data: []byte

		log.debugf("considering section %d", idx)
		switch {
		case len(sh.rela) > 0 || (sh.type == .RELA && len(sh.data) == 0):
			raw.ent_size = size_of(Rela64)
			log.debugf("section %d is rela and has ent_size=%d", idx, raw.ent_size)
			data = slice.reinterpret([]byte, sh.rela)

		case len(sh.symtab) > 0:
			raw.link = u32le(len(f.sections))
			raw.ent_size = size_of(RawSymbol)

			resize_log(&scratch, size_of(RawSymbol) * len(sh.symtab))
			syms := ([^]RawSymbol)(raw_data(scratch))

			local_count: int

			for sym, idx in sh.symtab {
				raw := &syms[idx]

				local_count += int(sym.bind == .LOCAL)

				raw^ = {
					name       = u32le(string_tab_get(&stab, sym.name)),
					type       = sym.type,
					bind       = sym.bind,
					visibility = sym.visibility,
					shndx      = u16le(sym.section_idx),
					value      = u64le(sym.value),
					size       = u64le(sym.size),
				}
			}

			raw.info = u32le(local_count)

			data = scratch[:]

		case: // fallback to raw bytes passed
				data = sh.data
		}

		raw.size = u64le(len(data))
		resize_log(&dst, len(dst) + len(data))
		buf := dst[len(dst) - len(data):]
		copy(buf, data)
	}

	strtab_name := string_tab_get(&stab, ".strtab")

	stab_offset := len(dst)
	resize_log(&dst, len(dst) + int(stab.size))
	stab_buf := dst[len(dst) - int(stab.size):]

	string_tab_write(stab, stab_buf)

	sections[len(f.sections)] = {
		offset     = u64le(stab_offset),
		flag       = {.STRINGS},
		name       = u32le(strtab_name),
		size       = u64le(stab.size),
		type       = .STRTAB,
		addr_align = 1,
	}

	return dst[:]
}

@(private)
resize_log :: proc(s: ^($S/[dynamic]byte), n: int) {
	reserve_log(s, n)
	resize(s, n)

}

@(private)
reserve_log :: proc(s: ^($S/[dynamic]byte), n: int) {
	assert(n >= 0)

	if cap(s) >= n {
		return
	}

	reserve(s, max(cap(s) * 2, n))
}

// private, noone deserves to sit this mess
@(private)
transmute_bitsets :: proc(
	src: $SRC,
	$DST: typeid,
) -> DST where intrinsics.type_bit_set_elem_type(SRC) ==
	intrinsics.type_bit_set_elem_type(DST),
	intrinsics.type_is_integer(intrinsics.type_bit_set_underlying_type(SRC)),
	intrinsics.type_is_integer(intrinsics.type_bit_set_underlying_type(DST)) {

	U_SRC :: intrinsics.type_bit_set_underlying_type(SRC)
	U_DST :: intrinsics.type_bit_set_underlying_type(DST)

	src := transmute(U_SRC)src

	dst := U_DST(src)

	return transmute(DST)dst
}

StringTabBuilder :: struct {
	data: map[string]uint,
	size: uint,
}

string_tab_make :: proc() -> StringTabBuilder {
	s: StringTabBuilder
	s.size = 1
	s.data[""] = 0
	return s
}

string_tab_get :: proc(b: ^StringTabBuilder, s: string) -> uint {
	assert(!slice.contains(transmute([]byte)s, 0))

	if idx, ok := b.data[s]; ok {
		return idx
	}

	off := b.size
	b.size += uint(len(s)) + 1

	b.data[s] = off

	return off
}

string_tab_write :: proc(b: StringTabBuilder, dst: []byte) {
	assert(uint(len(dst)) >= b.size)

	for s, offset in b.data {
		copy(dst[offset:], s)
		dst[offset + uint(len(s))] = 0
	}
}

string_tab_destroy :: proc(b: StringTabBuilder) {
	delete(b.data)
}
