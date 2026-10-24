package x86

import "core:log"
import "core:rexcode/isa/x86"
import "src:ir"

emit_parallel_move :: proc(s: ^FuncCompilerState, moves: [x86.GPR64]ir.Operand) {
	log.debugf("%#w", moves)
	#force_inline emit_parallel_move_generic(s, moves, proc(s: ^FuncCompilerState, dst: x86.GPR64, src: ir.Operand) {
		emit_mov_to_gpr(s, src, dst)
	}, proc(s: ^FuncCompilerState, a, b: x86.GPR64) {
		x86.emit_xchg(&s.instr_buf, a, b)
	}, proc(s: ^FuncCompilerState, l: ir.Local) -> Slot {
		return s.locals[l]
	})
}

// moves[dst] = src
emit_parallel_move_generic :: proc(
	s: $T,
	moves: [x86.GPR64]ir.Operand,
	$emit_move: proc(s: T, dst: x86.GPR64, src: ir.Operand),
	$emit_swap: proc(s: T, a, b: x86.GPR64),
	$resolve: proc(s: T, l: ir.Local) -> Slot,
) {
	has_final_value: bit_set[x86.GPR64]
	value_uses: [x86.GPR64]int

	moves_left := 0

	no_longer_used :: proc(s: T, value_uses: ^[x86.GPR64]int, val: ir.Operand) {
		local, is_local := val.(ir.Local)
		if !is_local {
			return
		}

		slot := resolve(s, local)
		reg, is_gpr64 := slot.(x86.GPR64)
		if !is_gpr64 {
			return
		}

		value_uses[reg] -= 1
	}

	for src, dst in moves {
		if src == nil {
			continue
		}

		moves_left += 1

		local := src.(ir.Local) or_continue
		reg := resolve(s, local).(x86.GPR64) or_continue

		if dst == reg {
			moves_left -= 1
			has_final_value |= {dst}
		} else {
			value_uses[reg] += 1
		}
	}

	for found := true; found && moves_left > 0; {
		found = false
		for src, dst in moves {
			if src == nil || value_uses[dst] > 0 || dst in has_final_value {
				continue
			}

			found = true

			emit_move(s, dst, src)
			no_longer_used(s, &value_uses, src)
			has_final_value |= {dst}
			moves_left -= 1
		}
	}

	// only simple loops remain: A -> B -> ... -> A
	// since DST may only be a register, only pairs (register, register) remain
	// there may be multiple loops
	regs: [dynamic]x86.GPR64
	defer delete(regs)

	for moves_left > 0 {
		// find a register without final value
		start: x86.GPR64
		find_start: {
			for src, dst in moves {
				if src != nil && dst not_in has_final_value {
					start = dst
					break find_start
				}
			}

			unreachable()
		}

		clear(&regs)
		append(&regs, start, resolve(s, moves[start].(ir.Local)).(x86.GPR64))
		for regs[0] != regs[len(regs) - 1] {
			last := regs[len(regs) - 1]
			append(&regs, resolve(s, moves[last].(ir.Local)).(x86.GPR64))
		}
		pop(&regs)

		for i in 0 ..< len(regs) - 1 {
			emit_swap(s, regs[i], regs[i + 1])
		}

		moves_left -= len(regs)
		for reg in regs {
			has_final_value |= {reg}
		}
	}
}
