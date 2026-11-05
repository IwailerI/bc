package passes

import "src:ir"

NEED_COMPONENTS: bit_set[Pass] : {.COMPONENTS} | NEED_PRED
Components :: [][]^ir.Block
ComponentOf :: map[ir.Label]int
ComponentCons :: [][]int
ComponentPred :: ComponentCons

compute_components :: proc(g: BlockGraph) -> (Components, ComponentOf, ComponentCons, ComponentPred) {
	DEPS := NEED_COMPONENTS &~ {.COMPONENTS}
	ensure(g.set & DEPS == DEPS)

	fwd_children :: proc(g: BlockGraph, b: ir.Block, dst: ^[dynamic]ir.Label) {
		assert(b.action != nil)
		switch action in b.action {
		case ir.ActionJump: append(dst, ir.Label(action))
		case ir.ActionCond: append(dst, action.non_zero_block, action.zero_block)
		case ir.ActionReturn:
		}
	}

	bwd_children :: proc(g: BlockGraph, b: ir.Block, dst: ^[dynamic]ir.Label) {
		reserve(dst, len(g.pred[b.label]))
		for pred in g.pred[b.label] {
			append(dst, pred)
		}
	}

	DFSState :: struct {
		dst:      ^[dynamic]^ir.Block,
		graph:    BlockGraph,
		visited:  ^map[ir.Label]struct{},
		children: proc(g: BlockGraph, block: ir.Block, dst: ^[dynamic]ir.Label),
	}

	dfs :: proc(s: DFSState, block: ^ir.Block) {
		s.visited[block.label] = {}

		children: [dynamic]ir.Label
		defer delete(children)

		s.children(s.graph, block^, &children)

		for child in children {
			assert(child > 0)

			if child in s.visited {
				continue
			}

			dfs(s, s.graph.blocks[child])
		}

		append(s.dst, block)
	}

	order: [dynamic]^ir.Block
	defer delete(order)

	visited: map[ir.Label]struct{}
	defer delete(visited)

	s := DFSState {
		dst      = &order,
		graph    = g,
		visited  = &visited,
		children = fwd_children,
	}

	for _, block in g.blocks {
		if block.label in visited {
			continue
		}

		dfs(s, block)
	}

	clear(&visited)
	res: [dynamic][]^ir.Block
	idx: map[ir.Label]int

	#reverse for block in order {
		if block.label in visited {
			continue
		}

		comp: [dynamic]^ir.Block

		s := DFSState {
			dst      = &comp,
			graph    = g,
			visited  = &visited,
			children = bwd_children,
		}

		dfs(s, block)

		append(&res, comp[:])

		for n in comp {
			idx[n.label] = len(res) - 1
		}
	}

	cons: ComponentCons
	{
		cons_m: map[[2]int]struct{}
		defer delete(cons_m)

		cons_tmp: [][dynamic]int = make([dynamic][dynamic]int, len(res))[:]
		defer {
			delete(cons_tmp)
		}

		component_of := idx

		for comp, idx in res {
			for block in comp {
				block_cons: [dynamic; 3]ir.Label

				assert(block.action != nil)
				switch action in block.action {
				case ir.ActionJump: append(&block_cons, ir.Label(action))
				case ir.ActionCond: append(&block_cons, action.zero_block, action.non_zero_block)
				case ir.ActionReturn:
				}

				for con in block_cons {
					c := component_of[con]
					if c == idx || ({idx, c}) in cons_m {
						continue
					}

					append(&cons_tmp[idx], c)
					cons_m[{idx, c}] = {}
				}
			}
		}

		cons = make([dynamic][]int, len(res))[:]
		for val, idx in cons_tmp {
			cons[idx] = val[:]
		}
	}

	pred: ComponentPred
	{
		pred_m: map[[2]int]struct{}
		defer delete(pred_m)

		pred_tmp: [][dynamic]int = make([dynamic][dynamic]int, len(res))[:]
		defer {
			delete(pred_tmp)
		}

		component_of := idx

		for comp, idx in res {
			for block in comp {
				for pred in g.pred[block.label] {
					c := component_of[pred]
					if c == idx || ({idx, c}) in pred_m {
						continue
					}

					append(&pred_tmp[idx], c)
					pred_m[{idx, c}] = {}
				}
			}
		}

		pred = make([dynamic][]int, len(res))[:]
		for val, idx in pred_tmp {
			pred[idx] = val[:]
		}
	}

	return res[:], idx, cons[:], pred[:]
}

destroy_components :: proc(c: Components) {
	for val in c {
		delete(val)
	}
	delete(c)
}

destroy_component_of :: proc(c: ComponentOf) {
	delete(c)
}

destroy_component_cons :: proc(c: ComponentCons) {
	for val in c {
		delete(val)
	}
	delete(c)
}
