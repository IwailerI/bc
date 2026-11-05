package elf

import "core:bytes"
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

Header :: struct #packed {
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
#assert(size_of(Header) == 0x40)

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

ProgramHeaderEntry :: struct #packed {
	type:   PType,
	flags:  bit_set[PFlag;u32le],
	offset: u64le,
	vaddr:  u64le,
	paddr:  u64le,
	filesz: u64le,
	memsz:  u64le,
	align:  u64le,
}
#assert(size_of(ProgramHeaderEntry) == 0x38)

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

SectionHeaderEntry :: struct #packed {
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
#assert(size_of(SectionHeaderEntry) == 0x40)

@(require_results)
parse :: proc(b: []byte, allocator := context.allocator) -> File {
	if len(b) < size_of(Header) {
		panic("elf: truncated header")
	}

	header := (^Header)(raw_data(b))^

	switch {
	case header.magic != MAGIC: panic("elf: wrong magic")
	case header.class != .CLASS64: panic("elf: wrong ei class")
	case header.data != .LITTLE_ENDIAN: panic("elf: wrong data")
	case header.version != 1 || header.version != 1: panic("elf: wrong version")
	case header.eh_size != size_of(Header): panic("elf: wrong header size")
	case header.ph_ent_size > 0 && header.ph_ent_size != size_of(ProgramHeaderEntry):
		panic("elf: wrong program header entry size")
	case header.sh_ent_size > 0 && header.sh_ent_size != size_of(SectionHeaderEntry):
		panic("elf: wrong section header entry size")
	}

	fmt.printfln("Header: %#w", header)

	section_data := b[header.sh_off:][:header.sh_ent_size * header.sh_num]
	raw_sections := slice.reinterpret([]SectionHeaderEntry, section_data)

	program_header_data := b[header.ph_off:][:header.ph_num * header.ph_ent_size]
	raw_program_headers := slice.reinterpret([]ProgramHeaderEntry, program_header_data)

	strtab := raw_sections[header.sh_str_ndx]
	if strtab.type != .STRTAB {
		panic("elf: strtab type is not STRTAB")
	}

	strdata := b[strtab.offset:][:strtab.size]

	sections: []Section = make([]Section, len(raw_sections), allocator)
	for section, idx in raw_sections {
		cname := cstring(raw_data(strdata[section.name:]))
		name := strings.clone_from(cname, allocator = allocator)

		data := slice.clone(b[section.offset:][:section.size], allocator)

		sections[idx] = Section {
			type       = section.type,
			flags      = section.flag,
			addr       = u64(section.addr),
			link       = u32(section.link),
			info       = u32(section.info),
			addr_align = u64(section.addr_align),
			ent_size   = u64(section.ent_size),
			name       = name,
			data       = data,
		}

		if section.type == .RELA && section.ent_size == size_of(Rela64) {
			sections[idx].rela = slice.reinterpret([]Rela64, data)
		}
	}

	program_headers := make([]ProgramHeader, len(raw_program_headers), allocator)

	for prog_header, idx in raw_program_headers {
		data := slice.clone(b[prog_header.offset:][:prog_header.filesz], allocator)

		program_headers[idx] = ProgramHeader {
			type  = prog_header.type,
			flags = prog_header.flags,
			vaddr = u64(prog_header.vaddr),
			paddr = u64(prog_header.paddr),
			memsz = u64(prog_header.memsz),
			align = u64(prog_header.align),
			data  = data,
		}
	}

	return File{header = header, sections = sections, program_headers = program_headers}
}
