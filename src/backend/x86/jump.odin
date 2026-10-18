package x86

import "core:rexcode/isa/x86"
import "src:ir"

emit_jump :: proc(s: ^FuncCompilerState, dst: ir.Label) {
	x86.emit_jmp(&s.instr_buf, x86.mem_rip_label(u32(s.labels[dst])))
}

emit_jump_nz :: proc(s: ^FuncCompilerState, op: ir.Operand, dst: ir.Label) {
	emit_mov_to_gpr(s, op, .RAX)
	x86.emit_test(&s.instr_buf, x86.GPR64.RAX, x86.GPR64.RAX)
	x86.emit_rel(&s.instr_buf, .JNZ, u32(s.labels[dst]))
}

emit_jump_z :: proc(s: ^FuncCompilerState, op: ir.Operand, dst: ir.Label) {
	emit_mov_to_gpr(s, op, .RAX)
	x86.emit_test(&s.instr_buf, x86.GPR64.RAX, x86.GPR64.RAX)
	x86.emit_rel(&s.instr_buf, .JZ, u32(s.labels[dst]))
}
