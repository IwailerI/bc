package passes

import "core:container/queue"
import "src:ir"

NEED_INTERFERENCE: bit_set[Pass] : {.INTERFERENCE} | NEED_LIFETIMES
Interference :: map[[2]ir.Local]struct{}

compute_interference :: proc(g: BlockGraph) -> Interference {
	DEP := NEED_INTERFERENCE &~ {.INTERFERENCE}
	ensure(g.set & DEP == DEP)

	fwd_children :: proc(b: ir.Block) -> [dynamic; 2]ir.Label {
		switch action in b.action {
		case ir.ActionJump: return {ir.Label(action)}
		case ir.ActionCond: return {action.non_zero_block, action.zero_block}
		case ir.ActionReturn: return {}
		case: return {}
		}
	}

	pair :: proc(lhs, rhs: ir.Local) -> [2]ir.Local {
		return {min(lhs, rhs), max(lhs, rhs)}
	}

	interferes :: proc(dst: ^map[[2]ir.Local]struct{}, lhs, rhs: ir.Local) {
		if lhs == rhs || lhs <= 0 || rhs <= 0 {
			return
		}

		dst[pair(lhs, rhs)] = {}
	}

	do_interference_for :: proc(
		g: BlockGraph,
		interference: ^map[[2]ir.Local]struct{},
		block: ^ir.Block,
		instr_idx: int,
	) {
		add_interference :: proc(
			interference: ^map[[2]ir.Local]struct{},
			local: ir.Local,
			instr: ir.Instr,
			dst := true,
		) {
			switch instr in instr {
			case ir.Instr2:
				if dst { interferes(interference, local, instr.dst) }
				interferes(interference, local, instr.lhs.(ir.Local) or_else -1)
				interferes(interference, local, instr.rhs.(ir.Local) or_else -1)
			case ir.Instr1:
				if dst { interferes(interference, local, instr.dst) }
				interferes(interference, local, instr.val.(ir.Local) or_else -1)
			case ir.Load:
				if dst { interferes(interference, local, instr.dst) }
				interferes(interference, local, instr.addr.(ir.Local) or_else -1)
			case ir.Store:
				interferes(interference, local, instr.val.(ir.Local) or_else -1)
				interferes(interference, local, instr.addr.(ir.Local) or_else -1)
			case ir.Call:
				if dst { interferes(interference, local, instr.dst) }
				interferes(interference, local, instr.f.(ir.Local) or_else -1)
				for arg in instr.args {
					interferes(interference, local, arg.(ir.Local) or_else -1)
				}
			case ir.Phi:
				if dst { interferes(interference, local, instr.dst) }
				interferes(interference, local, instr.label_val.(ir.Local) or_else -1)
				interferes(interference, local, instr.other_val.(ir.Local) or_else -1)
			}
		}

		i := block.data[instr_idx]
		local: ir.Local

		switch i in i {
		case ir.Instr2: local = i.dst
		case ir.Instr1: local = i.dst
		case ir.Load: local = i.dst
		case ir.Call: local = i.dst
		case ir.Phi: local = i.dst
		case ir.Store: return // no work to do
		case: panic("invalid instruction")
		}

		if local <= 0 {
			return
		}

		{
			lifetimes := g.lifetimes[block.label]
			lidx := 0

			for idx in instr_idx + 1 ..< len(block.data) {
				for ; lidx < len(lifetimes) && lifetimes[lidx].instr_idx <= idx; lidx += 1 {  }
				for ; lidx < len(lifetimes) && lifetimes[lidx].instr_idx == idx + 1; lidx += 1 {
					if lifetimes[lidx].local == local {
						add_interference(interference, local, block.data[idx], dst = false)
						return
					}
				}

				add_interference(interference, local, block.data[idx])
			}

			for ; lidx < len(lifetimes); lidx += 1 {
				if lifetimes[lidx].local == local {
					return
				}
			}

			switch action in block.action {
			case ir.ActionJump:
			case ir.ActionReturn: interferes(interference, local, action.(ir.Local) or_else -1)
			case ir.ActionCond: interferes(interference, local, action.cond.(ir.Local) or_else -1)
			}
		}

		// Note that initial block is not marked as visited.
		// This allows automatic handling of loops.

		q: queue.Queue(^ir.Block)
		defer queue.destroy(&q)
		visited: map[ir.Label]struct{}
		defer delete(visited)

		for child in fwd_children(block^) {
			queue.push(&q, g.blocks[child])
			visited[child] = {}
		}

		loop: for queue.len(q) > 0 {
			block := queue.pop_front(&q)

			lifetimes := g.lifetimes[block.label]
			lidx := 0

			for ; lidx < len(lifetimes) && lifetimes[lidx].instr_idx == 0; lidx += 1 {
				if lifetimes[lidx].local == local {
					continue loop
				}
			}

			for idx in 0 ..< len(block.data) {
				for ; lidx < len(lifetimes) && lifetimes[lidx].instr_idx <= idx; lidx += 1 {  }
				for ; lidx < len(lifetimes) && lifetimes[lidx].instr_idx == idx + 1; lidx += 1 {
					if lifetimes[lidx].local == local {
						add_interference(interference, local, block.data[idx], dst = false)
						continue loop
					}
				}

				add_interference(interference, local, block.data[idx])
			}

			for ; lidx < len(lifetimes); lidx += 1 {
				if lifetimes[lidx].local == local {
					continue loop
				}
			}

			switch action in block.action {
			case ir.ActionJump:
			case ir.ActionReturn: interferes(interference, local, action.(ir.Local) or_else -1)
			case ir.ActionCond: interferes(interference, local, action.cond.(ir.Local) or_else -1)
			}

			for child in fwd_children(block^) {
				if child not_in visited {
					visited[child] = {}
					queue.push(&q, g.blocks[child])
				}
			}
		}
	}

	q: queue.Queue(^ir.Block)
	defer queue.destroy(&q)

	arg_block_data: [dynamic]ir.Instr = make([dynamic]ir.Instr, 0, len(g.func.args))
	defer delete(arg_block_data)

	for local in g.func.locals {
		append(&arg_block_data, ir.Instr1{dst = local.id, op = .COPY, val = ir.Word(0xfefefefe_fefefefe)})
	}
	// for arg in g.func.args {
	// 	append(&arg_block_data, ir.Instr1{dst = arg, op = .COPY, val = ir.Word(0xcdcdcdcd_cdcdcdcd)})
	// }

	locals_block := ir.Block {
		data   = arg_block_data[:],
		action = ir.ActionJump(g.func.blocks[0].label),
	}

	queue.push(&q, &locals_block)

	visited: map[ir.Label]struct{}
	defer delete(visited)

	visited[queue.front(&q).label] = {}

	res: map[[2]ir.Local]struct{}

	for queue.len(q) > 0 {
		block := queue.pop_front(&q)

		for _, instr_idx in block.data {
			do_interference_for(g, &res, block, instr_idx)
		}

		for child in fwd_children(block^) {
			if child in visited {
				continue
			}

			queue.push(&q, g.blocks[child])
		}
	}

	return res
}

destroy_interference :: proc(i: Interference) {
	delete(i)
}
