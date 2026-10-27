// This file defines supporting functions for the generated file.
package x86

import "core:rexcode/isa/x86"

import "src:ir"

in_range :: proc "contextless" (val: ir.Operand, lo: i64, hi: i64) -> bool {v := i64(val.(ir.Word) or_return)
	return lo <= v && v <= hi
}

emit_mov_r64_global :: proc(s: ^FuncCompilerState, dst: x86.GPR64, src: ir.Global) {
	operand: x86.Operand

	label := s.globals[src]
	if src in s.is_func {
		operand = x86.op_mem(x86.mem_rip_label(label), 4)
	} else {
		operand = x86.op_imm_label(label)
	}
	append(
		&s.instr_buf,
		x86.Instruction{mnemonic = .LEA, ops = {x86.op_gpr64(dst), operand, {}, {}}, operand_count = 2},
	)

}

stack_slot_mem :: proc(s: ^FuncCompilerState, ss: StackSlot) -> x86.Mem64 {
	slot := ss - s.rsp_stack_slot
	disp := -i32(slot * 8)
	return x86.mem64(x86.mem_base_disp(x86.RSP, disp))
}

operand_eq :: proc(s: ^FuncCompilerState, a, b: ir.Operand) -> bool {
	if a == b {
		return true
	}

	a, ok_a := a.(ir.Local)
	b, ok_b := b.(ir.Local)

	return ok_a && ok_b && s.locals[a] == s.locals[b]
}
