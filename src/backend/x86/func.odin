#+private
package x86

import "core:log"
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
			log.infof("%s is allocated (saving)", reg)
			append(&s.saved_registers, reg)
		} else {
			log.infof("%s is NOT allocated (NOT saving)", reg)
		}
	}

	s.rp_slot = -(allocs_size + stack_temps + len(s.saved_registers))

	stack_slot_init: map[StackSlot]struct{}
	defer delete(stack_slot_init)

	// we are moving RSP so that all local allocs and stack temps will be above RSP.
	// otherwise, we may overflow the 128b redzone
	if s.rp_slot != 0 {
		x86.emit_sub(&s.instr_buf, x86.GPR64.RSP, -i32(s.rp_slot * 8))
	}

	s.first_saved_register = s.rp_slot + 1
	for reg, idx in s.saved_registers {
		slot := s.first_saved_register + idx
		x86.emit_mov(&s.instr_buf, stack_slot_mem(slot), reg)
		stack_slot_init[slot] = {}
	}

	s.first_local_alloc = s.first_saved_register + len(s.saved_registers)

	// no need to zero out temporaries
	s.first_stack_temp = s.first_local_alloc + allocs_size

	s.first_free_slot = 0

	// remap stack slots
	// <0 => arg => add s.rp_slot
	// >=0 => local => add s.first_stack_temp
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

	offset := s.first_local_alloc + allocs_size
	// write pointers to locals
	#reverse for alloc in s.func.locals {
		offset -= StackSlot(alloc.size)
		dst := s.locals[alloc.id]
		emit_lea_to_slot(s, dst, offset)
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
	for offset in 0 ..< allocs_size {
		slot := s.first_local_alloc + offset
		if slot in stack_slot_init {
			continue
		}
		emit_mov_to_stack(s, ir.Word(0), slot)
	}
}

