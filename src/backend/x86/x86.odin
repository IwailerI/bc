#+private
package x86

import "core:container/queue"
import "core:io"
import "core:log"
import "core:slice"
import "dep:rexcode/isa/x86"

import "src:ir"

aaaa :: proc(w: io.Writer, tu: ir.TranslationUnit) {

}

compile :: proc(dst: ^[dynamic]x86.Instruction, tu: ir.TranslationUnit) {
}

compile_func :: proc(dst: ^[dynamic]x86.Instruction, f: ir.FuncDef) {
	for block in f.blocks {
		for instr in block.data {
			switch instr in instr {
			case ir.Instr2:
			case ir.Instr1:
			case ir.Load:
			case ir.Store:
			case ir.Call:
			case ir.Phi:
			}
		}
	}

}

LocalData :: struct {
	slot: Slot,
}

BlockData :: struct {
	using block: ir.Block,
	pred:        map[ir.Label]struct{},
}

BlockGraph :: map[ir.Label]^BlockData

condense_block_graph :: proc(blocks: BlockGraph) -> ([][]^BlockData, map[ir.Label]int) {
	fwd_children :: proc(b: BlockData, dst: ^[dynamic]ir.Label) {
		switch action in b.action {
		case ir.ActionJump: append(dst, ir.Label(action))
		case ir.ActionCond: append(dst, action.non_zero_block, action.zero_block)
		case ir.ActionReturn:
		}
	}

	bwd_children :: proc(b: BlockData, dst: ^[dynamic]ir.Label) {
		reserve(dst, len(b.pred))
		for pred in b.pred {
			append(dst, pred)
		}
	}

	DFSState :: struct {
		dst:      ^[dynamic]^BlockData,
		blocks:   BlockGraph,
		visited:  ^map[ir.Label]struct{},
		children: proc(block: BlockData, dst: ^[dynamic]ir.Label),
	}

	dfs :: proc(s: DFSState, block: ^BlockData) {
		s.visited[block.label] = {}

		children: [dynamic]ir.Label
		defer delete(children)

		s.children(block^, &children)

		for child in children {
			if child in s.visited {
				continue
			}

			dfs(s, s.blocks[child])
		}

		append(s.dst, block)
	}

	order: [dynamic]^BlockData
	defer delete(order)

	visited: map[ir.Label]struct{}
	defer delete(visited)

	s := DFSState {
		dst      = &order,
		blocks   = blocks,
		visited  = &visited,
		children = fwd_children,
	}

	for _, block in blocks {
		if block.label in visited {
			continue
		}

		dfs(s, block)
	}

	clear(&visited)
	res: [dynamic][]^BlockData
	idx: map[ir.Label]int

	#reverse for block in order {
		if block.label in visited {
			continue
		}

		comp: [dynamic]^BlockData

		s := DFSState {
			dst      = &comp,
			blocks   = blocks,
			visited  = &visited,
			children = bwd_children,
		}

		dfs(s, block)

		append(&res, comp[:])

		for n in comp {
			idx[n.label] = len(res) - 1
		}
	}

	return res[:], idx
}

compute_pred :: proc(blocks: map[ir.Label]^BlockData) {
	for _, block in blocks {
		switch action in block.action {
		case ir.ActionJump: blocks[ir.Label(action)].pred[block.label] = {}
		case ir.ActionReturn:
		case ir.ActionCond:
			blocks[action.non_zero_block].pred[block.label] = {}
			blocks[action.zero_block].pred[block.label] = {}
		}
	}
}

INSTR_INDEX_BLOCK_ACTION: int : 1 << (size_of(int) * 8 - 1) - 1

LifetimeEnd :: struct {
	instr_idx: int,
	local:     ir.Local,
}

Lifetimes :: map[ir.Label][]LifetimeEnd

