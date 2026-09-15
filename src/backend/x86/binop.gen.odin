// Generated file. DO NOT EDIT.
package x86

import "core:rexcode/isa/x86"
import "src:ir"

emit_op_add :: proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local) {

	T :: enum u8 {
		GPR,
		STACK,
		IMM,
		GLOBAL,
	}
	S :: bit_field u8 {
		lhs: T | 2,
		rhs: T | 2,
		dst: T | 1,
	}

	lhs_t, rhs_t, dst_t: T

	switch lhs in lhs {
	case ir.Local:
		_, is_stack := s.regs[lhs].(StackSlot)
		lhs_t = .STACK if is_stack else .GPR
	case ir.Word: lhs_t = .IMM
	case ir.Global: lhs_t = .GLOBAL
	}

	switch rhs in rhs {
	case ir.Local:
		_, is_stack := s.regs[rhs].(StackSlot)
		rhs_t = .STACK if is_stack else .GPR
	case ir.Word: rhs_t = .IMM
	case ir.Global: rhs_t = .GLOBAL
	}

	switch dst in s.regs[dst] {
	case StackSlot: dst_t = .STACK
	case x86.GPR64: dst_t = .GPR
	}

	switch (S{lhs = lhs_t, rhs = rhs_t, dst = dst_t}) {
	case S{lhs = .IMM, rhs = .IMM, dst = .GPR}: switch {
			case in_range(lhs, -2147483648, 2147483647):
				x86.emit_mov_r64_imm64(&s.instr, s.regs[dst].(x86.GPR64), i64(rhs.(ir.Word)))
				x86.emit_add_r64_imm32(&s.instr, s.regs[dst].(x86.GPR64), i32(i64(lhs.(ir.Word))))
			case in_range(rhs, -2147483648, 2147483647):
				x86.emit_mov_r64_imm64(&s.instr, s.regs[dst].(x86.GPR64), i64(lhs.(ir.Word)))
				x86.emit_add_r64_imm32(&s.instr, s.regs[dst].(x86.GPR64), i32(i64(rhs.(ir.Word))))
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .GPR}: switch {
			case in_range(lhs, -2147483648, 2147483647):
				x86.emit_mov_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_imm32(&s.instr, s.regs[dst].(x86.GPR64), i32(i64(lhs.(ir.Word))))
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .GPR}: switch {
			case lhs == ir.Word(1) && rhs == dst: x86.emit_inc_r64(&s.instr, s.regs[dst].(x86.GPR64))
			case lhs == ir.Word(1):
				x86.emit_mov_r64_imm32(&s.instr, s.regs[dst].(x86.GPR64), i32(i64(lhs.(ir.Word))))
				x86.emit_inc_r64(&s.instr, s.regs[dst].(x86.GPR64))
			case rhs == dst:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_add_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			case true:
				x86.emit_mov_r64_imm64(&s.instr, s.regs[dst].(x86.GPR64), i64(lhs.(ir.Word)))
				x86.emit_add_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), s.regs[rhs.(ir.Local)].(x86.GPR64))
			case in_range(lhs, -2147483648, 2147483647):
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_imm32(&s.instr, s.regs[dst].(x86.GPR64), i32(i64(lhs.(ir.Word))))
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .STACK}: switch {
			case lhs == ir.Word(1):
				x86.emit_mov_m64_imm32(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					i32(i64(lhs.(ir.Word))),
				)
				x86.emit_inc_m64(&s.instr, x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))))
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .GPR}: switch {
			case lhs == ir.Word(1):
				x86.emit_mov_r64_imm32(&s.instr, s.regs[dst].(x86.GPR64), i32(i64(lhs.(ir.Word))))
				x86.emit_inc_r64(&s.instr, s.regs[dst].(x86.GPR64))
			case true:
				x86.emit_mov_r64_imm64(&s.instr, s.regs[dst].(x86.GPR64), i64(lhs.(ir.Word)))
				x86.emit_add_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
			case in_range(lhs, -2147483648, 2147483647):
				x86.emit_mov_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_imm32(&s.instr, s.regs[dst].(x86.GPR64), i32(i64(lhs.(ir.Word))))
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .STACK}: switch {
			case lhs == ir.Word(1) && rhs == dst:
				x86.emit_inc_m64(&s.instr, x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))))
			case lhs == ir.Word(1):
				x86.emit_mov_m64_imm32(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					i32(i64(lhs.(ir.Word))),
				)
				x86.emit_inc_m64(&s.instr, x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))))
			case rhs == dst:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_add_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .GPR}: switch {
			case in_range(rhs, -2147483648, 2147483647):
				x86.emit_mov_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_imm32(&s.instr, s.regs[dst].(x86.GPR64), i32(i64(rhs.(ir.Word))))
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), s.regs[rhs.(ir.Local)].(x86.GPR64))
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .GPR}: switch {
			case lhs == dst && rhs == ir.Word(1): x86.emit_inc_r64(&s.instr, s.regs[dst].(x86.GPR64))
			case rhs == ir.Word(1):
				x86.emit_mov_r64_imm32(&s.instr, s.regs[dst].(x86.GPR64), i32(i64(rhs.(ir.Word))))
				x86.emit_inc_r64(&s.instr, s.regs[dst].(x86.GPR64))
			case lhs == dst && in_range(rhs, -2147483648, 2147483647):
				x86.emit_add_r64_imm32(&s.instr, s.regs[dst].(x86.GPR64), i32(i64(rhs.(ir.Word))))
			case lhs == dst:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(rhs.(ir.Word)))
				x86.emit_add_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			case true:
				x86.emit_mov_r64_imm64(&s.instr, s.regs[dst].(x86.GPR64), i64(rhs.(ir.Word)))
				x86.emit_add_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), s.regs[lhs.(ir.Local)].(x86.GPR64))
			case in_range(rhs, -2147483648, 2147483647):
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_imm32(&s.instr, s.regs[dst].(x86.GPR64), i32(i64(rhs.(ir.Word))))
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .STACK}: switch {
			case rhs == ir.Word(1):
				x86.emit_mov_m64_imm32(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					i32(i64(rhs.(ir.Word))),
				)
				x86.emit_inc_m64(&s.instr, x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))))
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), s.regs[lhs.(ir.Local)].(x86.GPR64))
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .GPR}: switch {
			case lhs == dst:
				x86.emit_add_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), s.regs[rhs.(ir.Local)].(x86.GPR64))
			case rhs == dst:
				x86.emit_add_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), s.regs[lhs.(ir.Local)].(x86.GPR64))
			case true:
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), s.regs[lhs.(ir.Local)].(x86.GPR64))
			case true:
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), s.regs[rhs.(ir.Local)].(x86.GPR64))
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_r64(&s.instr, .RAX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_r64(&s.instr, .RAX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .GPR}: switch {
			case lhs == dst:
				x86.emit_add_r64_m64(
						&s.instr,
						s.regs[dst].(x86.GPR64),
						x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
					)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), s.regs[lhs.(ir.Local)].(x86.GPR64))
			case true:
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .STACK}: switch {
			case rhs == dst:
				x86.emit_add_m64_r64(
						&s.instr,
						x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
						s.regs[lhs.(ir.Local)].(x86.GPR64),
					)
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .GPR}: switch {
			case rhs == ir.Word(1):
				x86.emit_mov_r64_imm32(&s.instr, s.regs[dst].(x86.GPR64), i32(i64(rhs.(ir.Word))))
				x86.emit_inc_r64(&s.instr, s.regs[dst].(x86.GPR64))
			case true:
				x86.emit_mov_r64_imm64(&s.instr, s.regs[dst].(x86.GPR64), i64(rhs.(ir.Word)))
				x86.emit_add_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
			case in_range(rhs, -2147483648, 2147483647):
				x86.emit_mov_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_imm32(&s.instr, s.regs[dst].(x86.GPR64), i32(i64(rhs.(ir.Word))))
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .STACK}: switch {
			case lhs == dst && rhs == ir.Word(1):
				x86.emit_inc_m64(&s.instr, x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))))
			case rhs == ir.Word(1):
				x86.emit_mov_m64_imm32(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					i32(i64(rhs.(ir.Word))),
				)
				x86.emit_inc_m64(&s.instr, x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))))
			case lhs == dst && in_range(rhs, -2147483648, 2147483647):
				x86.emit_add_m64_imm32(
						&s.instr,
						x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
						i32(i64(rhs.(ir.Word))),
					)
			case lhs == dst:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(rhs.(ir.Word)))
				x86.emit_add_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .GPR}: switch {
			case rhs == dst:
				x86.emit_add_r64_m64(
						&s.instr,
						s.regs[dst].(x86.GPR64),
						x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
					)
			case true:
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), s.regs[rhs.(ir.Local)].(x86.GPR64))
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .STACK}: switch {
			case lhs == dst:
				x86.emit_add_m64_r64(
						&s.instr,
						x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
						s.regs[rhs.(ir.Local)].(x86.GPR64),
					)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_m64(
					&s.instr,
					s.regs[dst].(x86.GPR64),
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_add_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case: unreachable()
	}
}
emit_op_sub :: proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local) {

	T :: enum u8 {
		GPR,
		STACK,
		IMM,
		GLOBAL,
	}
	S :: bit_field u8 {
		lhs: T | 2,
		rhs: T | 2,
		dst: T | 1,
	}

	lhs_t, rhs_t, dst_t: T

	switch lhs in lhs {
	case ir.Local:
		_, is_stack := s.regs[lhs].(StackSlot)
		lhs_t = .STACK if is_stack else .GPR
	case ir.Word: lhs_t = .IMM
	case ir.Global: lhs_t = .GLOBAL
	}

	switch rhs in rhs {
	case ir.Local:
		_, is_stack := s.regs[rhs].(StackSlot)
		rhs_t = .STACK if is_stack else .GPR
	case ir.Word: rhs_t = .IMM
	case ir.Global: rhs_t = .GLOBAL
	}

	switch dst in s.regs[dst] {
	case StackSlot: dst_t = .STACK
	case x86.GPR64: dst_t = .GPR
	}

	switch (S{lhs = lhs_t, rhs = rhs_t, dst = dst_t}) {
	case S{lhs = .IMM, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_sub_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case: unreachable()
	}
}
emit_op_mul :: proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local) {

	T :: enum u8 {
		GPR,
		STACK,
		IMM,
		GLOBAL,
	}
	S :: bit_field u8 {
		lhs: T | 2,
		rhs: T | 2,
		dst: T | 1,
	}

	lhs_t, rhs_t, dst_t: T

	switch lhs in lhs {
	case ir.Local:
		_, is_stack := s.regs[lhs].(StackSlot)
		lhs_t = .STACK if is_stack else .GPR
	case ir.Word: lhs_t = .IMM
	case ir.Global: lhs_t = .GLOBAL
	}

	switch rhs in rhs {
	case ir.Local:
		_, is_stack := s.regs[rhs].(StackSlot)
		rhs_t = .STACK if is_stack else .GPR
	case ir.Word: rhs_t = .IMM
	case ir.Global: rhs_t = .GLOBAL
	}

	switch dst in s.regs[dst] {
	case StackSlot: dst_t = .STACK
	case x86.GPR64: dst_t = .GPR
	}

	switch (S{lhs = lhs_t, rhs = rhs_t, dst = dst_t}) {
	case S{lhs = .IMM, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_imul_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case: unreachable()
	}
}
emit_op_div :: proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local) {

	T :: enum u8 {
		GPR,
		STACK,
		IMM,
		GLOBAL,
	}
	S :: bit_field u8 {
		lhs: T | 2,
		rhs: T | 2,
		dst: T | 1,
	}

	lhs_t, rhs_t, dst_t: T

	switch lhs in lhs {
	case ir.Local:
		_, is_stack := s.regs[lhs].(StackSlot)
		lhs_t = .STACK if is_stack else .GPR
	case ir.Word: lhs_t = .IMM
	case ir.Global: lhs_t = .GLOBAL
	}

	switch rhs in rhs {
	case ir.Local:
		_, is_stack := s.regs[rhs].(StackSlot)
		rhs_t = .STACK if is_stack else .GPR
	case ir.Word: rhs_t = .IMM
	case ir.Global: rhs_t = .GLOBAL
	}

	switch dst in s.regs[dst] {
	case StackSlot: dst_t = .STACK
	case x86.GPR64: dst_t = .GPR
	}

	switch (S{lhs = lhs_t, rhs = rhs_t, dst = dst_t}) {
	case S{lhs = .IMM, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case: unreachable()
	}
}
emit_op_mod :: proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local) {

	T :: enum u8 {
		GPR,
		STACK,
		IMM,
		GLOBAL,
	}
	S :: bit_field u8 {
		lhs: T | 2,
		rhs: T | 2,
		dst: T | 1,
	}

	lhs_t, rhs_t, dst_t: T

	switch lhs in lhs {
	case ir.Local:
		_, is_stack := s.regs[lhs].(StackSlot)
		lhs_t = .STACK if is_stack else .GPR
	case ir.Word: lhs_t = .IMM
	case ir.Global: lhs_t = .GLOBAL
	}

	switch rhs in rhs {
	case ir.Local:
		_, is_stack := s.regs[rhs].(StackSlot)
		rhs_t = .STACK if is_stack else .GPR
	case ir.Word: rhs_t = .IMM
	case ir.Global: rhs_t = .GLOBAL
	}

	switch dst in s.regs[dst] {
	case StackSlot: dst_t = .STACK
	case x86.GPR64: dst_t = .GPR
	}

	switch (S{lhs = lhs_t, rhs = rhs_t, dst = dst_t}) {
	case S{lhs = .IMM, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cqo(&s.instr)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_idiv_r64(&s.instr, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case: unreachable()
	}
}
emit_op_shift_l :: proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local) {

	T :: enum u8 {
		GPR,
		STACK,
		IMM,
		GLOBAL,
	}
	S :: bit_field u8 {
		lhs: T | 2,
		rhs: T | 2,
		dst: T | 1,
	}

	lhs_t, rhs_t, dst_t: T

	switch lhs in lhs {
	case ir.Local:
		_, is_stack := s.regs[lhs].(StackSlot)
		lhs_t = .STACK if is_stack else .GPR
	case ir.Word: lhs_t = .IMM
	case ir.Global: lhs_t = .GLOBAL
	}

	switch rhs in rhs {
	case ir.Local:
		_, is_stack := s.regs[rhs].(StackSlot)
		rhs_t = .STACK if is_stack else .GPR
	case ir.Word: rhs_t = .IMM
	case ir.Global: rhs_t = .GLOBAL
	}

	switch dst in s.regs[dst] {
	case StackSlot: dst_t = .STACK
	case x86.GPR64: dst_t = .GPR
	}

	switch (S{lhs = lhs_t, rhs = rhs_t, dst = dst_t}) {
	case S{lhs = .IMM, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_shl_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case: unreachable()
	}
}
emit_op_shift_r :: proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local) {

	T :: enum u8 {
		GPR,
		STACK,
		IMM,
		GLOBAL,
	}
	S :: bit_field u8 {
		lhs: T | 2,
		rhs: T | 2,
		dst: T | 1,
	}

	lhs_t, rhs_t, dst_t: T

	switch lhs in lhs {
	case ir.Local:
		_, is_stack := s.regs[lhs].(StackSlot)
		lhs_t = .STACK if is_stack else .GPR
	case ir.Word: lhs_t = .IMM
	case ir.Global: lhs_t = .GLOBAL
	}

	switch rhs in rhs {
	case ir.Local:
		_, is_stack := s.regs[rhs].(StackSlot)
		rhs_t = .STACK if is_stack else .GPR
	case ir.Word: rhs_t = .IMM
	case ir.Global: rhs_t = .GLOBAL
	}

	switch dst in s.regs[dst] {
	case StackSlot: dst_t = .STACK
	case x86.GPR64: dst_t = .GPR
	}

	switch (S{lhs = lhs_t, rhs = rhs_t, dst = dst_t}) {
	case S{lhs = .IMM, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_shr_r64(&s.instr, .RAX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case: unreachable()
	}
}
emit_op_lt :: proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local) {

	T :: enum u8 {
		GPR,
		STACK,
		IMM,
		GLOBAL,
	}
	S :: bit_field u8 {
		lhs: T | 2,
		rhs: T | 2,
		dst: T | 1,
	}

	lhs_t, rhs_t, dst_t: T

	switch lhs in lhs {
	case ir.Local:
		_, is_stack := s.regs[lhs].(StackSlot)
		lhs_t = .STACK if is_stack else .GPR
	case ir.Word: lhs_t = .IMM
	case ir.Global: lhs_t = .GLOBAL
	}

	switch rhs in rhs {
	case ir.Local:
		_, is_stack := s.regs[rhs].(StackSlot)
		rhs_t = .STACK if is_stack else .GPR
	case ir.Word: rhs_t = .IMM
	case ir.Global: rhs_t = .GLOBAL
	}

	switch dst in s.regs[dst] {
	case StackSlot: dst_t = .STACK
	case x86.GPR64: dst_t = .GPR
	}

	switch (S{lhs = lhs_t, rhs = rhs_t, dst = dst_t}) {
	case S{lhs = .IMM, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setl_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case: unreachable()
	}
}
emit_op_le :: proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local) {

	T :: enum u8 {
		GPR,
		STACK,
		IMM,
		GLOBAL,
	}
	S :: bit_field u8 {
		lhs: T | 2,
		rhs: T | 2,
		dst: T | 1,
	}

	lhs_t, rhs_t, dst_t: T

	switch lhs in lhs {
	case ir.Local:
		_, is_stack := s.regs[lhs].(StackSlot)
		lhs_t = .STACK if is_stack else .GPR
	case ir.Word: lhs_t = .IMM
	case ir.Global: lhs_t = .GLOBAL
	}

	switch rhs in rhs {
	case ir.Local:
		_, is_stack := s.regs[rhs].(StackSlot)
		rhs_t = .STACK if is_stack else .GPR
	case ir.Word: rhs_t = .IMM
	case ir.Global: rhs_t = .GLOBAL
	}

	switch dst in s.regs[dst] {
	case StackSlot: dst_t = .STACK
	case x86.GPR64: dst_t = .GPR
	}

	switch (S{lhs = lhs_t, rhs = rhs_t, dst = dst_t}) {
	case S{lhs = .IMM, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setle_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case: unreachable()
	}
}
emit_op_gt :: proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local) {

	T :: enum u8 {
		GPR,
		STACK,
		IMM,
		GLOBAL,
	}
	S :: bit_field u8 {
		lhs: T | 2,
		rhs: T | 2,
		dst: T | 1,
	}

	lhs_t, rhs_t, dst_t: T

	switch lhs in lhs {
	case ir.Local:
		_, is_stack := s.regs[lhs].(StackSlot)
		lhs_t = .STACK if is_stack else .GPR
	case ir.Word: lhs_t = .IMM
	case ir.Global: lhs_t = .GLOBAL
	}

	switch rhs in rhs {
	case ir.Local:
		_, is_stack := s.regs[rhs].(StackSlot)
		rhs_t = .STACK if is_stack else .GPR
	case ir.Word: rhs_t = .IMM
	case ir.Global: rhs_t = .GLOBAL
	}

	switch dst in s.regs[dst] {
	case StackSlot: dst_t = .STACK
	case x86.GPR64: dst_t = .GPR
	}

	switch (S{lhs = lhs_t, rhs = rhs_t, dst = dst_t}) {
	case S{lhs = .IMM, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setg_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case: unreachable()
	}
}
emit_op_ge :: proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local) {

	T :: enum u8 {
		GPR,
		STACK,
		IMM,
		GLOBAL,
	}
	S :: bit_field u8 {
		lhs: T | 2,
		rhs: T | 2,
		dst: T | 1,
	}

	lhs_t, rhs_t, dst_t: T

	switch lhs in lhs {
	case ir.Local:
		_, is_stack := s.regs[lhs].(StackSlot)
		lhs_t = .STACK if is_stack else .GPR
	case ir.Word: lhs_t = .IMM
	case ir.Global: lhs_t = .GLOBAL
	}

	switch rhs in rhs {
	case ir.Local:
		_, is_stack := s.regs[rhs].(StackSlot)
		rhs_t = .STACK if is_stack else .GPR
	case ir.Word: rhs_t = .IMM
	case ir.Global: rhs_t = .GLOBAL
	}

	switch dst in s.regs[dst] {
	case StackSlot: dst_t = .STACK
	case x86.GPR64: dst_t = .GPR
	}

	switch (S{lhs = lhs_t, rhs = rhs_t, dst = dst_t}) {
	case S{lhs = .IMM, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setge_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case: unreachable()
	}
}
emit_op_eq :: proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local) {

	T :: enum u8 {
		GPR,
		STACK,
		IMM,
		GLOBAL,
	}
	S :: bit_field u8 {
		lhs: T | 2,
		rhs: T | 2,
		dst: T | 1,
	}

	lhs_t, rhs_t, dst_t: T

	switch lhs in lhs {
	case ir.Local:
		_, is_stack := s.regs[lhs].(StackSlot)
		lhs_t = .STACK if is_stack else .GPR
	case ir.Word: lhs_t = .IMM
	case ir.Global: lhs_t = .GLOBAL
	}

	switch rhs in rhs {
	case ir.Local:
		_, is_stack := s.regs[rhs].(StackSlot)
		rhs_t = .STACK if is_stack else .GPR
	case ir.Word: rhs_t = .IMM
	case ir.Global: rhs_t = .GLOBAL
	}

	switch dst in s.regs[dst] {
	case StackSlot: dst_t = .STACK
	case x86.GPR64: dst_t = .GPR
	}

	switch (S{lhs = lhs_t, rhs = rhs_t, dst = dst_t}) {
	case S{lhs = .IMM, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_sete_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case: unreachable()
	}
}
emit_op_neq :: proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local) {

	T :: enum u8 {
		GPR,
		STACK,
		IMM,
		GLOBAL,
	}
	S :: bit_field u8 {
		lhs: T | 2,
		rhs: T | 2,
		dst: T | 1,
	}

	lhs_t, rhs_t, dst_t: T

	switch lhs in lhs {
	case ir.Local:
		_, is_stack := s.regs[lhs].(StackSlot)
		lhs_t = .STACK if is_stack else .GPR
	case ir.Word: lhs_t = .IMM
	case ir.Global: lhs_t = .GLOBAL
	}

	switch rhs in rhs {
	case ir.Local:
		_, is_stack := s.regs[rhs].(StackSlot)
		rhs_t = .STACK if is_stack else .GPR
	case ir.Word: rhs_t = .IMM
	case ir.Global: rhs_t = .GLOBAL
	}

	switch dst in s.regs[dst] {
	case StackSlot: dst_t = .STACK
	case x86.GPR64: dst_t = .GPR
	}

	switch (S{lhs = lhs_t, rhs = rhs_t, dst = dst_t}) {
	case S{lhs = .IMM, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RDX, i64(rhs.(ir.Word)))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					{},
					/*<TODO>*/
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RDX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RDX)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RDX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_cmp_r64_r64(&s.instr, .RAX, .RDX)
				x86.emit_setne_r8(&s.instr, .AL)
				x86.emit_movzx_r64_r8(&s.instr, .RDX, .AL)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RDX,
				)
			}
	case: unreachable()
	}
}
emit_op_and :: proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local) {

	T :: enum u8 {
		GPR,
		STACK,
		IMM,
		GLOBAL,
	}
	S :: bit_field u8 {
		lhs: T | 2,
		rhs: T | 2,
		dst: T | 1,
	}

	lhs_t, rhs_t, dst_t: T

	switch lhs in lhs {
	case ir.Local:
		_, is_stack := s.regs[lhs].(StackSlot)
		lhs_t = .STACK if is_stack else .GPR
	case ir.Word: lhs_t = .IMM
	case ir.Global: lhs_t = .GLOBAL
	}

	switch rhs in rhs {
	case ir.Local:
		_, is_stack := s.regs[rhs].(StackSlot)
		rhs_t = .STACK if is_stack else .GPR
	case ir.Word: rhs_t = .IMM
	case ir.Global: rhs_t = .GLOBAL
	}

	switch dst in s.regs[dst] {
	case StackSlot: dst_t = .STACK
	case x86.GPR64: dst_t = .GPR
	}

	switch (S{lhs = lhs_t, rhs = rhs_t, dst = dst_t}) {
	case S{lhs = .IMM, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_and_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case: unreachable()
	}
}
emit_op_or :: proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local) {

	T :: enum u8 {
		GPR,
		STACK,
		IMM,
		GLOBAL,
	}
	S :: bit_field u8 {
		lhs: T | 2,
		rhs: T | 2,
		dst: T | 1,
	}

	lhs_t, rhs_t, dst_t: T

	switch lhs in lhs {
	case ir.Local:
		_, is_stack := s.regs[lhs].(StackSlot)
		lhs_t = .STACK if is_stack else .GPR
	case ir.Word: lhs_t = .IMM
	case ir.Global: lhs_t = .GLOBAL
	}

	switch rhs in rhs {
	case ir.Local:
		_, is_stack := s.regs[rhs].(StackSlot)
		rhs_t = .STACK if is_stack else .GPR
	case ir.Word: rhs_t = .IMM
	case ir.Global: rhs_t = .GLOBAL
	}

	switch dst in s.regs[dst] {
	case StackSlot: dst_t = .STACK
	case x86.GPR64: dst_t = .GPR
	}

	switch (S{lhs = lhs_t, rhs = rhs_t, dst = dst_t}) {
	case S{lhs = .IMM, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .IMM, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_imm64(&s.instr, .RAX, i64(lhs.(ir.Word)))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GLOBAL, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					{},
					/*<TODO>*/
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .GPR, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_r64(&s.instr, .RAX, s.regs[lhs.(ir.Local)].(x86.GPR64))
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .IMM, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_imm64(&s.instr, .RCX, i64(rhs.(ir.Word)))
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .GLOBAL, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					{},
					/*<TODO>*/
				)
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .GPR, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_r64(&s.instr, .RCX, s.regs[rhs.(ir.Local)].(x86.GPR64))
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .GPR}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_r64_r64(&s.instr, s.regs[dst].(x86.GPR64), .RAX)
			}
	case S{lhs = .STACK, rhs = .STACK, dst = .STACK}: switch {
			case true:
				x86.emit_mov_r64_m64(
					&s.instr,
					.RAX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[lhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_mov_r64_m64(
					&s.instr,
					.RCX,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[rhs.(ir.Local)].(StackSlot) * 8))),
				)
				x86.emit_or_r64_r64(&s.instr, .RAX, .RCX)
				x86.emit_mov_m64_r64(
					&s.instr,
					x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.regs[dst].(StackSlot) * 8))),
					.RAX,
				)
			}
	case: unreachable()
	}
}
