#+private
package x86

import "core:io"
import "dep:rexcode/isa"
import "dep:rexcode/isa/x86"

import "src:ir"

aaaa :: proc(w: io.Writer, tu: ir.TranslationUnit) {

}

compile :: proc(dst: ^[dynamic]x86.Instruction, tu: ir.TranslationUnit) {
}

CompileState :: struct {
	instr:  [dynamic]x86.Instruction,
	labels: [dynamic]x86.Label_Definition,
}

compile_func :: proc(s: ^CompileState, f: ir.FuncDef, regs: map[ir.Local]Slot) -> u32 {
	func_label := isa.label(&s.labels, &s.instr)

	// local_offset :  map[ir.Local]

	stack_size: uint = 0

	for local in f.locals {
		stack_size += local.size
	}

	max_slot: StackSlot = 0

	for _, slot in regs {
		s := slot.(StackSlot) or_continue
		max_slot = max(max_slot, s)
	}

	for block in f.blocks {
		for instr in block.data {
			switch instr in instr {
			case ir.Instr2:
			case ir.Instr1:
			case ir.Load:
			case ir.Store:
			case ir.Call:
			case ir.Phi:
			}
		}
	}

	return func_label
}

emit_mov_stack :: proc(s: ^CompileState, dst: Slot, offset: int) {
	switch dst in dst {

	case x86.GPR64: x86.emit_mov_r64_m64(&s.instr, dst, x86.mem64(x86.mem_base_disp(x86.RSP, i32(offset) * 8)))
	case StackSlot:
	}
}

/*

   Stack grows to the right.
   (<- higher address   lower addresses ->)

   Calling convention:

   Each stack frame looks like this:
   [return pointer] [arguments] [locals]
	  RSP ^


   Before call:
   [RP] [args] [locals]
 RSP^


   After call:
   [RP] [args] [locals] [registers] [RP] [arguments]
                                  RSP^
   
   After return:

   RAX contains return value
   RSP is moved according to the return pointer
   [RP] [args] [locals] [registers] [RP] [arguments]
  RSP^

   Caller may save registers in any format required.
   */
