package x86

import "core:rexcode/isa/x86"

import "src:ir"

// B does not have types and a[b] <=> *(a + b). This is difficult to implement.
//
// Current compromise:
//  - pointers are stored divided by 8
//  - each memory operation with pointer p work with memory address p * 8
//  - function pointer are not divided by 8, call instructions do not multiply by 8
//  - a custom relocation type is required to linking against global variables

// mem64_index8 returns memory operand equivalent to [reg*8]
mem64_index8 :: proc(reg: x86.Register) -> x86.Mem64 {
	return x86.mem64(x86.mem_make(x86.NONE, reg, 8, 0, x86.NONE))
}

emit_op_load :: proc(s: ^FuncCompilerState, addr: ir.Operand, dst: ir.Local) {
	switch addr in addr {
	case ir.Word:
		addr_op: x86.Mem64
		if addr <= u64(max(i32)) / 8 {
			addr_op = x86.mem64(x86.mem_base_disp(x86.NONE, i32(addr) * 8))
		} else {
			x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, i64(addr))
			addr_op = mem64_index8(x86.RAX)
		}

		switch dst in s.locals[dst] {
		case x86.GPR64: x86.emit_mov(&s.instr_buf, dst, addr_op)
		case StackSlot:
			x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, addr_op)
			x86.emit_mov(&s.instr_buf, stack_slot_mem(s, dst), x86.GPR64.RAX)
		}

	case ir.Global:
		global := s.globals[addr]
		if global.type in (bit_set[GlobalType]{.FUNC, .EXTERNAL_FUNC}) {
			// Global is a function, so instead of dereferencing, just load the address.
			src := x86.mem_rip_label(global.label)
			switch dst in s.locals[dst] {
			case x86.GPR64: x86.emit_lea(&s.instr_buf, dst, src)
			case StackSlot:
				x86.emit_lea(&s.instr_buf, x86.GPR64.RAX, src)
				x86.emit_mov(&s.instr_buf, stack_slot_mem(s, dst), x86.GPR64.RAX)
			}

			return
		}

		switch dst in s.locals[dst] {
		case x86.GPR64:
			emit_mov_r64_global(s, x86.GPR64.RAX, addr, real_address = true)
			x86.emit_mov(&s.instr_buf, dst, x86.mem64(x86.mem_base_only(x86.RAX)))
		case StackSlot:
			emit_mov_r64_global(s, x86.GPR64.RAX, addr, real_address = true)
			x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, x86.mem64(x86.mem_base_only(x86.RAX)))
			x86.emit_mov(&s.instr_buf, stack_slot_mem(s, dst), x86.GPR64.RAX)
		}
	case ir.Local: switch addr in s.locals[addr] {
			case x86.GPR64: switch dst in s.locals[dst] {
					case x86.GPR64: x86.emit_mov(&s.instr_buf, dst, mem64_index8(x86.Register(addr) | x86.REG_GPR64))
					case StackSlot:
						x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, mem64_index8(x86.Register(addr) | x86.REG_GPR64))
						x86.emit_mov(&s.instr_buf, stack_slot_mem(s, dst), x86.GPR64.RAX)
					}
			case StackSlot: switch dst in s.locals[dst] {
					case x86.GPR64:
						x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, stack_slot_mem(s, addr))
						x86.emit_mov(&s.instr_buf, dst, mem64_index8(x86.RAX))
					case StackSlot:
						x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, stack_slot_mem(s, addr))
						x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, mem64_index8(x86.RAX))
						x86.emit_mov(&s.instr_buf, stack_slot_mem(s, dst), x86.GPR64.RAX)
					}
			}
	}
}

