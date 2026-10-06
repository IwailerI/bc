#+private
package x86

import "core:container/queue"
import "core:io"
import "core:log"
import "core:rexcode/isa"
import "core:rexcode/isa/x86"

import "src:ir"
import "src:ir/passes"

DEBUG_EMIT_STMT_MARKERS :: #config(DEBUG_EMIT_STMT_MARKERS, false)

aaaa :: proc(w: io.Writer, tu: ir.TranslationUnit) {

}

CompilerState :: struct {
	unit:      ir.TranslationUnit,
	globals:   map[ir.Global]u32,
	instr_buf: [dynamic]x86.Instruction,
	label_buf: [dynamic]x86.Label_Definition,
}

// Elf-like compiled object.
Object :: struct {
	code:         []byte,
	symbol_names: string,
	entrypoint:   u64,
	static:       []struct {
		symbol: int,
		size:   uint,
		data:   []byte,
	},
	relocations:  []struct {
		section: int, // -1 = code, 0.. = corresponding static object
		offset:  u64,
		addend:  i64,
		symbol:  int,
		size:    uint,
		abs:     bool,
	},
}

compile_unit :: proc(unit: ir.TranslationUnit) -> ([]byte, []x86.Relocation) {
	s := CompilerState {
		unit = unit,
	}

	compile_globals(&s)

	for f in unit.funcs {
		compile_func(&s, f)
	}

	unimplemented()
}

compile_globals :: proc(s: ^CompilerState) {
	for f in s.unit.funcs {
		l := isa.label_forward(&s.label_buf)
		s.globals[f.id] = l
	}
	for e in s.unit.external {
		l := isa.label_forward(&s.label_buf)
		s.globals[e.id] = l
	}
	for d in s.unit.data {
		l := isa.label_forward(&s.label_buf)
		s.globals[d.id] = l
	}

	// TODO
}

FuncCompilerState :: struct {
	using state:    ^CompilerState,
	func:           ir.FuncDef,
	locals:         map[ir.Local]Slot,
	allocated_regs: bit_set[x86.GPR64],
	labels:         map[ir.Label]u32,
	graph:          passes.BlockGraph,
	stack_size:     StackSlot,
}

compile_func :: proc(s: ^CompilerState, func: ir.FuncDef) {
	s := FuncCompilerState {
		state      = s,
		func       = func,
		graph      = passes.compute(func, passes.NEED_INTERFERENCE | passes.NEED_LOCALS),
		stack_size = 1, // return address
	}

	defer {
		delete(s.locals)
		delete(s.labels)
		passes.destroy_block_graph(s.graph)
	}

	for local in s.func.locals {
		s.stack_size += StackSlot(local.size)
	}

	{
		s.locals = func_reg_alloc(s.graph.interference, s.graph.locals, func.args)
		delta := s.stack_size + len(func.args)

		for key, val in s.locals {
			switch val in val {
			case x86.GPR64: s.allocated_regs |= {val}
			case StackSlot:
				sl := val
				if sl >= 0 {
					// negative slot is an allocated function argument, don't break those
					sl += delta
				}
				s.stack_size = max(s.stack_size, sl + 1)
				s.locals[key] = sl
			case: panic("bad allocation value")
			}
		}
	}

	for block in func.blocks {
		s.labels[block.label] = isa.label_forward(&s.label_buf)
	}

	when DEBUG_EMIT_STMT_MARKERS {
		x86.emit_nop(&s.instr_buf)
		x86.emit_nop(&s.instr_buf)

		x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, i64(func.id))

		x86.emit_nop(&s.instr_buf)
	}
	isa.label_set_at(&s.label_buf, s.globals[func.id], &s.instr_buf)

	emit_func_prologue(&s)

	// TODO: do something about phi

	q: queue.Queue(ir.Label)
	queue.push(&q, func.blocks[0].label)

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

	has_fallthrough := false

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
			case ir.Phi: panic("no phi please") // TODO
			}
		}

		when DEBUG_EMIT_STMT_MARKERS {
			if block.action != nil {
				x86.emit_nop(&s.instr_buf)
			}
		}

		switch action in block.action {
		case ir.ActionReturn: emit_ret(&s, ir.Operand(action))
		case ir.ActionJump:
			emit_jump(&s, ir.Label(action))
			queue.push(&q, ir.Label(action))
		case ir.ActionCond:
			emit_cond(&s, action.non_zero_block, action.zero_block, action.cond)
			queue.push(&q, action.non_zero_block, action.zero_block)
		case nil: has_fallthrough = true
		}

	}

	if has_fallthrough {
		emit_ret(&s, nil)
	}
}
