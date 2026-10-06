package optimization

import "src:ir"
import "src:ir/passes"

import toposort "core:container/topological_sort"

mem_to_tmp :: proc(func: ^ir.FuncDef) -> bool {
	// find all locals that are only stored and loaded

	bad_locals: map[ir.Local]struct{}
	store_count: map[ir.Local]int
	defer delete(store_count)

	for block in func.blocks {
		for instr in block.data {
			switch instr in instr {
			case ir.Store:
				bad_locals[instr.val.(ir.Local) or_else 0] = {}

				dst := instr.addr.(ir.Local) or_continue
				store_count[dst] += 1
			case ir.Load:
			case ir.Instr2:
			case ir.Instr1:
			case ir.Call:
			case ir.Phi:
			}
		}
	}

	{
		n := 0
		for local, idx in func.locals {

		}
	}

}

// const_eval :: proc(func: ir.FuncDef) -> ir.FuncDef {
// 	s: toposort.Sorter(ir.Local)
// 	defer toposort.destroy(&s)
//
// 	add_dep :: proc(s: ^toposort.Sorter(ir.Local), val, dep: ir.Operand) {
// 		val, valok := val.(ir.Local)
// 		if !valok { return }
//
// 		dep, depok := dep.(ir.Local)
// 		if !depok { return }
//
// 		toposort.add_dependency(s, val, dep)
// 	}
//
// 	for block in func.blocks {
// 		for instr in block.data {
// 			switch instr in instr {
// 			case ir.Instr2:
// 				add_dep(&s, instr.dst, instr.lhs)
// 				add_dep(&s, instr.dst, instr.rhs)
// 			case ir.Instr1:
// 				add_dep(&s, instr.dst, instr.val)
// 			case ir.Load:
// 				add_dep(&s, instr.dst, instr.val)
// 			case ir.Store:
// 			case ir.Call:
// 			case ir.Phi:
// 			}
// 		}
// 	}
//
// }
