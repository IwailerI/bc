package x86

import "core:log"
import "core:rexcode/isa/x86"
import "core:strings"
import "core:testing"
import "src:ir"

@(test)
test_add :: proc(t: ^testing.T) {
	// s := FuncCompilerState{}
	// s.regs[1] = .RAX
	// s.regs[2] = StackSlot(6)
	// s.regs[3] = .R8
	//
	// emit_op_add(&s, ir.Local(1), ir.Local(2), 3)
	// info := make([dynamic]x86.Instruction_Info, len(s.instr_buf))
	//
	// sb: strings.Builder
	// // x86.sbprint(&sb, s.instr_buf[:], info[:]label_bufbels[:]))
	//
	// log.info(strings.to_string(sb))
}
