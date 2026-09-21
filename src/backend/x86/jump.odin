package x86

import "core:rexcode/isa/x86"
import "src:ir"

emit_jump :: proc(s: ^FuncCompilerState, dst: ir.Label) {
	x86.emit_jmp(&s.instr_buf, x86.mem_rip_label(u32(s.labels[dst])))
}

emit_cond :: proc(s: ^FuncCompilerState, non_zero, zero: ir.Label, cond: ir.Operand) {
	emit_mov_to_gpr(s, cond, .RAX)
	x86.emit_test(&s.instr_buf, x86.GPR64.RAX, x86.GPR64.RAX)

	switch {
	case non_zero == 0: x86.emit_rel(&s.instr_buf, .JZ, u32(s.labels[zero]))
	case zero == 0: x86.emit_rel(&s.instr_buf, .JNZ, u32(s.labels[non_zero]))
	case:
		x86.emit_rel(&s.instr_buf, .JNZ, u32(s.labels[non_zero]))
		x86.emit_jmp(&s.instr_buf, x86.mem_rip_label(u32(s.labels[zero])))
	}
}
