package x86

import "core:rexcode/isa/x86"

import "src:ir"

emit_op_load :: proc(s: ^FuncCompilerState, addr: ir.Operand, dst: ir.Local) {
	switch addr in addr {
	case ir.Word: switch dst in s.locals[dst] {
			case x86.GPR64:
				x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, i64(addr))
				x86.emit_mov(&s.instr_buf, dst, x86.mem64(x86.mem_base_only(x86.RAX)))
			case StackSlot:
				x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, i64(addr))
				x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, x86.mem64(x86.mem_base_only(x86.RAX)))
				x86.emit_mov(&s.instr_buf, stack_slot_mem(s, dst), x86.GPR64.RAX)
			}

	case ir.Global:
		global := s.globals[addr]
		if global.type in (bit_set[GlobalType]{.FUNC, .EXTERNAL_FUNC}) {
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
			emit_mov_r64_global(s, x86.GPR64.RAX, addr)
			x86.emit_mov(&s.instr_buf, dst, x86.mem64(x86.mem_base_only(x86.RAX)))
		case StackSlot:
			emit_mov_r64_global(s, x86.GPR64.RAX, addr)
			x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, x86.mem64(x86.mem_base_only(x86.RAX)))
			x86.emit_mov(&s.instr_buf, stack_slot_mem(s, dst), x86.GPR64.RAX)
		}
	case ir.Local: switch addr in s.locals[addr] {
			case x86.GPR64: switch dst in s.locals[dst] {
					case x86.GPR64:
						x86.emit_mov(
								&s.instr_buf,
								dst,
								x86.mem64(x86.mem_base_only(x86.Register(addr) | x86.REG_GPR64)),
							)
					case StackSlot:
						x86.emit_mov(
							&s.instr_buf,
							x86.GPR64.RAX,
							x86.mem64(x86.mem_base_only(x86.Register(addr) | x86.REG_GPR64)),
						)
						x86.emit_mov(&s.instr_buf, stack_slot_mem(s, dst), x86.GPR64.RAX)
					}
			case StackSlot: switch dst in s.locals[dst] {
					case x86.GPR64:
						x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, stack_slot_mem(s, addr))
						x86.emit_mov(&s.instr_buf, dst, x86.mem64(x86.mem_base_only(x86.RAX)))
					case StackSlot:
						x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, stack_slot_mem(s, addr))
						x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, x86.mem64(x86.mem_base_only(x86.RAX)))
						x86.emit_mov(&s.instr_buf, stack_slot_mem(s, dst), x86.GPR64.RAX)
					}
			}
	}
}

emit_op_store :: proc(s: ^FuncCompilerState, addr, val: ir.Operand) {
	RichOperand :: union {
		ir.Word,
		ir.Global,
		x86.GPR64,
		StackSlot,
	}

	rich :: proc(s: ^FuncCompilerState, op: ir.Operand) -> RichOperand {
		switch op in op {
		case ir.Word: return op
		case ir.Global: return op
		case ir.Local: switch op in s.locals[op] {
				case x86.GPR64: return op
				case StackSlot: return op
				}
		}

		panic("invalid operand")
	}

	switch addr in rich(s, addr) {
	case ir.Word:
		// *imm = <something>
		x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, i64(addr))
		dst := x86.mem64(x86.mem_base_only(x86.RAX))

		switch val in rich(s, val) {
		case ir.Word:
			// *imm = imm
			x86.emit_mov(&s.instr_buf, x86.GPR64.RDX, i64(val))
			x86.emit_mov(&s.instr_buf, dst, x86.GPR64.RDX)

		case ir.Global:
			// *imm = &global
			emit_mov_r64_global(s, x86.GPR64.RDX, val)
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
		emit_mov_r64_global(s, x86.GPR64.RAX, addr)
		dst := x86.mem64(x86.mem_base_only(x86.RAX))

		switch val in rich(s, val) {
		case ir.Word:
			// *global = imm
			x86.emit_mov(&s.instr_buf, x86.GPR64.RDX, i64(val))
			x86.emit_mov(&s.instr_buf, dst, x86.GPR64.RDX)

		case ir.Global:
			// *global = &global
			emit_mov_r64_global(s, x86.GPR64.RDX, val)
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
		dst := x86.mem64(x86.mem_base_only(x86.Register(addr) | x86.REG_GPR64))
		switch val in rich(s, val) {
		case ir.Word:
			// *reg = imm
			x86.emit_mov(&s.instr_buf, x86.GPR64.RAX, i64(val))
			x86.emit_mov(&s.instr_buf, dst, x86.GPR64.RAX)

		case ir.Global:
			// *reg = &global
			emit_mov_r64_global(s, x86.GPR64.RDX, val)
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
		dst := x86.mem64(x86.mem_base_only(x86.RAX))

		switch val in rich(s, val) {
		case ir.Word:
			// *stack_slot = imm
			x86.emit_mov(&s.instr_buf, x86.GPR64.RDX, i64(val))
			x86.emit_mov(&s.instr_buf, dst, x86.GPR64.RDX)

		case ir.Global:
			// *stack_slot = &global
			emit_mov_r64_global(s, x86.GPR64.RDX, val)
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
