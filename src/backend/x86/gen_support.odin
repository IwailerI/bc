// This file defines supporting functions for the generated file.
package x86

import "core:fmt"
import "core:rexcode/isa/x86"

import "src:ir"

in_range :: proc "contextless" (val: ir.Operand, lo: i64, hi: i64) -> bool {v := i64(val.(ir.Word) or_return)
	return lo <= v && v <= hi
}

emit_mov_r64_global :: proc(s: ^FuncCompilerState, dst: x86.GPR64, src: ir.Global) {
	label := s.globals[src]
	if src in s.rip_relative_globals {
		x86.emit_mov(&s.instr_buf, dst, x86.mem64(x86.mem_rip_label(label)))
	} else {
		append(
			&s.instr_buf,
			x86.Instruction {
				mnemonic = .MOV,
				ops = {x86.op_gpr64(dst), x86.op_imm_label(label), {}, {}},
				operand_count = 2,
			},
		)
	}

}

stack_slot_mem :: proc "contextless" (s: StackSlot) -> x86.Mem64 {
	return x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s * 8)))
}

operand_eq :: proc(s: ^FuncCompilerState, a, b: ir.Operand) -> bool {
	if a == b {
		return true
	}

	a, ok_a := a.(ir.Local)
	b, ok_b := b.(ir.Local)

	return ok_a && ok_b && s.locals[a] == s.locals[b]
}

func_addr_mem :: proc(s: ^FuncCompilerState, g: ir.Global) -> x86.Mem64 {
	fmt.assertf(g in s.rip_relative_globals, "global %d is not a function", g)
	label := s.globals[g]
	return x86.mem64(x86.mem_rip_label(label))
}
