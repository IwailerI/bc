package elf

import "core:fmt"
import "core:slice"
import "core:strings"

MAGIC: [4]byte = "\x7fELF"

EIClass :: enum u8 {
	INVALID,
	CLASS32,
	CLASS64,
}

EIData :: enum u8 {
	INVALID,
	LITTLE_ENDIAN,
	BIG_ENDIAN,
}

EIOSABI :: enum u8 {
	SYSTEM_V       = 0,
	HP_UX          = 1,
	NET_BSD        = 2,
	LINUX          = 3,
	GNU_HURD       = 4,
	SOLARIS        = 6,
	AIX            = 7,
	IRIX           = 8,
	FREE_BSD       = 9,
	TRU64          = 0xa,
	NOVELL_MODESTO = 0xb,
	OPEN_BSD       = 0xc,
	OPEN_VMS       = 0xd,
	NONSTOP_KERNEL = 0xe,
	AROS           = 0xf,
	FENIX_OS       = 0x10,
	NUXI_CLOUD_ABI = 0x11,
	OPEN_VOS       = 0x12,
}

EType :: enum u16le {
	NONE,
	REL,
	EXEC,
	DYN,
	CORE,
}

EMachine :: enum u16le {
	NONE       = 0,
	X86        = 3,
	AMD_x86_64 = 0x3e,
	ARM        = 0x28,
	ARM64      = 0xb7,
	RISCV      = 0xf3,
}

RawHeader :: struct #packed {
	magic:         [4]byte `fmt:"s"`,
	class:         EIClass,
	data:          EIData,
	magic_version: byte,
	os_abi:        EIOSABI,
	abi_version:   byte,
	_:             [7]byte `fmt:"-"`,
	type:          EType,
	machine:       EMachine,
	version:       u32le,
	entry:         u64le,
	ph_off:        u64le,
	sh_off:        u64le,
	flags:         u32le,
	eh_size:       u16le,
	ph_ent_size:   u16le,
	ph_num:        u16le,
	sh_ent_size:   u16le,
	sh_num:        u16le,
	sh_str_ndx:    u16le,
}
#assert(size_of(RawHeader) == 0x40)

PType :: enum u32le {
	NULL,
	LOAD,
	DYNAMIC,
	INTERP,
	NOTE,
	SHLIB,
	PHDR,
	TLS,
}

PFlag :: enum {
	X,
	W,
	R,
}

RawProgramHeader :: struct #packed {
	type:   PType,
	flags:  bit_set[PFlag;u32le],
	offset: u64le,
	vaddr:  u64le,
	paddr:  u64le,
	filesz: u64le,
	memsz:  u64le,
	align:  u64le,
}
#assert(size_of(RawProgramHeader) == 0x38)

SHType :: enum u32le {
	NULL          = 0,
	PROGBITS      = 1,
	SYMTAB        = 2,
	STRTAB        = 3,
	RELA          = 4,
	HASH          = 5,
	DYNAMIC       = 6,
	NOTE          = 7,
	NOBITS        = 8,
	REL           = 9,
	SHLIB         = 0xa,
	DYNSYM        = 0xb,
	INIT_ARRAY    = 0xe,
	FINI_ARRAY    = 0xf,
	PREINIT_ARRAT = 0x10,
	GROUP         = 0x11,
	SYNTAB_SHNDX  = 0x12,
	NUM           = 0x13,
	X86_64_UNWIND = 0x70000001,
}

SHFlag :: enum {
	WRITE,
	ALLOC,
	EXECINSTR,
	_,
	MERGE,
	STRINGS,
	INFO_LINK,
	LINK_ORDER,
	OS_NONCONFORMING,
	GROUP,
	TLS,
}

RawSectionHeader :: struct #packed {
	name:       u32le,
	type:       SHType,
	flag:       bit_set[SHFlag;u64le],
	addr:       u64le,
	offset:     u64le,
	size:       u64le,
	link:       u32le,
	info:       u32le,
	addr_align: u64le,
	ent_size:   u64le,
}
#assert(size_of(RawSectionHeader) == 0x40)

