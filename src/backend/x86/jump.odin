package x86

import "core:log"
import "core:rexcode/isa/x86"
import "src:ir"

emit_jump :: proc(s: ^FuncCompilerState, dst: ir.Label) {
	log.debugf("found jump to %d", dst)
	x86.emit_rel(&s.instr_buf, .JMP, u32(s.labels[dst]))
}

emit_jump_nz :: proc(s: ^FuncCompilerState, op: ir.Operand, dst: ir.Label) {
	log.debugf("found jump_nz to %d", dst)
	emit_mov_to_gpr(s, op, .RAX)
	x86.emit_test(&s.instr_buf, x86.GPR64.RAX, x86.GPR64.RAX)
	x86.emit_rel(&s.instr_buf, .JNZ, u32(s.labels[dst]))
}

emit_jump_z :: proc(s: ^FuncCompilerState, op: ir.Operand, dst: ir.Label) {
	log.debugf("found jump_z to %d", dst)
	emit_mov_to_gpr(s, op, .RAX)
	x86.emit_test(&s.instr_buf, x86.GPR64.RAX, x86.GPR64.RAX)
	x86.emit_rel(&s.instr_buf, .JZ, u32(s.labels[dst]))
}
