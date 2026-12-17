package linker

import "core:fmt"
import "core:log"
import "core:slice"
import "src:elf"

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

@(private)
SecID :: struct {
	section: uint,
	unit:    uint,
}

@(private)
SymID :: struct {
	unit: int, // -1 for global
	data: union {
		string, // object/func/...
		uint, // section
	},
}

@(private)
PAGE :: 0x1000

// link links provided elf relocatable objects.
// Resulting elf file is entirely allocated in the provided allocator.
link :: proc(objs: ..elf.File, allocator := context.allocator) -> elf.File {
	data: [dynamic]Sec
	rodata: [dynamic]Sec
	text: [dynamic]Sec
	bss: [dynamic]Sec
	defer {
		delete(data)
		delete(rodata)
		delete(text)
		delete(bss)
	}

	symbols: [dynamic]Symbol
	defer delete(symbols)

	for obj, unit in objs {
		assert(obj.type == .REL)

		rela_idx: []int = make([]int, len(obj.sections))
		defer delete(rela_idx)

		for &v in rela_idx {
			v = -1
		}

		// find all relocations
		for section, idx in obj.sections {
			for sym, idx in section.symtab {
				if idx == 0 && sym.name == "" {
					continue
				}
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

			case .PROGBITS:
				if section.name == ".note.GNU-stack" {
					if .EXECINSTR in section.flags {
						panic("link: object requests executable stack (too bad)")
					}

					continue
				}

				flags := section.flags

				// MERGE - advisory
				// STRINGS - pure info, we don't care
				flags &~= {.MERGE, .STRINGS}

				switch flags {
				case {.ALLOC, .EXECINSTR}: append(&text, sec)
				case {.ALLOC, .WRITE}: append(&data, sec)
				case {.ALLOC}: append(&rodata, sec)
				case:
					fmt.panicf(
							"link: unsuported flags for PROGBITS section: %v (unit %d, section %q (#%d))",
							section.flags,
							unit,
							section.name,
							idx,
						)
				}

			case: fmt.panicf("link: unsuported section type: %v", section.type)
			}
		}
	}

	START_VADDR :: 0x400000

	vaddr: u64 = START_VADDR

	sec_vaddr: map[SecID]u64
	defer delete(sec_vaddr)

	vaddr = align(vaddr, PAGE)
	for &sec in rodata {
		vaddr = align(vaddr, sec.section.addr_align)
		sec.vaddr = vaddr
		sec_vaddr[{uint(sec.orig_idx), uint(sec.unit)}] = vaddr
		vaddr += max(u64(len(sec.section.data)), sec.section.size)
	}
	vaddr = align(vaddr, PAGE)
	for &sec in data {
		vaddr = align(vaddr, sec.section.addr_align)
		sec.vaddr = vaddr
		sec_vaddr[{uint(sec.orig_idx), uint(sec.unit)}] = vaddr
		vaddr += max(u64(len(sec.section.data)), sec.section.size)
	}
	vaddr = align(vaddr, PAGE)
	for &sec in bss {
		vaddr = align(vaddr, sec.section.addr_align)
		sec.vaddr = vaddr
		sec_vaddr[{uint(sec.orig_idx), uint(sec.unit)}] = vaddr
		vaddr += max(u64(len(sec.section.data)), sec.section.size)
	}
	vaddr = align(vaddr, PAGE)
	for &sec in text {
		vaddr = align(vaddr, sec.section.addr_align)
		sec.vaddr = vaddr
		sec_vaddr[{uint(sec.orig_idx), uint(sec.unit)}] = vaddr
		vaddr += max(u64(len(sec.section.data)), sec.section.size)
	}

	vaddr = align(vaddr, PAGE)
	got_addr := vaddr

	ph := []elf.ProgramHeader {
		{}, // NULL,
		alloc_sec(rodata[:], {.R}, allocator = allocator),
		alloc_sec(data[:], {.R, .W}, allocator = allocator),
		alloc_sec(bss[:], {.R, .W}, has_body = false, allocator = allocator),
		alloc_sec(text[:], {.R, .X}, allocator = allocator),
		{}, // GOT
	}

	// do relocations
	symtab := process_symbols(symbols[:])
	defer delete(symtab)

	got_data: map[SymID]int
	defer delete(got_data)

	relocate(rodata[:], symtab, objs, sec_vaddr, got_addr, &got_data)
	relocate(data[:], symtab, objs, sec_vaddr, got_addr, &got_data)
	relocate(text[:], symtab, objs, sec_vaddr, got_addr, &got_data)

	if len(got_data) == 0 {
		ph = ph[:len(ph) - 1]
	} else {
		got_table: []u64le = make([]u64le, len(got_data), allocator)

		for sym_id, idx in got_data {
			sym := symtab[sym_id]
			vaddr := sec_vaddr[{sym.section_idx, uint(sym.unit)}]

			got_table[idx] = u64le(vaddr + sym.value)
		}

		ph[len(ph) - 1] = {
			align = PAGE,
			data  = slice.reinterpret([]byte, got_table),
			flags = {.R},
			type  = .LOAD,
			vaddr = got_addr,
		}
	}

	ph = slice.clone(ph, allocator)

	// find entrypoint
	entrypoint, found_entry := symtab[{unit = -1, data = "_entrypoint"}]
	if !found_entry {
		panic("linker: no _entrypoint")
	}

	entrypoint_vaddr := sec_vaddr[{section = entrypoint.section_idx, unit = uint(entrypoint.unit)}]

	return {
		header = elf.Header {
			os_abi = .SYSTEM_V,
			type = .EXEC,
			machine = .AMD_x86_64,
			version = 1,
			entry = u64(entrypoint_vaddr),
		},
		program_headers = ph,
	}
}

