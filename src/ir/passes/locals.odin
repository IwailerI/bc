package passes

import "core:slice"
import "src:ir"

NEED_LOCALS: bit_set[Pass] : {.LOCALS}

compute_locals :: proc(g: BlockGraph) -> []ir.Local {
	DEP := NEED_LOCALS &~ {.LOCALS}
	ensure(g.set & DEP == DEP)

	locals: map[ir.Local]struct{}
	defer delete(locals)

	for _, block in g.blocks {
		for instr in block.data {
			switch instr in instr {
			case ir.Instr2:
				locals[instr.dst] = {}
				locals[instr.lhs.(ir.Local) or_else 0] = {}
				locals[instr.rhs.(ir.Local) or_else 0] = {}
			case ir.Instr1:
				locals[instr.dst] = {}
				locals[instr.val.(ir.Local) or_else 0] = {}
			case ir.Load:
				locals[instr.dst] = {}
				locals[instr.addr.(ir.Local) or_else 0] = {}
			case ir.Store:
				locals[instr.addr.(ir.Local) or_else 0] = {}
				locals[instr.val.(ir.Local) or_else 0] = {}
			case ir.Call:
				locals[instr.dst] = {}
				locals[instr.f.(ir.Local) or_else 0] = {}
				for arg in instr.args {
					locals[arg.(ir.Local) or_continue] = {}
				}
			case ir.Phi:
				locals[instr.dst] = {}
				locals[instr.label_val.(ir.Local) or_else 0] = {}
				locals[instr.other_val.(ir.Local) or_else 0] = {}
			}
		}
	}

	for arg in g.func.args {
		locals[arg] = {}
	}

	delete_key(&locals, 0)

	res: [dynamic]ir.Local = make([dynamic]ir.Local, 0, len(locals))
	for key in locals {
		append(&res, key)
	}

	slice.sort(res[:])

	return res[:]
}
