package passes

import "core:slice"
import "src:ir"

NEED_PRED: bit_set[Pass] : {.PRED}
Pred :: map[ir.Label][]ir.Label

compute_pred :: proc(g: BlockGraph) -> Pred {
	m: map[[2]ir.Label]struct{}

	for _, block in g.blocks {
		switch action in block.action {
		case ir.ActionJump: m[{ir.Label(action), block.label}] = {}
		case ir.ActionCond:
			m[{action.non_zero_block, block.label}] = {}
			m[{action.zero_block, block.label}] = {}
		case ir.ActionReturn:
		}
	}

	res1: map[ir.Label][dynamic]ir.Label
	defer delete(res1)

	for key in m {
		d := res1[key[0]]
		append(&d, key[1])
		res1[key[0]] = d
	}

	delete(m)

	res: Pred

	for key, val in res1 {
		slice.sort(val[:])
		res[key] = val[:]
	}

	return res
}

destroy_pred :: proc(p: Pred) {
	for _, val in p {
		delete(val)
	}
	delete(p)
}