@(private)
relocate :: proc(
	secs: []Sec,
	symtab: map[SymID]Symbol,
	objs: []elf.File,
	section_vaddr: map[SecID]u64,
	got_base_vaddr: u64,
	got: ^map[SymID]int,
) {
	for sec in secs {
		if len(sec.relocs) == 0 {
			continue
		}

		localsymtab := objs[sec.unit].sections[sec.rela_symtab].symtab

		for reloc in sec.relocs {
			sym := localsymtab[reloc.sym]

			verbose := reloc.addend == 0x14c
			l := context.logger
			if !verbose {
				l = {}
			}
			context.logger = l

			id := symid(Symbol{symbol = sym, unit = sec.unit})
			assert(id.data != nil)

			globalsym, found := symtab[id]
			assert(found)

			s := i64(
				section_vaddr[SecID{section = globalsym.section_idx, unit = uint(globalsym.unit)}] + globalsym.value,
			)

			got_s: i64
			if elf.rela_requires_got(reloc.type) {
				assert(sym.type != .SECTION)

				idx, ok := got[id]
				if !ok {
					idx = len(got)
					got[id] = idx
				}

				got_s = i64(got_base_vaddr) + i64(idx) * 8
			}

			p := i64(sec.vaddr + reloc.offset)

			dst := sec.buf[reloc.offset:]
			elf.do_rela(reloc, raw_data(dst), s, p, got_s)
		}
	}
}

@(private)
process_symbols :: proc(syms: []Symbol) -> map[SymID]Symbol {
	res: map[SymID]Symbol

	undef: map[SymID]struct{}
	defer delete(undef)

	for sym in syms {
		id := symid(sym)
		if id.data == nil {
			continue
		}

		assert(sym.visibility == .DEFAULT)
		assert(sym.bind in bit_set[elf.SymbolBinding]{.GLOBAL, .LOCAL})
		fmt.assertf(id.data != "", "symbol has no name: sym=%w", sym)

		switch sym.section_idx {
		case elf.SECTION_UNDEF: undef[id] = {}
		case elf.SECTION_ABS: res[id] = sym
		case elf.SECTION_COMMON, elf.SECTION_LORESERVE ..= elf.SECTION_HIRESERVE:
			panic("linker: symbol has some resolved section index that is not supported")
		case:
			if _, already_defined := res[id]; already_defined {
				fmt.panicf("linker: symbol %d (unit %d) defined multiple times", id.data, id.unit)
			}

			res[id] = sym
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

@(private)
symid :: proc(s: Symbol) -> (id: SymID) {
	id.unit = s.unit if s.bind == .LOCAL else -1

	switch s.type {
	case .NOTYPE, .OBJECT, .FUNC, .COMMON, .TLS: id.data = s.name
	case .SECTION: id.data = s.section_idx
	case .FILE: id.data = nil
	}

	return id
}

@(private)
align :: proc(addr: u64, alignment: u64) -> u64 {
	assert(alignment & (alignment - 1) == 0)

	if alignment <= 1 || addr & (alignment - 1) == 0 { return addr }
	return addr &~ (alignment - 1) + alignment
}

@(private)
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

@(private)
alloc_sec :: proc(
	s: []Sec,
	flags: bit_set[elf.PFlag],
	align: u64 = PAGE,
	has_body := true,
	allocator := context.allocator,
) -> elf.ProgramHeader {
	if len(s) == 0 {
		return {}
	}

	base_vaddr := s[0].vaddr

	total_size := sec_size(s[:])
	bytes: []byte
	if has_body {
		bytes = make([]byte, total_size, allocator)
	}

	for &section in s {
		size := sec_size({section})

		if has_body {
			section.buf = bytes[section.vaddr - base_vaddr:][:size]
			copy(section.buf, section.section.data)
		}
	}

	return {type = .LOAD, flags = flags, memsz = total_size, data = bytes, vaddr = base_vaddr, align = align}
}
