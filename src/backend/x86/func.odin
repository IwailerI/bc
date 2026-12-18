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
//
// RSP % 16 == 8 on function entry.

@(rodata)
CALLEE_SAVED_REGISTERS := [?]x86.GPR64{.RBX, .RBP, .R12, .R13, .R14, .R15}

// RAX, RDX, RCX are reserved
@(rodata)
CALLER_SAVED_REGISTERS := [?]x86.GPR64{.RSI, .RDI, .R8, .R9, .R10, .R11}

@(rodata)
ARG_REGISTERS := [?]x86.GPR64{.RDI, .RSI, .RDX, .RCX, .R8, .R9}

emit_func_prologue :: proc(s: ^FuncCompilerState) {
	allocs_size: StackSlot = 0
	for local in s.func.locals {
		allocs_size += StackSlot(local.size)
	}

	stack_temps: StackSlot = 0
	for _, slot in s.locals {
		stack_slot := slot.(StackSlot) or_continue
		stack_temps = max(stack_temps, stack_slot + 1)
	}

	clear(&s.saved_registers)
	for reg, idx in CALLEE_SAVED_REGISTERS {
		if reg in s.allocated_regs {
			append(&s.saved_registers, reg)
		}
	}

	s.rp_slot = -(allocs_size + stack_temps + len(s.saved_registers))

	stack_slot_init: map[StackSlot]struct{}
	defer delete(stack_slot_init)

	// we are moving RSP so that all local allocs and stack temps will be above RSP.
	// otherwise, we may overflow the 128b redzone and i don't want to track that
	if s.rp_slot != 0 {
		x86.emit_sub(&s.instr_buf, x86.GPR64.RSP, -i32(s.rp_slot * 8))
	}

	s.first_saved_register = s.rp_slot + 1
	for reg, idx in s.saved_registers {
		slot := s.first_saved_register + idx
		x86.emit_mov(&s.instr_buf, stack_slot_mem(s, slot), reg)
		stack_slot_init[slot] = {}
	}

	s.first_local_alloc = s.first_saved_register + len(s.saved_registers)

	// no need to zero out temporaries
	s.first_stack_temp = s.first_local_alloc + allocs_size
	s.first_free_slot = s.first_stack_temp

	// remap stack slots
	// <0 => stack args should be relative to rp_slot
	// >=0 => locals should be relative to s.first_stack_temp
	for id, slot in s.locals {
		stack_slot := slot.(StackSlot) or_continue
		if stack_slot < 0 {
			stack_slot += s.rp_slot
		} else {
			stack_slot += s.first_stack_temp
		}
		s.first_free_slot = max(s.first_free_slot, stack_slot + 1)
		s.locals[id] = stack_slot
	}

	offset := s.first_local_alloc
	// write pointers to locals
	for alloc in s.func.locals {
		dst := s.locals[alloc.id]

		// we must write pointer to LAST stack slot, because stack grows in negative direction
		offset += StackSlot(alloc.size)
		emit_lea_to_slot(s, dst, offset - 1)

		if ss, ok := dst.(StackSlot); ok {
			stack_slot_init[ss] = {}
		}
	}

	// write arguments
	register_args := s.func.args[:min(len(s.func.args), len(ARG_REGISTERS))]
	stack_args := s.func.args[len(register_args):]

	for arg, idx in register_args {
		src := ARG_REGISTERS[idx]
		dst := s.locals[arg]
		if src == dst {
			continue
		}

		emit_mov_slots(s, dst, src)
		if ss, ok := dst.(StackSlot); ok {
			stack_slot_init[ss] = {}
		}
	}

	for arg, idx in stack_args {
		src := s.rp_slot - StackSlot(idx + 1)
		dst := s.locals[arg]
		if src == dst {
			continue
		}

		emit_mov_slots(s, dst, src)
		if ss, ok := dst.(StackSlot); ok {
			stack_slot_init[ss] = {}
		}
	}

	// zero out locals
	// TODO: move to IR
	for offset in 0 ..< allocs_size {
		slot := s.first_local_alloc + offset
		if slot in stack_slot_init {
			continue
		}
		emit_mov_to_stack(s, ir.Word(0), slot)
	}

	x86.emit_nop(&s.instr_buf)
	x86.emit_nop(&s.instr_buf)
	x86.emit_nop(&s.instr_buf)
}

