package x86

import "base:runtime"
import "core:container/queue"
import "core:fmt"
import "core:log"
import "core:mem"
import vmem "core:mem/virtual"
import "core:rexcode/isa"
import "core:rexcode/isa/x86"
import "core:slice"
import "core:sys/unix"
import "src:elf"

import "src:ir"
import "src:ir/passes"

DEBUG_EMIT_STMT_MARKERS :: #config(DEBUG_EMIT_STMT_MARKERS, false)

CompilerState :: struct {
	unit:        ir.TranslationUnit,
	globals:     map[ir.Global]GlobalSpec,
	instr_buf:   [dynamic]x86.Instruction,
	label_buf:   [dynamic]x86.Label_Definition,
	entry_label: u32,
}

GlobalSpec :: struct {
	label: u32,
	type:  GlobalType,
}

GlobalType :: enum {
	DATA,
	FUNC,
	EXTERNAL_FUNC,
}

Error :: union {
	runtime.Allocator_Error,
}

BadReloc :: distinct x86.Relocation

compile_unit :: proc(unit: ir.TranslationUnit) -> (file: elf.File, underlying: vmem.Arena, err: Error) {
	s := CompilerState {
		unit = unit,
	}
	defer {
		delete(s.globals)
		delete(s.instr_buf)
		delete(s.label_buf)
	}

	register_globals(&s)

	compile_entrypoint(&s)

	for f in unit.funcs {
		compile_func(&s, f)
	}

	return make_elf(s)
}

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
			if ext.name == "argv" {
				argv_id = ext.id
				break
			}
		}

		if argv_id > 0 {
			global := s.globals[argv_id]
			symbols[global.label] = Sym {
				id   = argv_id,
				idx  = next_sym_idx,
				size = MAX_ARGS * 8,
				name = "argv",
			}
			next_sym_idx += 1
			bss_size += MAX_ARGS * 8

		}

		for ext in s.unit.external {
			if ext.id == argv_id { continue }

			global := s.globals[ext.id]

			symbols[global.label] = Sym {
				id   = ext.id,
				idx  = next_sym_idx,
				name = ext.name,
			}
			next_sym_idx += 1
		}

		// symbols (includes NULL) + _entrypoint
		symtab = make([]elf.Symbol, next_sym_idx + 1, arena_alloc)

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
						name        = sym.name,
						size        = sym.size,
						type        = .OBJECT,
						bind        = .LOCAL,
						section_idx = uint(Section.BSS),
						value       = 0, // start of bss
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
				fmt.panicf("Backend.x86: encoder returned relocation to non-external symbol: %w", reloc)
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

		// fill entrypoint symbol
		symtab[len(symtab) - 1] = {
			name        = "_entrypoint",
			bind        = .GLOBAL,
			section_idx = uint(Section.TEXT),
			value       = u64(s.label_buf[s.entry_label]),
			type        = .FUNC,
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
			}

			section_size += max(uint(len(data.data)) * 8, data.size)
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
						elf.Rela64{offset = u64(off + idx * 8), addend = 0, sym = u32(sym.idx), type = .ABS64},
					)
				}
			}

			off += max(len(data.data) * 8, int(data.size))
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

register_globals :: proc(s: ^CompilerState) {
	for f in s.unit.funcs {
		l := isa.label_forward(&s.label_buf)
		s.globals[f.id] = {
			label = l,
			type  = .FUNC,
		}
	}
	for e in s.unit.external {
		l := isa.label_forward(&s.label_buf)
		s.globals[e.id] = {
			label = l,
			type  = .DATA if e.name == "argv" else .EXTERNAL_FUNC,
		}
	}
	for d in s.unit.data {
		l := isa.label_forward(&s.label_buf)
		s.globals[d.id] = {
			label = l,
			type  = .DATA,
		}
	}
}

MAX_ARGS :: 1024
TOO_MANY_ARGS_EXIT_CODE :: 33

