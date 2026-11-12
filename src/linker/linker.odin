package linker

import "core:fmt"
import "core:log"
import "core:slice"
import "src:elf"

Entrypoint :: struct {
	unit:    int,
	section: int,
	offset:  u64,
}

@(private)
Sec :: struct {
	unit:        int, // unit where the section comes from
	section:     elf.Section,
	relocs:      []elf.Rela64,
	rela_symtab: int,
	orig_idx:    int,

	// filled later
	vaddr:       u64,
	buf:         []byte,
}

@(private)
Symbol :: struct {
	using symbol: elf.Symbol,
	unit:         int,
}

link :: proc(objs: ..elf.File) -> elf.File {
	data: [dynamic]Sec
	rodata: [dynamic]Sec
	text: [dynamic]Sec
	bss: [dynamic]Sec

	symbols: [dynamic]Symbol

	for obj, unit in objs {
		assert(obj.type == .REL)

		rela_idx: []int = make([]int, len(obj.sections))
		defer delete(rela_idx)

		for &v in rela_idx {
			v = -1
		}

		// find all relocations
		for section, idx in obj.sections {
			for sym in section.symtab {
				append(&symbols, {symbol = sym, unit = unit})
			}

			if section.type != .RELA {
				continue
			}

			rela_idx[section.info] = idx
		}

		for section, idx in obj.sections {
			found_rela: []elf.Rela64
			found_rela_symtab: int

			if rela_idx[idx] != -1 {
				rela := obj.sections[rela_idx[idx]]
				found_rela = rela.rela
				found_rela_symtab = int(rela.link)
			}
			sec := Sec {
				unit        = unit,
				section     = section,
				relocs      = found_rela,
				rela_symtab = found_rela_symtab,
				orig_idx    = idx,
			}

			#partial switch section.type {
			case .NULL, .STRTAB, .SYMTAB, .RELA, .NOTE, .X86_64_UNWIND: continue
			case .NOBITS:
				assert(section.flags == {.ALLOC, .WRITE})
				append(&bss, sec)

			case .PROGBITS: switch section.flags {
					case {.ALLOC, .EXECINSTR}: append(&text, sec)
					case {.ALLOC, .WRITE}: append(&data, sec)
					case {.ALLOC}: append(&rodata, sec)
					case: fmt.panicf("link: unsuported flags for PROGBITS section: %v", section.flags)
					}

			case: fmt.panicf("link: unsuported section type: %v", section.type)

			}
		}

	}

	START_VADDR :: 0x400000

	vaddr: u64 = START_VADDR

	for &sec in rodata {
		vaddr = align(vaddr, sec.section.addr_align)
		sec.vaddr = vaddr
		vaddr += max(u64(len(sec.section.data)), sec.section.size)
	}
	for &sec in data {
		vaddr = align(vaddr, sec.section.addr_align)
		sec.vaddr = vaddr
		vaddr += max(u64(len(sec.section.data)), sec.section.size)
	}
	for &sec in bss {
		vaddr = align(vaddr, sec.section.addr_align)
		sec.vaddr = vaddr
		vaddr += max(u64(len(sec.section.data)), sec.section.size)
	}
	for &sec in text {
		vaddr = align(vaddr, sec.section.addr_align)
		sec.vaddr = vaddr
		vaddr += max(u64(len(sec.section.data)), sec.section.size)
	}

	got_addr := vaddr
	ph := slice.clone(
	[]elf.ProgramHeader {
		{}, // NULL,
		alloc_sec(rodata[:], {.R}),
		alloc_sec(data[:], {.R, .W}),
		alloc_sec(bss[:], {.R, .W}, has_body = false),
		alloc_sec(text[:], {.X}),
		// TODO: GOT table
	},
	)

	symtab := process_symbols(symbols[:])

	// build GOT table
	// apply relocations
	// TODO: relocations :(

	// find entrypoint (prob symbol _entry or such)
	entrypoint, found_entry := symtab[{unit = -1, name = "_entrypoint"}]
	if !found_entry {
		panic("linker: entrypoint undefined")
	}

	entry_vaddr := max(u64)

	// scan .text for such section
	for sec in text {
		if sec.unit == entrypoint.unit && uint(sec.orig_idx) == entrypoint.section_idx {
			entry_vaddr = sec.vaddr + entrypoint.value
			break
		}
	}

	entrypoint_vaddr := objs[entrypoint.unit].sections[entrypoint.section_idx]

	return {
		header = elf.Header{os_abi = .SYSTEM_V, type = .EXEC, machine = .AMD_x86_64, version = 1, entry = entry_vaddr},
		program_headers = ph,
	}
}

SymID :: struct {
	unit: int, // -1 for global
	name: string,
}

process_symbols :: proc(syms: []Symbol) -> map[SymID]Symbol {
	res: map[SymID]Symbol

	undef: map[SymID]struct{}
	defer delete(undef)

	for sym in syms {
		id := SymID {
			name = sym.name,
			unit = sym.unit if sym.bind == .LOCAL else -1,
		}

		assert(sym.visibility == .DEFAULT)
		assert(sym.bind in bit_set[elf.SymbolBinding]{.GLOBAL, .LOCAL})

		switch sym.section_idx {
		case elf.SECTION_UNDEF: undef[id] = {}
		case elf.SECTION_ABS: res[id] = sym
		case elf.SECTION_COMMON, elf.SECTION_LORESERVE ..= elf.SECTION_HIRESERVE:
			panic("linker: symbol has some resolved section index that is not supported")
		case: res[id] = sym
		}
	}

	for key in res {
		delete_key(&undef, key)
	}

	if len(undef) > 0 {
		for s in undef {
			log.errorf("linker: symbol %w is not defined", s)
		}
		panic("linker: some symbols undefined")
	}

	return res
}

align :: proc(addr: u64, alignment: u64) -> u64 {
	assert(alignment & (alignment - 1) == 0)

	if alignment <= 1 || addr & (alignment - 1) == 0 { return addr }
	return addr &~ (alignment - 1) + alignment
}

sec_size :: proc(s: []Sec) -> u64 {
	if len(s) == 0 {
		return 0
	}

	first := s[0]
	last := s[len(s) - 1]

	first_addr := first.vaddr
	last_addr := last.vaddr + max(u64(len(last.buf)), last.section.size, u64(len(last.section.data)))

	res := last_addr - first_addr
	assert(res <= last_addr)

	return res
}

alloc_sec :: proc(s: []Sec, flags: bit_set[elf.PFlag], has_body := true) -> elf.ProgramHeader {
	if len(s) == 0 {
		return {}
	}

	base_vaddr := s[0].vaddr

	total_size := sec_size(s[:])
	bytes: []byte
	if has_body {
		bytes = make([]byte, total_size)
	}

	for &section in s {
		size := sec_size({section})

		if has_body {
			section.buf = bytes[section.vaddr - base_vaddr:size]
			copy(section.buf, section.section.data)
		}
	}

	return {type = .LOAD, flags = flags, memsz = total_size, data = bytes, vaddr = base_vaddr}
}
