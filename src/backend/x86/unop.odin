package x86

import "core:rexcode/isa/x86"

import "src:ir"

emit_op_copy :: proc(s: ^FuncCompilerState, val: ir.Operand, dst: ir.Local) {
	switch dst in s.locals[dst] {
	case x86.GPR64: emit_mov_to_gpr(s, val, dst)
	case StackSlot: emit_mov_to_stack(s, val, dst)
	}
}

// may clobber RAX
emit_mov_to_stack :: proc(s: ^FuncCompilerState, val: ir.Operand, dst: StackSlot) {
	switch val in val {
	case ir.Word: if ir.Word(i32(val)) == val {
				x86.emit_mov(&s.instr_buf, stack_slot_mem(dst), i32(0))
			} else {
				x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, i64(val))
				x86.emit_mov(&s.instr_buf, stack_slot_mem(dst), x86.GPR64.RAX)
			}
	case ir.Local: switch val in s.locals[val] {
			case x86.GPR64:
				x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, val)
				x86.emit_mov(&s.instr_buf, stack_slot_mem(dst), x86.GPR64.RAX)
			case StackSlot:
				x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, stack_slot_mem(val))
				x86.emit_mov(&s.instr_buf, stack_slot_mem(dst), x86.GPR64.RAX)
			}
	case ir.Global:
		emit_mov_r64_global(s, .RAX, val)
		x86.emit_mov(&s.instr_buf, stack_slot_mem(dst), x86.GPR64.RAX)
	}
}

emit_mov_to_gpr :: proc(s: ^FuncCompilerState, val: ir.Operand, dst: x86.GPR64) {
	switch val in val {
	case ir.Word: x86.emit_mov(&s.instr_buf, dst, i64(val))
	case ir.Local: switch val in s.locals[val] {
			case x86.GPR64: x86.emit_mov(&s.instr_buf, dst, val)
			case StackSlot: x86.emit_mov(&s.instr_buf, dst, stack_slot_mem(val))
			}
	case ir.Global: emit_mov_r64_global(s, dst, val)
	}
}

emit_mov_slots :: proc(s: ^FuncCompilerState, dst, src: Slot) {
	switch src in src {
	case x86.GPR64: switch dst in dst {
			case x86.GPR64: x86.emit_mov(&s.instr_buf, dst, src)
			case StackSlot: x86.emit_mov(&s.instr_buf, stack_slot_mem(dst), src)
			case: panic("bad dst")
			}
	case StackSlot: switch dst in dst {
			case x86.GPR64: x86.emit_mov(&s.instr_buf, dst, stack_slot_mem(src))
			case StackSlot:
				x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, stack_slot_mem(src))
				x86.emit_mov(&s.instr_buf, stack_slot_mem(dst), x86.GPR64.RAX)
			case: panic("bad dst")
			}
	case: panic("bad src")
	}
}

emit_lea_to_slot :: proc(s: ^FuncCompilerState, dst: Slot, src: StackSlot) {
	switch dst in dst {
	case x86.GPR64: x86.emit_lea_r64_m(&s.instr_buf, dst, stack_slot_mem(src).mem)
	case StackSlot:
		x86.emit_lea_r64_m(&s.instr_buf, .RAX, stack_slot_mem(src).mem)
		x86.emit_mov_m64_r64(&s.instr_buf, stack_slot_mem(dst), .RAX)
	}
}

emit_op_neg :: proc(s: ^FuncCompilerState, val: ir.Operand, dst: ir.Local) {
	emit_op_copy(s, val, dst)

	switch dst in s.locals[dst] {
	case x86.GPR64: x86.emit_neg(&s.instr_buf, dst)
	case StackSlot: x86.emit_neg(&s.instr_buf, stack_slot_mem(dst))
	}
}
