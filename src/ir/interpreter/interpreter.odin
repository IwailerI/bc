package interpreter

import "core:mem"
import "src:ir"

exec :: proc(s: ir.TranslationUnit, id: ir.Global, args: []i64) -> i64 {
	assert(len(s.external) == 0)
	assert(len(s.data) == 0)

	funcs: map[ir.Global]int
	defer delete(funcs)

	for func, idx in s.funcs {
		funcs[func.id] = idx
	}

	StackFrame :: struct {
		func:  ir.Global,
		instr: int,
	}
	stack: [dynamic]StackFrame
	defer delete(stack)

}

@(private)
State :: struct {
	tu:    ir.TranslationUnit,
	funcs: map[ir.Global]int,
}

exec_func :: proc(s: ^State, id: ir.Global, args: []i64) -> i64 {
	func_idx, ok := s.funcs[id]
	assert(ok)

	func := s.tu.funcs[func_idx]

	assert(len(func.args) == len(args))

	locals: map[ir.Local]i64
	defer delete(locals)

	for arg, idx in args {
		locals[func.args[idx]] = arg
	}

	{
		total_alloc_size: uint = 0
		for alloc in func.locals {
			total_alloc_size += alloc.size
		}

		locals_buf := make([]i64, total_alloc_size)
		defer delete(locals_buf)

		offset: uint = 0
		for alloc in func.locals {
			ptr := i64(uintptr(raw_data(locals_buf)) + uintptr(offset))
			offset += alloc.size
			locals[alloc.id] = ptr
		}
	}

	blocks: map[ir.Label]int
	defer delete(blocks)

	for block, idx in func.blocks {
		blocks[block.label] = idx
	}

	cur_block := func.blocks[0]

	for {
		for instr in cur_block.data {
			switch instr in instr {
			case ir.Instr2: switch instr.op {
					case .ADD:
					case .SUB:
					case .MUL:
					case .DIV:
					case .MOD:
					case .SHIFT_L:
					case .SHIFT_R:
					case .LT:
					case .LE:
					case .GT:
					case .GE:
					case .EQ:
					case .NEQ:
					case .AND:
					case .OR:

					}
			case ir.Instr1:
			case ir.Load:
			case ir.Store:
			case ir.Call:
			case ir.Phi:
			}
		}
	}
}
