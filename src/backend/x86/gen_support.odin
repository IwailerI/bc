package x86

import "core:rexcode/isa/x86"

import "src:ir"

in_range :: proc "contextless" (val: ir.Operand, lo: i64, hi: i64) -> bool {
	v := i64(val.(ir.Word) or_return)
	return lo <= v && v <= hi
}

emit_mov_r64_global :: proc(instructions: ^[dynamic]x86.Instruction, dst: x86.GPR64, label: u32) {
	append(
		instructions,
		x86.Instruction {
			mnemonic = .MOV,
			ops = {x86.op_gpr64(dst), x86.op_imm_label(label), {}, {}},
			operand_count = 2,
		},
	)
}

stack_slot_mem :: proc "contextless" (s: StackSlot) -> x86.Mem64 {
	return x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s * 8)))
}