@(require_results)
parse :: proc(b: []byte, allocator := context.allocator) -> File {
	if len(b) < size_of(RawHeader) {
		panic("elf: truncated header")
	}

	raw_header := (^RawHeader)(raw_data(b))^

	switch {
	case raw_header.magic != MAGIC: panic("elf: wrong magic")
	case raw_header.class != .CLASS64: panic("elf: wrong ei class")
	case raw_header.data != .LITTLE_ENDIAN: panic("elf: wrong data")
	case raw_header.version != 1 || raw_header.version != 1: panic("elf: wrong version")
	case raw_header.eh_size != size_of(RawHeader): panic("elf: wrong header size")
	case raw_header.ph_ent_size > 0 && raw_header.ph_ent_size != size_of(RawProgramHeader):
		panic("elf: wrong program header entry size")
	case raw_header.sh_ent_size > 0 && raw_header.sh_ent_size != size_of(RawSectionHeader):
		panic("elf: wrong section header entry size")
	}

	fmt.printfln("Header: %#w", raw_header)

	section_data := b[raw_header.sh_off:][:raw_header.sh_ent_size * raw_header.sh_num]
	raw_sections := slice.reinterpret([]RawSectionHeader, section_data)

	program_header_data := b[raw_header.ph_off:][:raw_header.ph_num * raw_header.ph_ent_size]
	raw_program_headers := slice.reinterpret([]RawProgramHeader, program_header_data)

	strtab := raw_sections[raw_header.sh_str_ndx]
	if strtab.type != .STRTAB {
		panic("elf: strtab type is not STRTAB")
	}

	strdata := b[strtab.offset:][:strtab.size]

	sections: []Section = make([]Section, len(raw_sections), allocator)
	for section, idx in raw_sections {
		cname := cstring(raw_data(strdata[section.name:]))
		name := strings.clone_from(cname, allocator)

		data: []byte

		if section.type != .NOBITS {
			data = slice.clone(b[section.offset:][:section.size], allocator)
		}

		sections[idx] = Section {
			type       = section.type,
			flags      = section.flag,
			addr       = u64(section.addr),
			link       = u32(section.link),
			info       = u32(section.info),
			addr_align = u64(section.addr_align),
			ent_size   = u64(section.ent_size),
			size       = u64(section.size),
			name       = name,
			data       = data,
		}

		if section.type == .RELA && section.ent_size == size_of(Rela64) {
			sections[idx].rela = slice.reinterpret([]Rela64, data)
		}

		if section.type == .SYMTAB && section.ent_size == size_of(RawSymbol) {
			rawsyms := slice.reinterpret([]RawSymbol, data)
			syms: []Symbol = make([]Symbol, len(rawsyms), allocator)

			for sym, idx in rawsyms {
				cname := cstring(raw_data(strdata[sym.name:]))
				name := strings.clone_from(cname, allocator)

				syms[idx] = Symbol {
					name        = name,
					type        = sym.type,
					bind        = sym.bind,
					visibility  = sym.visibility,
					section_idx = uint(sym.shndx),
					value       = u64(sym.value),
					size        = u64(sym.size),
				}
			}

			sections[idx].symtab = syms
		}
	}

	program_headers := make([]ProgramHeader, len(raw_program_headers), allocator)

	for prog_header, idx in raw_program_headers {
		data := slice.clone(b[prog_header.offset:][:prog_header.filesz], allocator)

		program_headers[idx] = ProgramHeader {
			type  = prog_header.type,
			flags = transmute_bitsets(prog_header.flags, bit_set[PFlag]),
			vaddr = u64(prog_header.vaddr),
			paddr = u64(prog_header.paddr),
			memsz = u64(prog_header.memsz),
			align = u64(prog_header.align),
			data  = data,
		}
	}

	header := Header {
		os_abi      = raw_header.os_abi,
		abi_version = raw_header.abi_version,
		type        = raw_header.type,
		machine     = raw_header.machine,
		version     = u32(raw_header.version),
		entry       = u64(raw_header.entry),
		flags       = u32(raw_header.flags),
	}

	return File{header = header, sections = sections, program_headers = program_headers}
}