emit_op_store :: proc(s: ^FuncCompilerState, addr, val: ir.Operand) {
	defer x86.emit_nop_r64(&s.instr_buf, .RAX)
	RichOperand :: union {
		u64,
		i32,
		ir.Global,
		x86.GPR64,
		StackSlot,
	}

	rich :: proc(s: ^FuncCompilerState, op: ir.Operand) -> RichOperand {
		switch op in op {
		case ir.Word:
			if op <= u64(max(i32)) {
				return i32(op)
			}
			return op
		case ir.Global: return op
		case ir.Local: switch op in s.locals[op] {
				case x86.GPR64: return op
				case StackSlot: return op
				}
		}

		panic("invalid operand")
	}

	switch addr in rich(s, addr) {
	case ir.Word, i32:
		// *imm = <something>
		dst: x86.Mem64

		if p, ok := addr.(i32); ok && p < max(i32) / 8 {
			dst = x86.mem64(x86.mem_make(x86.NONE, x86.NONE, 1, p * 8, x86.NONE))
		} else {
			x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, i64(addr.(ir.Word)))
			dst = mem64_index8(x86.RAX)
		}

		switch val in rich(s, val) {
		// *imm = imm32
		case i32: x86.emit_mov(&s.instr_buf, dst, i32(val))
		case ir.Word:
			// *imm = imm64
			x86.emit_mov(&s.instr_buf, x86.GPR64.RDX, i64(val))
			x86.emit_mov(&s.instr_buf, dst, x86.GPR64.RDX)

		case ir.Global:
			// *imm = &global
			emit_mov_r64_global(s, x86.GPR64.RDX, val, real_address = false)
			x86.emit_mov(&s.instr_buf, dst, x86.GPR64.RDX)

		case x86.GPR64: // *imm = reg
				x86.emit_mov(&s.instr_buf, dst, val)

		case StackSlot:
			// *imm = stack_slot
			x86.emit_mov(&s.instr_buf, x86.GPR64.RDX, stack_slot_mem(s, val))
			x86.emit_mov(&s.instr_buf, dst, x86.GPR64.RDX)
		}

	case ir.Global:
		// *global = <something>
		emit_mov_r64_global(s, x86.GPR64.RAX, addr, real_address = true)
		dst := x86.mem64(x86.mem_base_only(x86.RAX))

		switch val in rich(s, val) {
		case ir.Word:
			// *global = imm64
			x86.emit_mov(&s.instr_buf, x86.GPR64.RDX, i64(val))
			x86.emit_mov(&s.instr_buf, dst, x86.GPR64.RDX)

		case i32: // *global = imm32
				x86.emit_mov(&s.instr_buf, dst, val)

		case ir.Global:
			// *global = &global
			emit_mov_r64_global(s, x86.GPR64.RDX, val, real_address = false)
			x86.emit_mov(&s.instr_buf, dst, x86.GPR64.RDX)

		case x86.GPR64: // *global = reg
				x86.emit_mov(&s.instr_buf, dst, val)

		case StackSlot:
			// *global = stack_slot
			x86.emit_mov(&s.instr_buf, x86.GPR64.RDX, stack_slot_mem(s, val))
			x86.emit_mov(&s.instr_buf, dst, x86.GPR64.RDX)

		}

	case x86.GPR64:
		// *reg = <something>
		dst := mem64_index8(x86.Register(addr) | x86.REG_GPR64)
		switch val in rich(s, val) {
		case ir.Word:
			// *reg = imm64
			x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, i64(val))
			x86.emit_mov(&s.instr_buf, dst, x86.GPR64.RAX)

		case i32: // *reg = imm32
				x86.emit_mov(&s.instr_buf, dst, val)

		case ir.Global:
			// *reg = &global
			emit_mov_r64_global(s, x86.GPR64.RDX, val, real_address = false)
			x86.emit_mov(&s.instr_buf, dst, x86.GPR64.RDX)

		case x86.GPR64: // *reg = reg
				x86.emit_mov(&s.instr_buf, dst, val)

		case StackSlot:
			// *reg = stack_slot
			x86.emit_mov(&s.instr_buf, x86.GPR64.RDX, stack_slot_mem(s, val))
			x86.emit_mov(&s.instr_buf, dst, x86.GPR64.RDX)
		}

	case StackSlot:
		// *stack_slot = <something>
		x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, stack_slot_mem(s, addr))
		dst := mem64_index8(x86.RAX)

		switch val in rich(s, val) {
		case ir.Word:
			// *stack_slot = imm64
			x86.emit_mov(&s.instr_buf, x86.GPR64.RDX, i64(val))
			x86.emit_mov(&s.instr_buf, dst, x86.GPR64.RDX)

		case i32: // *stack_slot = imm32
				x86.emit_mov(&s.instr_buf, dst, val)

		case ir.Global:
			// *stack_slot = &global
			emit_mov_r64_global(s, x86.GPR64.RDX, val, real_address = false)
			x86.emit_mov(&s.instr_buf, dst, x86.GPR64.RDX)

		case x86.GPR64: // *stack_slot = reg
				x86.emit_mov(&s.instr_buf, dst, val)

		case StackSlot:
			// *stack_slot = stack_slot
			x86.emit_mov(&s.instr_buf, x86.GPR64.RDX, stack_slot_mem(s, val))
			x86.emit_mov(&s.instr_buf, dst, x86.GPR64.RDX)
		}
	}
}

emit_mov_r64_global :: proc(s: ^CompilerState, dst: x86.GPR64, src: ir.Global, real_address := true) {
	switch global := s.globals[src]; global.type {
	case .DATA:
		append(
			&s.instr_buf,
			x86.Instruction {
				mnemonic = .MOV,
				ops = {x86.op_gpr64(dst), x86.op_imm_label(global.label), {}, {}},
				operand_count = 2,
			},
		)
		if !real_address {
			x86.emit_shr(&s.instr_buf, dst, 3)
		}

	case .FUNC, .EXTERNAL_FUNC:
		append(
				&s.instr_buf,
				x86.Instruction {
					mnemonic = .LEA,
					ops = {x86.op_gpr64(dst), x86.op_mem(x86.mem_rip_label(global.label), 4), {}, {}},
					operand_count = 2,
				},
			)
	}
}

stack_slot_mem :: proc(s: ^FuncCompilerState, ss: StackSlot) -> x86.Mem64 {
	slot := ss - s.rsp_stack_slot
	disp := -i32(slot * 8)
	return x86.mem64(x86.mem_base_disp(x86.RSP, disp))
}

emit_lea_to_slot :: proc(s: ^FuncCompilerState, dst: Slot, src: StackSlot) {
	switch dst in dst {
	case x86.GPR64:
		x86.emit_lea_r64_m(&s.instr_buf, dst, stack_slot_mem(s, src).mem)
		x86.emit_shr(&s.instr_buf, dst, 3)
	case StackSlot:
		x86.emit_lea_r64_m(&s.instr_buf, .RAX, stack_slot_mem(s, src).mem)
		x86.emit_shr(&s.instr_buf, x86.GPR64.RAX, 3)
		x86.emit_mov_m64_r64(&s.instr_buf, stack_slot_mem(s, dst), .RAX)
	}
}
