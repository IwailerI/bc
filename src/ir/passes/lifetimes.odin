package passes

import "core:container/queue"
import "core:slice"

import "src:ir"

NEED_LIFETIMES: bit_set[Pass] : {.LIFETIMES} | NEED_COMPONENTS | NEED_PRED

LifetimeEnd :: struct {
	instr_idx: int,
	local:     ir.Local,
}

INSTR_INDEX_BLOCK_ACTION: int : 1 << (size_of(int) * 8 - 1) - 1

Lifetimes :: map[ir.Label][]LifetimeEnd

compute_lifetimes :: proc(g: BlockGraph) -> Lifetimes {
	DEPS :: NEED_LIFETIMES &~ {.LIFETIMES}
	ensure(g.set & DEPS == DEPS)

	local_required :: proc(live_locals: ^map[ir.Local]struct{}, op: ir.Operand) {
		if local, ok := op.(ir.Local); ok {
			live_locals[local] = {}
		}
	}

	comp_live_locals: [dynamic]map[ir.Local]struct{}
	defer {
		for v in comp_live_locals {
			delete(v)
		}
		delete(comp_live_locals)
	}

	for comp in g.components {
		live: map[ir.Local]struct{}
		defer append(&comp_live_locals, live)

		for block in comp {
			for instr in block.data {
				switch instr in instr {
				case ir.Instr2:
					local_required(&live, instr.lhs)
					local_required(&live, instr.rhs)
				case ir.Instr1: local_required(&live, instr.val)
				case ir.Load: local_required(&live, instr.addr)
				case ir.Store:
					local_required(&live, instr.addr)
					local_required(&live, instr.val)
				case ir.Call:
					local_required(&live, instr.f)
					for arg in instr.args {
						local_required(&live, arg)
					}
				case ir.Phi:
					local_required(&live, instr.label_val)
					local_required(&live, instr.other_val)
				}
			}

			switch action in block.action {
			case ir.ActionJump:
			case ir.ActionReturn: local_required(&live, ir.Operand(action))
			case ir.ActionCond: local_required(&live, action.cond)
			}
		}
	}

	ProcesedState :: enum {
		UNSEEN,
		QUEUED,
		PROCESSED,
	}

	has_unprocessed_dependencies :: proc(g: BlockGraph, component: []^ir.Block, visited: []Visited) -> bool {
		for block in component {
			deps: []ir.Label
			switch action in block.action {
			case ir.ActionJump: deps = {ir.Label(action)}
			case ir.ActionReturn: deps = {}
			case ir.ActionCond: deps = {action.non_zero_block, action.zero_block}
			}

			for dep in deps {
				idx := g.component_of[dep]
				if visited[idx] != .PROCESSED {
					return true
				}
			}
		}

		return false
	}

	Visited :: enum u8 {
		UNSEEN,
		SEEN,
		PROCESSED,
	}
	visited: []Visited = make([dynamic]Visited, len(g.components))[:]
	defer delete(visited)

	q: queue.Queue(int)
	defer queue.destroy(&q)

	queue.reserve(&q, len(g.components))

	for comp, idx in g.components {
		if has_unprocessed_dependencies(g, comp, visited) {
			continue
		}

		queue.push(&q, idx)
		visited[idx] = .SEEN
	}

	comp_dep_locals: []map[ir.Local]struct{} = make([dynamic]map[ir.Local]struct{}, len(g.components))[:]
	defer {
		for v in comp_dep_locals {
			delete(v)
		}

		delete(comp_dep_locals)
	}

	for queue.len(q) > 0 {
		idx := queue.pop_back(&q)
		comp := g.components[idx]

		visited[idx] = .PROCESSED

		for pred_idx in g.component_pred[idx] {
			assert(pred_idx != idx)

			dst := &comp_dep_locals[pred_idx]
			for t in comp_live_locals[idx] {
				dst[t] = {}
			}
			for t in comp_dep_locals[idx] {
				dst[t] = {}
			}

			if visited[pred_idx] == .UNSEEN && !has_unprocessed_dependencies(g, g.components[pred_idx], visited) {
				visited[pred_idx] = .SEEN
				queue.push(&q, pred_idx)
			}
		}

	}

	// state as of now:
	// comp_dep_locals: per component, which locals are required in dependencies
	// comp_live_locals: per component, which locals are required in this component
	// thus:
	// live - dep = locals that are last used in this block

	// given fork:
	//
	// @A:
	//   jump to @B or @C
	// @B:
	//   use %x
	//   ; x dies
	//   jump somewhere
	// @C:
	//   ; x dies
	//   jump somewhere
	//
	// B uses %x, A and C do not.
	// we must insert '%x is freed' at the start of C to avoid leaking
	// thus %x is 'live' in C even though it is not used there
	//
	// basically all that is live or dep in us should be live or dep in both children
	for _, block in g.blocks {
		a := block.action.(ir.ActionCond) or_continue

		for tmp in comp_dep_locals[g.component_of[block.label]] {
			if zcomp := g.component_of[a.zero_block];
			   tmp not_in comp_dep_locals[zcomp] && tmp not_in comp_live_locals[zcomp] {
				comp_live_locals[zcomp][tmp] = {}
			}
			if nzcomp := g.component_of[a.non_zero_block];
			   tmp not_in comp_dep_locals[nzcomp] && tmp not_in comp_live_locals[nzcomp] {
				comp_live_locals[nzcomp][tmp] = {}
			}
		}
	}

	locals_to_clean: [dynamic]ir.Local
	defer delete(locals_to_clean)

	res: Lifetimes

	solve_linear_lifetimes :: proc(instrs: []ir.Instr, action: ir.BlockAction, locals: []ir.Local) -> []LifetimeEnd {
		last_use: map[ir.Local]int
		defer delete(last_use)

		for instr, idx in instrs {
			idx := idx + 1
			switch instr in instr {
			case ir.Instr2:
				last_use[instr.lhs.(ir.Local) or_else -1] = idx
				last_use[instr.rhs.(ir.Local) or_else -1] = idx
			case ir.Instr1: last_use[instr.val.(ir.Local) or_else -1] = idx
			case ir.Load: last_use[instr.addr.(ir.Local) or_else -1] = idx
			case ir.Store:
				last_use[instr.addr.(ir.Local) or_else -1] = idx
				last_use[instr.val.(ir.Local) or_else -1] = idx
			case ir.Call:
				last_use[instr.f.(ir.Local) or_else -1] = idx
				for arg in instr.args {
					last_use[arg.(ir.Local) or_else -1] = idx
				}
			case ir.Phi:
				last_use[instr.label_val.(ir.Local) or_else -1] = idx
				last_use[instr.other_val.(ir.Local) or_else -1] = idx
			}
		}

		switch action in action {
		case ir.ActionJump:
		case ir.ActionReturn: last_use[action.(ir.Local) or_else -1] = INSTR_INDEX_BLOCK_ACTION
		case ir.ActionCond: last_use[action.cond.(ir.Local) or_else -1] = INSTR_INDEX_BLOCK_ACTION
		}

		res: [dynamic]LifetimeEnd = make([dynamic]LifetimeEnd, 0, len(locals))
		for local in locals {
			append(&res, LifetimeEnd{instr_idx = last_use[local], local = local})
		}

		less :: proc(lhs, rhs: LifetimeEnd) -> bool {
			if lhs.instr_idx != rhs.instr_idx {
				return lhs.instr_idx < rhs.instr_idx
			}
			return lhs.local < rhs.local
		}
		slice.sort_by(res[:], less)

		return res[:]
	}

	for _, block in g.blocks {
		clear(&locals_to_clean)

		comp := g.component_of[block.label]

		clear(&locals_to_clean)
		for local in comp_live_locals[comp] {
			if local in comp_dep_locals[comp] {
				continue
			}

			append(&locals_to_clean, local)
		}

		v := solve_linear_lifetimes(block.data, block.action, locals_to_clean[:])
		res[block.label] = v
	}

	return res
}

destroy_lifetimes :: proc(l: Lifetimes) {
	for _, val in l {
		delete(val)
	}
	delete(l)
}