compile_entrypoint :: proc(s: ^CompilerState) {
	label := isa.label(&s.label_buf, &s.instr_buf)
	s.entry_label = label

	argv_id: ir.Global
	for e in s.unit.external {
		if e.name == "argv" {
			argv_id = e.id
			break
		}
	}

	main_startup := isa.label_forward(&s.label_buf)

	if argv_id > 0 {
		// RBP = &argv
		emit_mov_r64_global(s, .RBP, argv_id)

		too_many_args := isa.label_forward(&s.label_buf)

		// read argc
		x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, x86.mem64(x86.mem_base_disp(x86.RSP, 0)))

		x86.emit_cmp(&s.instr_buf, x86.GPR64.RAX, i32(MAX_ARGS))
		x86.emit_rel(&s.instr_buf, .JA, too_many_args)

		// copy argc + 1 i64s
		x86.emit_lea(&s.instr_buf, x86.GPR64.RCX, x86.mem_base_disp(x86.RAX, 1))
		x86.emit_mov(&s.instr_buf, x86.GPR64.RSI, x86.GPR64.RSP)
		x86.emit_mov(&s.instr_buf, x86.GPR64.RDI, x86.GPR64.RBP)
		append(&s.instr_buf, x86.Instruction{mnemonic = .MOVSQ, flags = {rep = .REP}})

		x86.emit_rel(&s.instr_buf, .JMP, main_startup)

		// too many args block
		isa.label_set_at(&s.label_buf, too_many_args, &s.instr_buf)

		// exit with TOO_MANY_ARGS_EXIT_CODE error
		x86.emit_mov(&s.instr_buf, x86.GPR64.RDI, i32(TOO_MANY_ARGS_EXIT_CODE))
		x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, i32(unix.SYS_exit))
		x86.emit_syscall(&s.instr_buf)
	}

	isa.label_set_at(&s.label_buf, main_startup, &s.instr_buf)

	// align stack to 17 bytes
	x86.emit_sub(&s.instr_buf, x86.GPR64.RSP, i32(8))

	// call main
	main_data := s.globals[s.unit.main_func]
	assert(main_data.type == .FUNC)
	x86.emit_rel(&s.instr_buf, .CALL, main_data.label)

	// exit with code 0
	x86.emit_mov(&s.instr_buf, x86.GPR64.RDI, i32(0))
	x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, i32(unix.SYS_exit))
	x86.emit_syscall(&s.instr_buf)
}

FuncCompilerState :: struct {
	using state:          ^CompilerState,

	// func that we are compiling
	func:                 ir.FuncDef,
	graph:                passes.BlockGraph,

	// result of register allocation
	locals:               map[ir.Local]Slot,

	// which registers were allocated
	allocated_regs:       bit_set[x86.GPR64],

	// map from our label ids to indexes into state.label_buf
	labels:               map[ir.Label]u32,

	// various locations, computed by emit_func_prologue
	rp_slot:              StackSlot,
	first_saved_register: StackSlot,
	saved_registers:      [dynamic; len(CALLEE_SAVED_REGISTERS)]x86.GPR64,
	first_local_alloc:    StackSlot,
	first_stack_temp:     StackSlot,
	first_free_slot:      StackSlot,

	// rsp offsets are computed against this value
	rsp_stack_slot:       StackSlot,
}