emit_op_call :: proc(s: ^FuncCompilerState, c: ir.Call) {
	// TODO: only save registers that are live at callsite
	registers_to_save: [dynamic; len(CALLER_SAVED_REGISTERS)]x86.GPR64
	for reg in CALLER_SAVED_REGISTERS {
		if reg in s.allocated_regs {
			append(&registers_to_save, reg)
		}
	}

	stack_args := max(len(c.args) - len(ARG_REGISTERS), 0)
	reg_args := min(len(c.args), len(ARG_REGISTERS))
	assert(len(c.args) == stack_args + reg_args)

	new_rp := s.first_free_slot + 1 + len(registers_to_save) + stack_args
	if (new_rp - s.rp_slot) % 2 == 1 {
		new_rp += 1
	}

	call_target := s.first_free_slot

	prev_rsp_stack_slot := s.rsp_stack_slot
	rsp_delta := (new_rp - 1) - s.rsp_stack_slot
	if rsp_delta != 0 {
		s.rsp_stack_slot = new_rp - 1
		x86.emit_sub_r64_imm32(&s.instr_buf, .RSP, i32(rsp_delta * 8))
	}

	// save call target temporarily
	emit_mov_to_stack(s, c.f, call_target)

	// save registers
	first_saved_register := s.first_free_slot + 1
	for reg, idx in registers_to_save {
		emit_mov_slots(s, first_saved_register + idx, reg)
	}

	// pass stack arguments
	first_stack_arg := new_rp - stack_args
	for arg, idx in c.args[reg_args:] {
		emit_mov_to_stack(s, arg, first_stack_arg + (stack_args - idx) - 1)
	}

	// pass register arguments
	emit_parallel_move(
		s,
		#partial{
			.RDI = c.args[0] if len(c.args) >= 1 else nil,
			.RSI = c.args[1] if len(c.args) >= 2 else nil,
			.RDX = c.args[2] if len(c.args) >= 3 else nil,
			.RCX = c.args[3] if len(c.args) >= 4 else nil,
			.R8 = c.args[4] if len(c.args) >= 5 else nil,
			.R9 = c.args[5] if len(c.args) >= 6 else nil,
		},
	)

	x86.emit_call(&s.instr_buf, stack_slot_mem(s, call_target))

	// save return value if required
	ret_value_slot := s.locals[c.dst]
	if c.dst != 0 {
		emit_mov_slots(s, ret_value_slot, .RAX)
	}

	for reg, idx in registers_to_save {
		if reg == ret_value_slot {
			// must not override return value
			continue
		}

		x86.emit_mov(&s.instr_buf, reg, stack_slot_mem(s, first_saved_register + idx))
	}

	// restore RSP
	s.rsp_stack_slot = prev_rsp_stack_slot
	x86.emit_add_r64_imm32(&s.instr_buf, .RSP, i32(rsp_delta * 8))
}

emit_ret :: proc(s: ^FuncCompilerState, v: ir.Operand) {
	x86.emit_nop(&s.instr_buf)
	x86.emit_nop(&s.instr_buf)
	x86.emit_nop(&s.instr_buf)

	if v != nil {
		emit_mov_to_gpr(s, v, .RAX)
	}

	// restore callee-saved registers
	for reg, idx in s.saved_registers {
		x86.emit_mov(&s.instr_buf, reg, stack_slot_mem(s, s.first_saved_register + idx))
	}

	// make sure that RSP points to s.rp_slot
	if s.rp_slot != 0 {
		x86.emit_add(&s.instr_buf, x86.GPR64.RSP, -i32(s.rp_slot * 8))
	}

	x86.emit_ret(&s.instr_buf)
}