// each block must have pred filled by now
compute_lifetimes :: proc(f: ir.FuncDef, blocks: BlockGraph) -> Lifetimes {
	condensed, component_of := condense_block_graph(blocks)
	defer {
		delete(component_of)

		for s in condensed {
			delete(s)
		}
		delete(condensed)
	}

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

	for comp in condensed {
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

	has_unprocessed_dependencies :: proc(
		blocks: []^BlockData,
		visited: []Visited,
		component_of: map[ir.Label]int,
	) -> bool {
		for block in blocks {
			deps: []ir.Label
			switch action in block.action {
			case ir.ActionJump: deps = {ir.Label(action)}
			case ir.ActionReturn: deps = {}
			case ir.ActionCond: deps = {action.non_zero_block, action.zero_block}
			}

			for dep in deps {
				idx := component_of[dep]
				if visited[idx] != .PROCESSED {
					return true
				}
			}
		}

		return false
	}

	condensed_pred: []map[int]struct{} = make([dynamic]map[int]struct{}, len(condensed))[:]
	defer {
		for v in condensed_pred {
			delete(v)
		}
		delete(condensed_pred)
	}

	for comp, idx in condensed {
		for block in comp {
			for pred in block.pred {
				c := component_of[pred]
				if c == idx {
					continue
				}
				condensed_pred[idx][c] = {}
			}
		}
	}

	Visited :: enum u8 {
		UNSEEN,
		SEEN,
		PROCESSED,
	}
	visited: []Visited = make([dynamic]Visited, len(condensed))[:]
	defer delete(visited)

	q: queue.Queue(int)
	defer queue.destroy(&q)

	queue.reserve(&q, len(condensed))

	for comp, idx in condensed {
		if has_unprocessed_dependencies(comp, visited, component_of) {
			continue
		}

		queue.push(&q, idx)
		visited[idx] = .SEEN
	}

	comp_dep_locals: []map[ir.Local]struct{} = make([dynamic]map[ir.Local]struct{}, len(condensed))[:]
	defer {
		for v in comp_dep_locals {
			delete(v)
		}

		delete(comp_dep_locals)
	}

	for queue.len(q) > 0 {
		idx := queue.pop_back(&q)
		comp := condensed[idx]

		visited[idx] = .PROCESSED

		for pred_idx in condensed_pred[idx] {
			assert(pred_idx != idx)

			dst := &comp_dep_locals[pred_idx]
			for t in comp_live_locals[idx] {
				dst[t] = {}
			}
			for t in comp_dep_locals[idx] {
				dst[t] = {}
			}

			if visited[pred_idx] == .UNSEEN &&
			   !has_unprocessed_dependencies(condensed[pred_idx], visited, component_of) {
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
	for _, block in blocks {
		a := block.action.(ir.ActionCond) or_continue

		for tmp in comp_dep_locals[component_of[block.label]] {
			if zcomp := component_of[a.zero_block];
			   tmp not_in comp_dep_locals[zcomp] && tmp not_in comp_live_locals[zcomp] {
				comp_live_locals[zcomp][tmp] = {}
			}
			if nzcomp := component_of[a.non_zero_block];
			   tmp not_in comp_dep_locals[nzcomp] && tmp not_in comp_live_locals[nzcomp] {
				comp_live_locals[nzcomp][tmp] = {}
			}
		}
	}

	locals_to_clean: [dynamic]ir.Local
	defer delete(locals_to_clean)

	res: map[ir.Label][]LifetimeEnd

	for _, block in blocks {
		clear(&locals_to_clean)

		comp := component_of[block.label]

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

compute_interference :: proc(f: ir.FuncDef, blocks: BlockGraph, lifetimes: Lifetimes) -> map[[2]ir.Local]struct{} {
	fwd_children :: proc(b: BlockData) -> [dynamic; 2]ir.Label {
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
		blocks: BlockGraph,
		lifetimes: Lifetimes,
		interference: ^map[[2]ir.Local]struct{},
		block: ^BlockData,
		instr_idx: int,
	) {
		add_interference :: proc(
			interference: ^map[[2]ir.Local]struct{},
			local: ir.Local,
			instr: ir.Instr,
			dst := true,
		) {
			log.debugf("instr = %w", instr)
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

		log.debugf("doing interference for instruction %w", i)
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

		log.debugf("doing interference for %%%d (%d)", local, instr_idx)

		{
			lifetimes := lifetimes[block.label]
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

		q: queue.Queue(^BlockData)
		defer queue.destroy(&q)
		visited: map[ir.Label]struct{}
		defer delete(visited)

		for child in fwd_children(block^) {
			queue.push(&q, blocks[child])
			visited[child] = {}
		}

		loop: for queue.len(q) > 0 {
			block := queue.pop_front(&q)
			log.debugf("block @%d", block.label)

			lifetimes := lifetimes[block.label]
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
					queue.push(&q, blocks[child])
				}
			}
		}
	}

	q: queue.Queue(^BlockData)
	defer queue.destroy(&q)

	argBlockData: [dynamic]ir.Instr = make([dynamic]ir.Instr, 0, len(f.args))
	defer delete(argBlockData)

	for local in f.locals {
		append(&argBlockData, ir.Instr1{dst = local.id, op = .COPY, val = ir.Word(0xfefefefe_fefefefe)})
	}

	argBlock := BlockData {
		label  = ir.Label(-1),
		data   = argBlockData[:],
		action = ir.ActionJump(f.blocks[0].label),
	}

	log.debugf("%#w", argBlock)

	queue.push(&q, &argBlock)

	visited: map[ir.Label]struct{}
	defer delete(visited)

	visited[queue.front(&q).label] = {}

	res: map[[2]ir.Local]struct{}

	for queue.len(q) > 0 {
		block := queue.pop_front(&q)

		for _, instr_idx in block.data {
			do_interference_for(blocks, lifetimes, &res, block, instr_idx)
		}

		for child in fwd_children(block^) {
			if child in visited {
				continue
			}

			queue.push(&q, blocks[child])
		}
	}

	return res
}