compile_func :: proc(s: ^CompilerState, func: ir.FuncDef) {
	s := FuncCompilerState {
		state   = s,
		func    = func,
		graph   = passes.compute(func, passes.NEED_INTERFERENCE | passes.NEED_LOCALS),
		rp_slot = 0,
	}

	defer {
		delete(s.locals)
		delete(s.labels)
		passes.destroy_block_graph(s.graph)
	}

	s.locals = func_reg_alloc(s.graph.interference, s.graph.locals, func.args)

	for _, slot in s.locals {
		reg := slot.(x86.GPR64) or_continue
		s.allocated_regs |= {reg}
	}

	for block, idx in func.blocks {
		l := isa.label_forward(&s.label_buf)
		s.labels[block.label] = l
	}

	when DEBUG_EMIT_STMT_MARKERS {
		x86.emit_nop(&s.instr_buf)
		x86.emit_nop(&s.instr_buf)

		x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, i64(func.id))

		x86.emit_nop(&s.instr_buf)
	}

	isa.label_set_at(&s.label_buf, s.globals[func.id].label, &s.instr_buf)

	emit_func_prologue(&s)

	label_to_block_idx: map[ir.Label]int
	defer delete(label_to_block_idx)

	for block, idx in s.func.blocks {
		label_to_block_idx[block.label] = idx
	}

	q: queue.Queue(ir.Label)
	defer queue.destroy(&q)

	visited: map[ir.Label]struct{}
	defer delete(visited)

	queue.push(&q, func.blocks[0].label)
	visited[func.blocks[0].label] = {}

	@(static, rodata)
	INSTR2_TABLE := [ir.BinOp]proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local) {
		.ADD     = emit_op_add,
		.SUB     = emit_op_sub,
		.MUL     = emit_op_mul,
		.DIV     = emit_op_div,
		.MOD     = emit_op_mod,
		.SHIFT_L = emit_op_shift_l,
		.SHIFT_R = emit_op_shift_r,
		.LT      = emit_op_lt,
		.LE      = emit_op_le,
		.GT      = emit_op_gt,
		.GE      = emit_op_ge,
		.EQ      = emit_op_eq,
		.NEQ     = emit_op_neq,
		.AND     = emit_op_and,
		.OR      = emit_op_or,
	}

	@(static, rodata)
	INSTR1_TABLE := [ir.UnaryOp]proc(s: ^FuncCompilerState, val: ir.Operand, dst: ir.Local) {
		.COPY = emit_op_copy,
		.NEG  = emit_op_neg,
	}

	has_fallthrough: bool

	for queue.len(q) > 0 {
		label := queue.pop_front(&q)
		assert(label in s.labels)
		isa.label_set_at(&s.label_buf, s.labels[label], &s.instr_buf)

		block := s.graph.blocks[label]
		for instr in block.data {
			when DEBUG_EMIT_STMT_MARKERS {
				x86.emit_nop(&s.instr_buf)
			}
			switch instr in instr {
			case ir.Instr2: INSTR2_TABLE[instr.op](&s, instr.lhs, instr.rhs, instr.dst)
			case ir.Instr1: INSTR1_TABLE[instr.op](&s, instr.val, instr.dst)
			case ir.Load: emit_op_load(&s, instr.addr, instr.dst)
			case ir.Store: emit_op_store(&s, instr.addr, instr.val)
			case ir.Call: emit_op_call(&s, instr)
			case ir.PhiWrite: emit_op_copy(&s, instr.val, instr.dst)
			}
		}

		when DEBUG_EMIT_STMT_MARKERS {
			if block.action != nil {
				x86.emit_nop(&s.instr_buf)
			}
		}

		jump_target: ir.Label = -1

		assert(block.action != nil)
		switch action in block.action {
		case ir.ActionJump: jump_target = ir.Label(action)
		case ir.ActionCond: if action.non_zero_block == action.zero_block {
					jump_target = action.zero_block
				} else if action.non_zero_block not_in visited {
					emit_jump_z(&s, action.cond, action.zero_block)
					if action.zero_block not_in visited {
						visited[action.zero_block] = {}
						queue.push_front(&q, action.zero_block)
					}
					jump_target = action.non_zero_block
				} else {
					emit_jump_nz(&s, action.cond, action.non_zero_block)
					if action.non_zero_block not_in visited {
						visited[action.non_zero_block] = {}
						queue.push_front(&q, action.non_zero_block)
					}
					jump_target = action.zero_block
				}

		case ir.ActionReturn:
			emit_ret(&s, ir.Operand(action))
			has_fallthrough = false
			continue

		}

		if jump_target > 0 {
			if jump_target not_in visited {
				visited[jump_target] = {}
				queue.push_front(&q, jump_target)
			} else {
				emit_jump(&s, jump_target)
			}
		}
	}

	if has_fallthrough {
		emit_ret(&s, nil)
	}
}
