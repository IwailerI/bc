package x86

import "core:fmt"
import "core:log"
import "core:mem"
import vmem "core:mem/virtual"
import "core:rexcode/isa/x86"
import "core:slice"
import "src:elf"
import "src:ir"

make_elf :: proc(s: CompilerState) -> (file: elf.File, underlying: vmem.Arena, err: Error) {
	vmem.arena_init_growing(&underlying) or_return
	defer if err != nil {
		vmem.arena_destroy(&underlying)
	}

	arena_alloc := vmem.arena_allocator(&underlying)

	Section :: enum {
		NULL,
		GNU_STACK,
		TEXT,
		RELA_TEXT,
		DATA,
		RELA_DATA,
		BSS,
		SYMTAB,
	}

	EMPTY_SECTION :: elf.Section {
		name = ".empty",
		type = .NOTE,
	}

	sh := [Section]elf.Section {
		.NULL = {},
		.GNU_STACK = {name = ".note.GNU-stack", type = .PROGBITS, flags = {}},
		.TEXT ..= .SYMTAB = EMPTY_SECTION,
	}

	Sym :: struct {
		id:   ir.Global,
		name: string,
		idx:  int,
		size: u64,
	}

	symbols: map[u32]Sym
	defer delete(symbols)

	symtab: []elf.Symbol

	bss_size: u64 = 0

	{ 	// .symtab
		next_sym_idx: int = 1 // NULL is reserved

		for data in s.unit.data {
			global := s.globals[data.id]

			symbols[global.label] = Sym {
				id   = data.id,
				idx  = next_sym_idx,
				size = max(u64(data.size), u64(len(data.data))) * 8,
				name = fmt.aprintf("$%d", data.id, allocator = arena_alloc),
			}

			next_sym_idx += 1
		}

		argv_id: ir.Global
		for ext in s.unit.external {
			global := s.globals[ext.id]

			symbols[global.label] = Sym {
				id   = ext.id,
				idx  = next_sym_idx,
				name = ext.name,
			}

			next_sym_idx += 1

			if ext.name == "argv" {
				argv_id = ext.id
			}
		}

		// symbols (includes NULL) + _entrypoint + reserved
		symtab = make([]elf.Symbol, next_sym_idx + len(ReservedSymbol) + 1, arena_alloc)

		sh[.SYMTAB] = {
			name       = ".symtab",
			type       = .SYMTAB,
			symtab     = symtab,
			addr_align = 8,
		}

		for _, sym in symbols {
			global := s.globals[sym.id]
			switch {
			case sym.id == argv_id: symtab[sym.idx] = {
						name = "argv",
						type = .OBJECT,
						bind = .GLOBAL,
					}
			case global.type == .DATA: symtab[sym.idx] = {
						name        = sym.name,
						size        = sym.size,
						type        = .OBJECT,
						bind        = .LOCAL,
						section_idx = uint(Section.DATA),
					}
			case global.type == .EXTERNAL_FUNC: symtab[sym.idx] = {
						name = sym.name,
						size = sym.size,
						type = .FUNC,
						bind = .GLOBAL,
					}
			case: fmt.panicf("backend.x86: bad symbol: %w, %w", sym, global)
			}
		}
	}

	// fill entrypoint symbol
	symtab[len(symtab) - 1] = {
		name        = "_entrypoint",
		bind        = .GLOBAL,
		section_idx = uint(Section.TEXT),
		value       = u64(s.label_buf[s.entry_label]),
		type        = .FUNC,
	}

	// fill reserved symbols
	symtab[len(symtab) - 2] = {
		name = "__b_runtime_init_finish",
		bind = .GLOBAL,
		type = .FUNC,
	}
	symbols[s.reserved_labels[.RUNTIME_INIT_FINISH]] = {
		id   = s.reserved_offset + ir.Global(ReservedSymbol.RUNTIME_INIT_FINISH),
		name = "__b_runtimie_init_finish",
		idx  = len(symtab) - 2,
	}
	symtab[len(symtab) - 3] = {
		name = "__b_runtime_init_argv",
		bind = .GLOBAL,
		type = .FUNC,
	}
	symbols[s.reserved_labels[.RUNTIME_INIT_ARGV]] = {
		id   = s.reserved_offset + ir.Global(ReservedSymbol.RUNTIME_INIT_ARGV),
		name = "__b_runtimie_init_argv",
		idx  = len(symtab) - 3,
	}

	{ 	// .text + .rela.text
		max_size := x86.encode_max_code_size(s.instr_buf[:])

		code := vmem.arena_alloc(&underlying, uint(max_size), 1) or_return

		relocs: [dynamic]x86.Relocation
		defer delete(relocs)

		errs: [dynamic]x86.Error
		code_size, ok := x86.encode(s.instr_buf[:], s.label_buf[:], code, &relocs, &errs, base_address = 0xfac00000000)
		if !ok || len(errs) > 0 {
			for err in errs {
				log.errorf("backend.x86: encoder error: %w", err)
			}
			fmt.panicf("backend.x86: encoder errors (showing 1 of %d): %w", len(errs), errs[0])
		}
		delete(errs)

		{
			// Since this was the last allocation in the arena, we can resize it.
			new_ptr, err := mem.resize(raw_data(code), len(code), int(code_size), allocator = arena_alloc)
			assert(err == nil)
			code = slice.from_ptr(([^]byte)(new_ptr), int(code_size))
		}

		sh[.TEXT] = {
			name       = ".text",
			type       = .PROGBITS,
			flags      = {.ALLOC, .EXECINSTR},
			data       = code,
			addr_align = 16,
		}

		@(static, rodata)
		relocation_types := [x86.Relocation_Type]elf.RelaType {
			.NONE  = .NONE,
			.REL8  = .NONE,
			.REL32 = .PC_REL32,
			.ABS32 = .ABS32,
			.ABS64 = .ABS64,
		}

		@(static, rodata)
		addend_adjustment := [x86.Relocation_Type]i64 {
			.NONE  = 0,
			.REL8  = 0,
			.ABS32 = 0,
			.ABS64 = 0,
			.REL32 = -4, // CPU expects address after the displacement, rexcode emits one before it. Don't ask.
		}

		rela: []elf.Rela64 = make([]elf.Rela64, len(relocs), arena_alloc)

		for reloc, idx in relocs {
			type := relocation_types[reloc.type]

			sym, ok := symbols[reloc.label_id]
			if !ok {
				fmt.panicf("backend.x86: encoder returned relocation to non-external symbol: %w", reloc)
			}

			if type == .NONE || !elf.is_valid_rela_type(type) {
				fmt.panicf("backend.x86: encoder returned unsupported relocation type: (%w) %w", sym, reloc)
			}

			rela[idx] = elf.Rela64 {
				offset = u64(reloc.offset),
				type   = type,
				sym    = u32(sym.idx),
				addend = i64(reloc.addend) + addend_adjustment[reloc.type],
			}
		}

		sh[.RELA_TEXT] = {
			name       = ".rela.text",
			type       = .RELA,
			flags      = {.INFO_LINK},
			rela       = rela,
			info       = u32(Section.TEXT),
			link       = u32(Section.SYMTAB),
			addr_align = 8,
		}

		// fill offsets for known symbols
		for label, symbol in symbols {
			if s.label_buf[label] == x86.LABEL_UNDEFINED { continue }
			symtab[symbol.idx].value = u64(s.label_buf[label])
		}

	}

	{ 	// .data, .rela.data
		rela: [dynamic]elf.Rela64
		defer delete(rela)

		section_size: uint

		for data in s.unit.data {
			global := s.globals[data.id]
			label := global.label
			sym := symbols[label]

			if slice.all_of(data.data, u64(0)) {
				// allocate in BSS
				symtab[sym.idx].section_idx = uint(Section.BSS)
				symtab[sym.idx].value = bss_size
				bss_size += u64(data.size)
				continue
			}

			section_size += max(uint(len(data.data)) * 8, data.size * 8)
		}

		section: []byte = make([]byte, section_size, arena_alloc)
		off := 0
		for data in s.unit.data {
			global := s.globals[data.id]
			label := global.label
			sym := symbols[label]

			if (symtab[sym.idx].section_idx == uint(Section.BSS)) {
				continue
			}

			symtab[sym.idx].value = u64(off)

			for elem, idx in data.data {
				switch elem in elem {
				case ir.Word:
					b := transmute([8]byte)u64le(elem)
					copy(section[off + idx * 8:], b[:])
				case ir.Global:
					label := s.globals[elem].label
					sym := symbols[label]
					append(
						&rela,
						elf.Rela64 {
							offset = u64(off + idx * 8),
							addend = elf.ABS64_DIV8_MAGIC,
							sym = u32(sym.idx),
							type = .CUSTOM_ABS64_DIV8,
						},
					)
				}
			}

			off += max(len(data.data) * 8, int(data.size) * 8)
		}

		sh[.DATA] = {
			name  = ".data",
			type  = .PROGBITS,
			data  = section,
			flags = {.ALLOC, .WRITE},
		}

		sh[.RELA_DATA] = {
			name  = ".rela.data",
			type  = .RELA,
			flags = {.INFO_LINK},
			rela  = slice.clone(rela[:], arena_alloc),
			info  = u32(Section.DATA),
			link  = u32(Section.SYMTAB),
		}
	}

	if bss_size > 0 {
		sh[.BSS] = {
			name  = ".bss",
			type  = .NOBITS,
			flags = {.ALLOC, .WRITE},
			size  = bss_size,
		}
	}

	sections := transmute([len(Section)]elf.Section)sh
	file = {
		os_abi      = .SYSTEM_V,
		abi_version = 1,
		type        = .REL,
		machine     = .AMD_x86_64,
		sections    = slice.clone(sections[:], arena_alloc),
	}

	return file, underlying, nil
}
