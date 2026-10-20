package passes

import "src:ir"

NEED_PHI_ASSIGNMENTS: bit_set[Pass] : {.PHI_ASSIGNMNETS} | NEED_PRED

PhiAssignments :: map[ir.Label][]PhiAssignment

PhiAssignment :: struct {
	dst: ir.Local,
	val: ir.Operand,
}

compute_phi_assignments :: proc(g: BlockGraph) -> PhiAssignments {
	DEP := NEED_PHI_ASSIGNMENTS &~ {.PHI_ASSIGNMNETS}
	ensure(g.set & DEP == DEP)

	res: map[ir.Label][dynamic]PhiAssignment
	defer {
		for _, v in res {
			delete(v)
		}
		delete(res)
	}

	for _, block in g.blocks {
		for instr in block.data {
			phi := instr.(ir.Phi) or_continue

			{
				dst := res[phi.label]
				append(&dst, {dst = phi.dst, val = phi.label_val})
				res[phi.label] = dst
			}

			for label in g.pred[block.label] {
				if label == phi.label {
					continue
				}

				dst := res[label]
				append(&dst, {dst = phi.dst, val = phi.other_val})
				res[label] = dst
			}
		}

	}

	assignments: PhiAssignments
	for l, a in res {
		assignments[l] = a[:]
	}
	return assignments
}

destroy_phi_assignments :: proc(p: PhiAssignments) {
	for _, v in p {
		delete(v)
	}
	delete(p)
}
