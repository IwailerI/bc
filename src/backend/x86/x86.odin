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
	unit:                 ir.TranslationUnit,
	globals:              map[ir.Global]u32,
	rip_relative_globals: map[ir.Global]struct{},
	instr_buf:            [dynamic]x86.Instruction,
	label_buf:            [dynamic]x86.Label_Definition,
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
		s.rip_relative_globals[f.id] = {}
	}
	for e in s.unit.external {
		l := isa.label_forward(&s.label_buf)
		s.globals[e.id] = l
	}
	for d in s.unit.data {
		l := isa.label_forward(&s.label_buf)
		s.globals[d.id] = l
	}

	// TODO compile data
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
}

compile_func :: proc(s: ^CompilerState, func: ir.FuncDef) {
	s := FuncCompilerState {
		state   = s,
		func    = func,
		graph   = passes.compute(func, passes.NEED_INTERFERENCE | passes.NEED_LOCALS),
		rp_slot = 0,
	}

	log.debugf("interference: %#w", s.graph.interference)

	defer {
		delete(s.locals)
		delete(s.labels)
		passes.destroy_block_graph(s.graph)
	}

	s.locals = func_reg_alloc(s.graph.interference, s.graph.locals, func.args)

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

	isa.label_set_at(&s.label_buf, s.globals[func.id], &s.instr_buf)

	emit_func_prologue(&s)

	// TODO: do something about phi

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
		log.infof("compiling block %d", label)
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

		jump_target: ir.Label = -1

		fallthrough_block: ir.Label = -1
		{
			idx, ok := label_to_block_idx[label]
			assert(ok)
			idx += 1
			if idx < len(s.func.blocks) {
				fallthrough_block = s.func.blocks[idx].label
			}
		}

		switch action in block.action {
		case ir.ActionJump: jump_target = ir.Label(action)
		case nil: jump_target = fallthrough_block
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

		if fallthrough_block < 0 {
			has_fallthrough = true
			continue
		}

		if fallthrough_block in visited {
			emit_jump(&s, fallthrough_block)
			has_fallthrough = false
			continue
		}

		visited[fallthrough_block] = {}
		queue.push_front(&q, fallthrough_block)
	}

	if has_fallthrough {
		emit_ret(&s, nil)
	}
}
