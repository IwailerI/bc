#+private
package x86

import "core:container/queue"
import "core:io"
import "core:rexcode/isa"
import "core:rexcode/isa/x86"

import "src:ir"
import "src:ir/passes"

aaaa :: proc(w: io.Writer, tu: ir.TranslationUnit) {

}

compile :: proc(dst: ^[dynamic]x86.Instruction, tu: ir.TranslationUnit) {
}

FuncCompilerState :: struct {
	func:          ir.FuncDef,
	global_labels: map[ir.Global]x86.Label_Definition,
	g:             passes.BlockGraph,
	instr:         [dynamic]x86.Instruction,
	labels:        [dynamic]x86.Label_Definition,
	regs:          map[ir.Local]Slot,
}

compile_func :: proc(s: ^FuncCompilerState) -> u32 {
	func_label := isa.label(&s.labels, &s.instr)

	// stack layout:
	// ([] = 64 bit word)
	//
	// <high addresses>
	// [caller provided return pointer] <- RSP points here
	// [arg1]
	// [arg2]
	// ...
	// [argN]
	// [non arg local1]
	// [non arg local2]
	// <low addresses>

	// load arg offsets
	// 	for arg, idx in f.args {
	// 		emit_mov_stack(s, regs[arg], -(idx + 1))
	// 	}
	//
	// 	// load local offset
	//
	// 	free_stack_offset := 1 + len(arg)
	// 	for local in f.locals {
	// 		if local.id <= 0 { continue }
	// 		emit_mov_stack(s, regs[local.id], -free_stack_offset)
	// 		free_stack_offset += local.size
	// 	}
	//
	// 	q: queue.Queue(ir.Label)
	// 	defer queue.destroy(&q)
	//
	// 	visited: map[ir.Label]struct{}
	// 	defer delete(visited)
	//
	// 	queue.push(&q, f.blocks[0].label)
	// 	visited[queue.front(&q)] = {}
	//
	// 	for queue.len(q) > 0 {
	//
	// 	}
	//
	// 	return func_label
	// }
	//
	// BlockCompilerState :: struct {
	// 	using func_state: ^FuncCompilerState,
	// 	visited:          map[ir.Label]struct{},
	// }
	//
	// compile_block :: proc(s: ^BlockCompilerState, label: ir.Label) {
	// 	block := s.g.blocks[label]
	// 	s.visited[label] = {}
	//
	// 	// compile current block
	//
	// 	for instr in block.data {
	// 		compile_instr(s, instr)
	// 	}
	//
	// 	// compile action
	// 	switch a in block.action {
	// 	case ir.ActionJump: if ir.Label(a) in s.visited {
	// 				// emit jump instruction
	// 			} else {
	// 				compile_block(s, ir.Label(a))
	// 			}
	// 	case ir.ActionReturn:
	// 	// compile return (leaft)
	// 	case ir.ActionCond:
	// 	// jump nz block2
	// 	// [block1]
	// 	// jump end
	// 	// [block2]
	// 	// end
	// 	case: panic("invalid block action")
	// 	}
	//
	// }
	//
	// OperandKind :: enum {
	// 	IMM,
	// 	LOCAL,
	// 	GLOBAL,
	// }
	//
	// compile_instr :: proc(s: ^BlockCompilerState, instr: ir.Instr) {
	// 	switch instr in instr {
	// 	case ir.Instr2: switch lhs in instr.lhs {
	// 			case ir.Word:
	// 			case ir.Local:
	// 			case ir.Global:
	// 			}
	//
	// 	case ir.Instr1:
	// 	case ir.Load:
	// 	case ir.Store:
	// 	case ir.Call:
	// 	case ir.Phi:
	// 	}
	// }
	//
	// OperandType :: enum u8 {
	// 	GPR,
	// 	STACK,
	// 	GLOBAL,
	// 	IMMEDIATE,
	// }
	//
	// DestinationType :: enum u8 {
	// 	GPR,
	// 	STACK,
	// }
	//
	// BinOpSpec :: bit_field u8 {
	// 	dst: DestinationType | 1,
	// 	rhs: OperandType     | 2,
	// 	lhs: OperandType     | 2,
	// }
	//
	// BIN_OP_VARIANTS :: 0b11111 + 1
	//
	// EmitBinOp :: proc(s: ^BlockCompilerState, dst: Slot, lhs, rhs: ir.Operand)
	//
	// compile_add :: proc(s: ^BlockCompilerState, dst: Slot, lhs, rhs: ir.Operand) {
	//
	// 	@(static)
	// 	@(rodata)
	// 	CASES := [Spec]int {
	// 		// {.GPR, .GPR, .GPR} = 123,
	// 	}
	//
	// 	// FIXME:
	// 	// assuming both are local
	// 	lhs := lhs.(ir.Local)
	// 	rhs := rhs.(ir.Local)
	//
	// 	lslot := s.regs[lhs]
	// 	rslot := s.regs[rhs]

	unimplemented()
}

emit_mov_stack :: proc(s: ^FuncCompilerState, dst: Slot, offset: int) {
	switch dst in dst {
	case x86.GPR64: x86.emit_mov(&s.instr, dst, x86.mem64(x86.mem_base_disp(x86.RSP, i32(offset) * 8)))
	case StackSlot:
	// x86.emit_mov(
	// 		&s.instr,
	// 		x86.mem64(x86.mem_base_disp(x86.RSP, i32(dst) * 8)),
	// 		x86.mem64(x86.mem_base_disp(x86.RSP, i32(offset) * 8)),
	// 	)
	}

	unimplemented()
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
