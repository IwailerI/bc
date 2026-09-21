package x86

import "core:rexcode/isa/x86"

import "src:ir"

/*
   Note that all operands and results are 64 bit integers.

   Stack grows to the right.
   (<- higher address   lower addresses ->)

   push -> RSP -= 8
   pop -> RSP += 8

   Calling convention:

   Each stack frame looks like this:
   [return pointer] [arguments] [locals]
	  RSP ^


   Before call:
   [RP] [args] [locals]
 RSP^


   After call:
   [RP] [args] [locals] [registers] [RP] [arguments]
                                  RSP^
   
   After return:

   RAX contains return value
   RSP is moved back
   [RP] [args] [locals] [registers] [RP] [arguments]
  RSP^

   Caller may save registers in any format required.
   All registers are caller-saved. Callee may clobber any register.
   */

emit_func_prelude :: proc(s: ^FuncCompilerState) {
	// zero out local memory
	total_size: uint = 1 // return pointer is stack slot 0
	for local in s.func.locals {
		total_size += local.size
	}

	for off in uint(len(s.func.args)) ..< total_size {
		x86.emit_mov(&s.instr_buf, stack_slot_mem(StackSlot(off)), 0)
	}

	// write pointers to locals
	x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, x86.GPR64.RSP)
	x86.emit_sub(&s.instr_buf, x86.GPR64.RAX, i32(8))

	for alloc in s.func.locals {
		switch local in s.locals[alloc.id] {
		case x86.GPR64: x86.emit_mov(&s.instr_buf, local, x86.GPR64.RAX)
		case StackSlot: x86.emit_mov(&s.instr_buf, stack_slot_mem(local), x86.GPR64.RAX)
		}

		x86.emit_sub(&s.instr_buf, x86.GPR64.RAX, i32(alloc.size) * 8)
	}
}

emit_op_call :: proc(s: ^FuncCompilerState, c: ir.Call) {
	// stack slot 0 = RSP
	// stack slot 1 = RSP - 8
	// stack slot 2 = RSP - 16
	// ...

	// save registers
	for reg, idx in REG_SEQ {
		x86.emit_mov(&s.instr_buf, stack_slot_mem(s.stack_size + idx), reg)
	}

	// reserve slot for stack pointer
	rp_slot := s.stack_size + len(REG_SEQ)

	// TODO: do not save all registers, only those which are live

	// pass arguments
	for arg, idx in c.args {
		emit_mov_to_stack(s, arg, rp_slot + 1 + idx)
	}

	// save mov target to RAX
	emit_mov_to_gpr(s, c.f, .RAX)

	x86.emit_sub(&s.instr_buf, x86.GPR64.RSP, i32(rp_slot - 1) * 8)
	x86.emit_call(&s.instr_buf, x86.GPR64.RAX)
	x86.emit_add(&s.instr_buf, x86.GPR64.RSP, i32(rp_slot - 1) * 8)

	// save return value if required
	ret_value_reg := s.locals[c.dst]
	if c.dst > 0 {
		switch res in ret_value_reg {
		case x86.GPR64: x86.emit_mov(&s.instr_buf, res, x86.GPR64.RAX)
		case StackSlot: x86.emit_mov(&s.instr_buf, stack_slot_mem(res), x86.GPR64.RAX)
		}
	}

	// restore registers, note that REG_SEQ must not contains RAX
	for reg, idx in REG_SEQ {
		if reg == ret_value_reg {
			// must not override return value
			continue
		}

		x86.emit_mov(&s.instr_buf, reg, stack_slot_mem(s.stack_size + idx))
	}
}

emit_ret :: proc(s: ^FuncCompilerState, v: ir.Operand) {
	if v != nil {
		emit_mov_to_gpr(s, v, .RAX)
	}

	x86.emit_ret(&s.instr_buf)
}
