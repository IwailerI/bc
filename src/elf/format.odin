package elf

import "base:intrinsics"
import "base:runtime"
import "core:log"
import "core:slice"

format :: proc(f: File) -> []byte {
	dst: [dynamic]byte = make([dynamic]byte, 0, 10 << 10)

	n_sections := len(f.sections) + 1 // +strtab
	assert(len(f.sections) == 0 || f.sections[0].type == .NULL)

	EH_OFF :: 0
	PH_OFF :: EH_OFF + size_of(RawHeader)
	SH_OFF := PH_OFF + size_of(RawProgramHeader) * len(f.program_headers)
	HEADERS_SIZE := SH_OFF + size_of(RawSectionHeader) * n_sections

	resize_log(&dst, HEADERS_SIZE)

	{
		header := get_ptr(dst, EH_OFF, RawHeader)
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
			sh_str_ndx    = SECTION_UNDEF,
		}

		if len(f.program_headers) > 0 {
			header.ph_ent_size = size_of(RawProgramHeader)
			header.ph_num = u16le(len(f.program_headers))
			header.ph_off = PH_OFF
		}
	}

	for ph, idx in f.program_headers {
		start, end: u64
		{
			raw := &get_slice(dst, PH_OFF, RawProgramHeader)[idx]

			a := max(ph.align, 1)
			assert(ph.vaddr % a == 0)
			start = align(u64(len(dst)), a)
			end = start + u64(len(ph.data))

			raw^ = {
				align  = u64le(ph.align),
				filesz = u64le(len(ph.data)),
				flags  = transmute_bitsets(ph.flags, bit_set[PFlag;u32le]),
				memsz  = u64le(max(ph.memsz, u64(len(ph.data)))),
				offset = u64le(start) if len(ph.data) > 0 else 0,
				paddr  = u64le(ph.paddr),
				type   = ph.type,
				vaddr  = u64le(ph.vaddr),
			}
		}

		resize_log(&dst, int(end))

		buf := dst[start:end]
		n := copy(buf, ph.data)
		assert(n == len(ph.data))
	}

	if len(f.sections) > 0 {
		stab := string_tab_make()
		defer string_tab_destroy(stab)

		scratch: [dynamic]byte
		defer delete(scratch)

		assert(len(f.sections) == 0 || f.sections[0].type == .NULL, "want null section")

		section_count := len(f.sections) + 1 // + strtab
		strtab_idx := section_count - 1
		next_section_idx := 0

		for sh, idx in f.sections {
			cur_idx := next_section_idx; next_section_idx += 1
			get_slice(dst, SH_OFF, RawSectionHeader)[cur_idx] = {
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

			assert(
				int(len(sh.rela) > 0) + int(len(sh.symtab) > 0) <= 1,
				"a single section cannot contain both rela and symtab",
			)

			data: []byte

			switch {
			case len(sh.rela) > 0 || (sh.type == .RELA && len(sh.data) == 0):
				get_slice(dst, SH_OFF, RawSectionHeader)[cur_idx].ent_size = size_of(Rela64)
				data = slice.reinterpret([]byte, sh.rela)

			case len(sh.symtab) > 0:
				sym_count := len(sh.symtab)
				first_sym := 0
				if sh.symtab[0] != {} {
					sym_count = len(sh.symtab) + 1
					first_sym = 1
				}

				{
					raw := &get_slice(dst, SH_OFF, RawSectionHeader)[cur_idx]
					raw.link = u32le(strtab_idx)
					raw.ent_size = size_of(RawSymbol)
				}

				resize_log(&scratch, size_of(RawSymbol) * sym_count)
				syms := ([^]RawSymbol)(raw_data(scratch))

				local_count: int

				syms[0] = {}

				for sym, idx in sh.symtab {
					raw := &syms[idx + first_sym]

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

				get_slice(dst, SH_OFF, RawSectionHeader)[cur_idx].info = u32le(local_count)

				data = scratch[:]

			case: // fallback to raw bytes passed
					data = sh.data
			}

			get_slice(dst, SH_OFF, RawSectionHeader)[cur_idx].size = u64le(max(sh.size, u64(len(data))))
			resize_log(&dst, len(dst) + len(data))
			buf := dst[len(dst) - len(data):]
			copy(buf, data)
		}

		strtab_name := string_tab_get(&stab, ".strtab")
		stab_offset := len(dst)
		resize_log(&dst, len(dst) + int(stab.size))
		stab_buf := dst[len(dst) - int(stab.size):]
		string_tab_write(stab, stab_buf)

		get_slice(dst, SH_OFF, RawSectionHeader)[strtab_idx] = {
			offset     = u64le(stab_offset),
			flag       = {.STRINGS},
			name       = u32le(strtab_name),
			size       = u64le(stab.size),
			type       = .STRTAB,
			addr_align = 1,
		}

		{
			header := get_ptr(dst, EH_OFF, RawHeader)
			header.sh_ent_size = size_of(RawSectionHeader)
			header.sh_num = u16le(section_count)
			header.sh_off = u64le(SH_OFF)
			header.sh_str_ndx = u16le(strtab_idx)
		}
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

	reserve(s, max(0, cap(s) * 2, n))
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

align :: proc(addr: u64, alignment: u64) -> u64 {
	assert(alignment & (alignment - 1) == 0)

	if alignment <= 1 || addr & (alignment - 1) == 0 { return addr }
	return addr &~ (alignment - 1) + alignment
}

@(private)
get_ptr :: proc(buf: [dynamic]byte, #any_int off: int, $T: typeid) -> ^T where align_of(T) == 1 {
	s := buf[off:][:size_of(T)]
	return cast(^T)raw_data(s)
}

@(private)
get_slice :: proc(buf: [dynamic]byte, #any_int off: int, $T: typeid) -> []T where align_of(T) == 1 {
	s := buf[off:]
	return slice.reinterpret([]T, s)
}
