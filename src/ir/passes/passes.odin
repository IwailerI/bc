package passes

import "src:ir"

Pass :: enum {
	COMPONENTS,
	PRED,
	INTERFERENCE,
	LOCALS,
	PHI_ASSIGNMNETS,
}

@(rodata)
REQUIREMENTS := [Pass]bit_set[Pass] {
	.COMPONENTS      = NEED_COMPONENTS,
	.PRED            = NEED_PRED,
	.INTERFERENCE    = NEED_INTERFERENCE,
	.LOCALS          = NEED_LOCALS,
	.PHI_ASSIGNMNETS = NEED_PHI_ASSIGNMENTS,
}

BlockGraph :: struct {
	set:             bit_set[Pass],
	blocks:          map[ir.Label]^ir.Block,
	func:            ir.FuncDef,

	// NEED_COMPONENTS
	components:      Components,
	component_of:    ComponentOf,
	component_cons:  ComponentCons,
	component_pred:  ComponentPred,

	// NEED_PRED
	pred:            Pred,

	// NEED_INTERFERENCE
	interference:    Interference,

	// NEED_LOCALS
	locals:          []ir.Local,

	// NEED_PHI_ASSIGNMENTS
	phi_assignments: PhiAssignments,
}

compute :: proc(func: ir.FuncDef, req: bit_set[Pass]) -> BlockGraph {
	req := req

	for dep, pass in REQUIREMENTS {
		if pass in req {
			req |= dep
		}
	}

	g := BlockGraph {
		func = func,
	}

	for &block in func.blocks {
		g.blocks[block.label] = &block
	}

	if .LOCALS in req {
		g.locals = compute_locals(g)
		g.set |= NEED_LOCALS
	}

	if .PRED in req {
		g.pred = compute_pred(g)
		g.set |= NEED_PRED
	}

	if .PHI_ASSIGNMNETS in req {
		g.phi_assignments = compute_phi_assignments(g)
		g.set |= NEED_PHI_ASSIGNMENTS
	}

	if .COMPONENTS in req {
		g.components, g.component_of, g.component_cons, g.component_pred = compute_components(g)
		g.set |= NEED_COMPONENTS
	}

	if .INTERFERENCE in req {
		g.interference = compute_interference(g)
		g.set |= NEED_INTERFERENCE
	}

	return g
}

destroy_block_graph_val :: proc(g: BlockGraph) {
	destroy_pred(g.pred)
	destroy_component_of(g.component_of)
	destroy_component_cons(g.component_cons)
	destroy_component_cons(g.component_pred)
	destroy_components(g.components)
	destroy_interference(g.interference)
	destroy_phi_assignments(g.phi_assignments)
	delete(g.locals)
	delete(g.blocks)
}

destroy_block_graph_ref :: proc(g: ^BlockGraph) {
	if g == nil {
		return
	}

	destroy_block_graph_val(g^)
	g^ = {}
}

destroy_block_graph :: proc {
	destroy_block_graph_ref,
	destroy_block_graph_val,
}