emit_op_call :: proc(s: ^FuncCompilerState, c: ir.Call) {
	remap_operand :: proc(s: FuncCompilerState, o: ir.Operand) {

	}
	remap_slot :: proc(s: Slot, d: StackSlot) -> Slot {
		if ss, ok := s.(StackSlot); ok {
			return ss + d
		}
		return s
	}

	registers_to_save: [dynamic; len(CALLER_SAVED_REGISTERS)]x86.GPR64
	for reg in CALLER_SAVED_REGISTERS {
		if reg in s.allocated_regs {
			append(&registers_to_save, reg)
		}
	}

	stack_args := max(len(c.args) - len(ARG_REGISTERS), 0)

	new_rp := s.first_free_slot + len(registers_to_save) + stack_args
	if (new_rp - s.rp_slot) % 2 == 1 {
		new_rp += 1
	}

	rp_delta := new_rp - s.rp_slot - 1 // one less then required
	if rp_delta != 0 {
		x86.emit_sub_r64_imm32(&s.instr_buf, .RSP, i32(rp_delta * 8))
	}

	// save call target temporarily
	emit_mov_slots(s, StackSlot(1), remap_slot(s.locals[c.f], -rp_delta))

	log.infof("emitting call: %w", c)

	// note that we are using redzone here
	REDZONE_BYTES :: 128
	#assert(len(ARG_REGISTERS) + len(CALLER_SAVED_REGISTERS) <= REDZONE_BYTES)

	ensure(
		len(ARG_REGISTERS) + len(CALLEE_SAVED_REGISTERS) + max(0, len(c.args) - len(ARG_REGISTERS)) <= REDZONE_BYTES,
		"call stack arguments overflows redzone",
	)

	// save registers

	// TODO: only save registers that are live at callsite
	next_free_slot := StackSlot(1)
	first_saved_register := next_free_slot
	saved_registers: [dynamic; len(CALLER_SAVED_REGISTERS)]x86.GPR64
	for reg in CALLER_SAVED_REGISTERS {
		if reg not_in s.allocated_regs {
			continue
		}
		x86.emit_mov(&s.instr_buf, stack_slot_mem(next_free_slot), reg)
		append(&saved_registers, reg)
		next_free_slot += 1
	}

	stack_args: int = max(len(c.args) - len(ARG_REGISTERS), 0)

	// save call target to RAX
	call_target := next_free_slot
	next_free_slot += 1
	emit_mov_to_stack(s, c.f, call_target)
	log.debugf("call target saved to %d", call_target)

	// pass register arguments
	// A = possibly allocated
	// S = scratch
	// RAX is required to move an arbitrary operand
	// arg1  RDI  A
	// arg2  RSI  A
	// arg3  RDX  S
	// arg4  RCX  S
	// arg5  R8   A
	// arg6  R9   A

	arg_slot := next_free_slot

	switch {
	case len(c.args) >= 6:
		emit_mov_to_stack(s, c.args[5], arg_slot)
		arg_slot += 1
		fallthrough
	case len(c.args) >= 5:
		emit_mov_to_stack(s, c.args[4], arg_slot)
		arg_slot += 1
		fallthrough
	case len(c.args) >= 2:
		emit_mov_to_stack(s, c.args[1], arg_slot)
		arg_slot += 1
		fallthrough
	case len(c.args) >= 1:
		emit_mov_to_stack(s, c.args[0], arg_slot)
		arg_slot += 1
		fallthrough
	}

	arg_slot = first_saved_register
	switch {
	case len(c.args) >= 6:
		x86.emit_mov(&s.instr_buf, x86.GPR64.R9, stack_slot_mem(arg_slot))
		arg_slot += 1
		fallthrough
	case len(c.args) >= 5:
		x86.emit_mov(&s.instr_buf, x86.GPR64.R8, stack_slot_mem(arg_slot))
		arg_slot += 1
		fallthrough
	case len(c.args) >= 4:
		emit_mov_to_gpr(s, c.args[3], .RCX)
		fallthrough
	case len(c.args) >= 3:
		emit_mov_to_gpr(s, c.args[2], .RDX)
		fallthrough
	case len(c.args) >= 2:
		x86.emit_mov(&s.instr_buf, x86.GPR64.RSI, stack_slot_mem(arg_slot))
		arg_slot += 1
		fallthrough
	case len(c.args) >= 1:
		x86.emit_mov(&s.instr_buf, x86.GPR64.RDI, stack_slot_mem(arg_slot))
		arg_slot += 1
		fallthrough
	}

	// align the frame to 16 bytes if needed
	if frame_size := next_free_slot + stack_args - s.rp_slot; frame_size % 2 != 0 {
		next_free_slot += 1
	}

	// pass stack arguments
	#reverse for arg in c.args[min(len(ARG_REGISTERS), len(c.args)):] {
		emit_mov_to_stack(s, arg, next_free_slot)
		next_free_slot += 1
	}

	rp_slot := next_free_slot
	log.infof("new rp slot = %w", rp_slot)

	if rp_slot - 1 != 0 {
		x86.emit_sub(&s.instr_buf, x86.GPR64.RSP, i32(rp_slot - 1) * 8)
	}
	x86.emit_call(&s.instr_buf, stack_slot_mem(call_target - (rp_slot - 1)))
	if rp_slot - 1 != 0 {
		x86.emit_add(&s.instr_buf, x86.GPR64.RSP, i32(rp_slot - 1) * 8)
	}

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

		x86.emit_mov(&s.instr_buf, reg, stack_slot_mem(first_saved_register + idx))
	}
}

emit_ret :: proc(s: ^FuncCompilerState, v: ir.Operand) {
	if v != nil {
		emit_mov_to_gpr(s, v, .RAX)
	}

	// restore callee-saved registers
	for reg, idx in s.saved_registers {
		x86.emit_mov(&s.instr_buf, reg, stack_slot_mem(s.first_saved_register + idx))
	}

	// make sure that RSP points to s.rp_slot
	if s.rp_slot != 0 {
		x86.emit_add(&s.instr_buf, x86.GPR64.RSP, -i32(s.rp_slot * 8))
	}
	x86.emit_ret(&s.instr_buf)
}
