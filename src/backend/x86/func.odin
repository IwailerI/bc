#+private
package x86

import "core:rexcode/isa/x86"

import "src:ir"

// Using standard system-v calling conventions.

// INTEGER / POINTER ARGUMENTS
// arg1  RDI
// arg2  RSI
// arg3  RDX
// arg4  RCX
// arg5  R8
// arg6  R9
// arg7  [RSP + 8] = StackSlot(-1)
// arg8  [RSP + 16] = StackSlot(-2)
// ...
//
// RETURN VALUES
// integer/pointer     RAX
//
// CALLER-SAVED (volatile)
// RAX RCX RDX RSI RDI R8 R9 R10 R11
//
// CALLEE-SAVED
// RBX RBP R12 R13 R14 R15
//
// SPECIAL
// RSP = stack pointer

@(rodata)
CALLEE_SAVED_REGISTERS := [?]x86.GPR64{.RBX, .RBP, .R12, .R13, .R14, .R15}

// RAX, RDX, RCX are reserved
@(rodata)
CALLER_SAVED_REGISTERS := [?]x86.GPR64{.RSI, .RDI, .R8, .R9, .R10, .R11}

@(rodata)
ARG_REGISTERS := [?]x86.GPR64{.RDI, .RSI, .RDX, .RCX, .R8, .R9}

emit_func_prologue :: proc(s: ^FuncCompilerState) {
	// stack slot 0   = return pointer
	// stack slot 1-6 = callee saved registers
	// stack slot 7-? = locals

	for reg, idx in CALLEE_SAVED_REGISTERS {
		x86.emit_mov(&s.instr_buf, stack_slot_mem(idx + 1), reg)
	}

	// zero out local memory
	total_size: uint = 1 // return pointer is stack slot 0
	for local in s.func.locals {
		total_size += local.size
	}

	for off in 1 ..< total_size {
		x86.emit_mov(&s.instr_buf, stack_slot_mem(StackSlot(off)), 0)
	}

	s.stack_size = StackSlot(total_size)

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
	// save registers
	for reg, idx in CALLER_SAVED_REGISTERS {
		x86.emit_mov(&s.instr_buf, stack_slot_mem(s.stack_size + idx), reg)
	}

	first_arg := s.stack_size + len(CALLEE_SAVED_REGISTERS)

	if frame_size := len(CALLEE_SAVED_REGISTERS) + len(c.args) + 1; frame_size % 2 != 0 {
		first_arg += 1
	}

	// reserve slot for stack pointer
	rp_slot := first_arg + len(c.args)

	// TODO: do not save all registers, only those which are live

	// pass arguments

	// A = possibly allocated
	// S = scratch
	// RAX is required to move an arbitrary operand
	// arg1  RDI  A
	// arg2  RSI  A
	// arg3  RDX  S
	// arg4  RCX  S
	// arg5  R8   A
	// arg6  R9   A

	switch {
	case len(c.args) >= 6:
		emit_mov_to_stack(s, c.args[5], first_arg)
		fallthrough
	case len(c.args) >= 5:
		emit_mov_to_stack(s, c.args[4], first_arg + 1)
		fallthrough
	case len(c.args) >= 2:
		emit_mov_to_stack(s, c.args[1], first_arg + 2)
		fallthrough
	case len(c.args) >= 1:
		emit_mov_to_stack(s, c.args[0], first_arg + 3)
		fallthrough
	}

	switch {
	case len(c.args) >= 6:
		x86.emit_mov(&s.instr_buf, x86.GPR64.R9, stack_slot_mem(first_arg))
		fallthrough
	case len(c.args) >= 5:
		x86.emit_mov(&s.instr_buf, x86.GPR64.R8, stack_slot_mem(first_arg + 1))
		fallthrough
	case len(c.args) >= 4:
		emit_mov_to_gpr(s, c.args[3], .RCX)
		fallthrough
	case len(c.args) >= 3:
		emit_mov_to_gpr(s, c.args[2], .RDX)
		fallthrough
	case len(c.args) >= 2:
		x86.emit_mov(&s.instr_buf, x86.GPR64.RSI, stack_slot_mem(first_arg + 2))
		fallthrough
	case len(c.args) >= 1:
		x86.emit_mov(&s.instr_buf, x86.GPR64.RDI, stack_slot_mem(first_arg + 3))
		fallthrough
	}

	for arg, idx in c.args[len(ARG_REGISTERS):] {
		emit_mov_to_stack(s, arg, first_arg + (len(c.args) - idx - 1))
	}

	// save call target to RAX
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

	for reg, idx in CALLER_SAVED_REGISTERS {
		assert(reg != .RAX)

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

	// restore callee-saved registers
	for reg, idx in CALLEE_SAVED_REGISTERS {
		x86.emit_mov(&s.instr_buf, reg, stack_slot_mem(s.stack_size + idx))
	}

	x86.emit_ret(&s.instr_buf)
}
