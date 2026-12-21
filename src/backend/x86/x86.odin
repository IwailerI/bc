package x86

import "base:runtime"
import "core:container/queue"
import vmem "core:mem/virtual"
import "core:rexcode/isa"
import "core:rexcode/isa/x86"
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
		emit_mov_r64_global(s, .RBP, argv_id, real_address = true)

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

	// call main
	main_data := s.globals[s.unit.main_func]
	assert(main_data.type == .FUNC)
	x86.emit_rel(&s.instr_buf, .CALL, main_data.label)

	// exit with code 0
	x86.emit_mov(&s.instr_buf, x86.GPR64.RDI, i32(0))
	x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, i32(unix.SYS_exit))
	x86.emit_syscall(&s.instr_buf)

	x86.emit_ud2(&s.instr_buf)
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
