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
	// tracks which stack slots were initialized
	slots_init: map[Slot]struct{}
	defer delete(slots_init)

	// stack slot 0   = return pointer
	// stack slot 1-6  = callee saved registers (may take less space)
	// stack slot 7-12 = arguments (may take less space)
	// stack slot 13-?  = locals
	RP_SLOT :: StackSlot(0)
	REG_SAVE_START :: RP_SLOT + 1

	saved_regs := StackSlot(0)
	for reg, idx in CALLEE_SAVED_REGISTERS {
		if reg not_in s.allocated_regs {
			continue
		}

		x86.emit_mov(&s.instr_buf, stack_slot_mem(REG_SAVE_START + saved_regs), reg)
		slots_init[REG_SAVE_START + saved_regs] = {}
		saved_regs += 1
	}

	args_start := REG_SAVE_START + saved_regs
	locals_start := args_start + min(len(s.func.args), len(ARG_REGISTERS))

	// write register arguments to stack
	for arg, idx in s.func.args[:min(len(s.func.args), len(ARG_REGISTERS))] {
		src := ARG_REGISTERS[idx]
		dst := stack_slot_mem(args_start + idx)
		slots_init[args_start + idx] = {}
		x86.emit_mov(&s.instr_buf, dst, src)
	}

	if len(s.func.args) > 0 || len(s.func.locals) > 0 {

		x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, x86.GPR64.RSP)
		cur_rax := StackSlot(0)

		// write pointers to register arguments
		for arg, idx in s.func.args[:min(len(s.func.args), len(ARG_REGISTERS))] {
			want_rax: StackSlot = args_start + idx
			x86.emit_sub(&s.instr_buf, x86.GPR64.RAX, i32(want_rax - cur_rax) * 8)
			slots_init[s.locals[arg]] = {}
			cur_rax = want_rax
			emit_mov_slots(s, s.locals[arg], .RAX)
		}

		for arg, idx in s.func.args[min(len(s.func.args), len(ARG_REGISTERS)):] {
			want_rax: StackSlot = -(idx + 1)
			x86.emit_sub(&s.instr_buf, x86.GPR64.RAX, i32(want_rax - cur_rax) * 8)
			slots_init[s.locals[arg]] = {}
			cur_rax = want_rax
			emit_mov_slots(s, s.locals[arg], .RAX)
		}

		// write pointers to locals
		local_offset := StackSlot(0)
		for alloc in s.func.locals {
			want_rax := locals_start + local_offset

			x86.emit_sub(&s.instr_buf, x86.GPR64.RAX, i32(want_rax - cur_rax) * 8)
			cur_rax = want_rax
			emit_mov_slots(s, s.locals[alloc.id], locals_start + local_offset)
			slots_init[s.locals[alloc.id]] = {}

			local_offset += StackSlot(alloc.size)
		}
	}

	locals_size: uint
	for alloc in s.func.locals {
		locals_size += alloc.size
	}

	// zero out local memory
	for idx in 0 ..< StackSlot(locals_size) {
		slot := locals_start + idx
		if slot in slots_init {
			continue
		}

		x86.emit_mov(&s.instr_buf, stack_slot_mem(slot), 0)
	}
}

emit_op_call :: proc(s: ^FuncCompilerState, c: ir.Call) {
	// save registers
	saved_registers: [dynamic; 6]x86.GPR64
	for reg in CALLER_SAVED_REGISTERS {
		if reg not_in s.allocated_regs {
			continue
		}
		x86.emit_mov(&s.instr_buf, stack_slot_mem(s.stack_size + len(saved_registers)), reg)
		append(&saved_registers, reg)
	}

	stack_args: int = max(len(c.args) - len(ARG_REGISTERS), 0)
	first_arg := s.stack_size + len(saved_registers)

	// align frame to 16 bytes
	if frame_size := len(saved_registers) + stack_args + 1; frame_size % 2 != 0 {
		first_arg += 1
	}

	// reserve slot for stack pointer
	rp_slot := first_arg + stack_args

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

	for arg, idx in c.args[min(len(ARG_REGISTERS), len(c.args)):] {
		emit_mov_to_stack(s, arg, first_arg + (len(c.args) - idx - 1))
	}

	// save call target to RAX
	emit_mov_to_gpr(s, c.f, .RAX)

	x86.emit_sub(&s.instr_buf, x86.GPR64.RSP, i32(rp_slot - 1) * 8)
	x86.emit_call(&s.instr_buf, x86.GPR64.RAX)
	x86.emit_add(&s.instr_buf, x86.GPR64.RSP, i32(rp_slot - 1) * 8)

	// save return value if required
	ret_value_slot := s.locals[c.dst]
	if c.dst != 0 {
		emit_mov_slots(s, ret_value_slot, .RAX)
	}

	for reg, idx in saved_registers {
		assert(reg != .RAX)

		if reg == ret_value_slot {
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
	RP_SLOT :: StackSlot(0)
	REG_SAVE_START :: RP_SLOT + 1

	loaded_regs := StackSlot(0)
	for reg, idx in CALLEE_SAVED_REGISTERS {
		if reg not_in s.allocated_regs {
			continue
		}

		x86.emit_mov(&s.instr_buf, reg, stack_slot_mem(REG_SAVE_START + loaded_regs))
		loaded_regs += 1
	}

	x86.emit_ret(&s.instr_buf)
}
