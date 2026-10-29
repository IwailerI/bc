package passes

import "base:intrinsics"
import "core:container/queue"
import "core:slice"
import "src:ir"

NEED_INTERFERENCE: bit_set[Pass] : {.INTERFERENCE} | NEED_COMPONENTS | NEED_PRED | NEED_LOCALS
Interference :: map[[2]ir.Local]struct{}

@(private = "file")
BlockLocal :: struct {
	block: ir.Label,
	local: ir.Local,
}

@(private = "file")
ComponentLocal :: struct {
	component: int,
	local:     ir.Local,
}

compute_interference :: proc(g: BlockGraph) -> Interference {
	DEP := NEED_INTERFERENCE &~ {.INTERFERENCE}
	ensure(g.set & DEP == DEP)

	BIT_FWD :: 1
	BIT_BWD :: 2

	compute_reachability :: proc(
		g: BlockGraph,
		roots: []int,
		cons: [][]int,
		local: ir.Local,
		dst: ^map[ComponentLocal]u8,
		$bit: u8,
	) {
		#assert(bit == BIT_BWD || bit == BIT_FWD)

		assert(len(roots) > 0)

		q: queue.Queue(int)
		defer queue.destroy(&q)

		for root in roots {
			if dst[{local = local, component = root}] & bit != 0 { continue }

			queue.push(&q, root)
			dst[{local = local, component = root}] |= bit
		}

		for queue.len(q) > 0 {
			cidx := queue.pop_front(&q)

			for next in cons[cidx] {
				if dst[{local = local, component = next}] & bit != 0 { continue }

				dst[{local = local, component = next}] |= bit
				queue.push(&q, next)
			}
		}
	}

	reachability: map[ComponentLocal]u8
	defer delete(reachability)

	{
		root_idx := g.component_of[g.func.blocks[0].label]
		for arg in g.func.args {
			compute_reachability(g, {root_idx}, g.component_cons, arg, &reachability, BIT_FWD)
		}
		for local in g.func.locals {
			compute_reachability(g, {root_idx}, g.component_cons, local.id, &reachability, BIT_FWD)
		}

		phi_init_components: map[ir.Local][dynamic]int
		defer {
			for _, v in phi_init_components {
				delete(v)
			}
			delete(phi_init_components)
		}

		for _, block in g.blocks {
			for instr in block.data {
				local: ir.Local

				switch instr in instr {
				case ir.Instr2: local = instr.dst
				case ir.Instr1: local = instr.dst
				case ir.Load: local = instr.dst
				case ir.Store:
				case ir.Call: local = instr.dst
				case ir.PhiWrite:
					arr := phi_init_components[instr.dst]
					append(&arr, g.component_of[block.label])
					phi_init_components[instr.dst] = arr

					continue
				}

				if local > 0 {
					compute_reachability(
						g,
						{g.component_of[block.label]},
						g.component_cons,
						local,
						&reachability,
						BIT_FWD,
					)
				}
			}
		}

		for local, comps in phi_init_components {
			comps := compact(comps[:])
			slice.sort(comps)

			compute_reachability(g, comps[:], g.component_cons, local, &reachability, BIT_FWD)
		}
	}

	block_locals: map[BlockLocal]struct{}
	defer delete(block_locals)

	for _, block in g.blocks {
		D :: struct {
			block_locals: ^map[BlockLocal]struct{},
			block:        ir.Label,
		}
		d := D{&block_locals, block.label}

		extract_block_locals(block^, &d, proc(d: ^D, local: ir.Local) {
			d.block_locals[{d.block, local}] = {}
		})
	}

	roots: [dynamic]int
	defer delete(roots)

	for local in g.locals {
		clear(&roots)

		outer: for component, cidx in g.components {
			for block in component {
				if (BlockLocal{block.label, local}) in block_locals {
					append(&roots, cidx)
					continue outer
				}
			}
		}

		compute_reachability(g, roots[:], g.component_pred, local, &reachability, BIT_BWD)
	}

	interfering_locals: map[int][dynamic]ir.Local
	defer {
		for _, v in interfering_locals {
			delete(v)
		}
		delete(interfering_locals)
	}

	for cl, v in reachability {
		if v != BIT_BWD | BIT_FWD {
			continue
		}
		arr := interfering_locals[cl.component]
		append(&arr, cl.local)
		interfering_locals[cl.component] = arr
	}

	res: Interference

	is_last_use := compute_is_last_use(g)
	defer delete(is_last_use)

	for component, locals in interfering_locals {
		// for deterministic order (should not affect things)
		slice.sort(locals[:])

		solve_linear_interference(g, is_last_use, component, locals[:], &res)
	}

	return res
}

@(private = "file")
compute_is_last_use :: proc(g: BlockGraph) -> map[ComponentLocal]struct{} {
	res: map[ComponentLocal]struct{}

	blacklisted_locals: []map[ir.Local]struct{} = make([dynamic]map[ir.Local]struct{}, len(g.components))[:]
	defer {
		for m in blacklisted_locals {
			delete(m)
		}
		delete(blacklisted_locals)
	}

	q: queue.Queue(int)
	defer queue.destroy(&q)

	deps_left: [dynamic]int = make([dynamic]int, len(g.components))
	defer delete(deps_left)

	for _, cidx in g.components {
		deps_left[cidx] = len(g.component_cons[cidx])
	}

	for component, cidx in g.components {
		if deps_left[cidx] == 0 {
			queue.push(&q, cidx)
		}
	}

	locals: map[ir.Local]struct{}
	defer delete(locals)

	for queue.len(q) > 0 {
		cidx := queue.pop_front(&q)
		component := g.components[cidx]

		for prev in g.component_pred[cidx] {
			if deps_left[prev] == 1 {
				queue.push(&q, prev)
			}
			deps_left[prev] -= 1
		}

		clear(&locals)
		extract_component_locals(component, &locals, proc(locals: ^map[ir.Local]struct{}, local: ir.Local) {
			locals[local] = {}
		})

		// inherit blacklists
		for dep in g.component_cons[cidx] {
			for local in blacklisted_locals[dep] {
				blacklisted_locals[cidx][local] = {}
			}
		}

		// all locals die here
		for local in locals {
			if local in blacklisted_locals[cidx] {
				continue
			}

			res[{local = local, component = cidx}] = {}
			blacklisted_locals[cidx][local] = {}
		}

	}

	first_cidx := g.component_of[g.func.blocks[0].label]
	for local in g.locals {
		if local not_in blacklisted_locals[first_cidx] {
			res[{component = first_cidx, local = local}] = {}
		}
	}

	return res
}

@(private = "file")
extract_component_locals :: proc(c: []^ir.Block, data: $T, $func: proc(data: T, local: ir.Local)) {
	for block in c {
		extract_block_locals(block^, data, func)
	}
}

@(private = "file")
extract_block_locals :: proc(b: ir.Block, data: $T, $func: proc(data: T, local: ir.Local)) {
	wrapper :: proc(data: T, op: ir.Operand) {
		local, ok := op.(ir.Local)
		if !ok {
			return
		}

		func(data, local)
	}

	for instr in b.data {
		switch instr in instr {
		case ir.Instr2:
			wrapper(data, instr.dst)
			wrapper(data, instr.lhs)
			wrapper(data, instr.rhs)
		case ir.Instr1:
			wrapper(data, instr.dst)
			wrapper(data, instr.val)
		case ir.Load:
			wrapper(data, instr.dst)
			wrapper(data, instr.addr)
		case ir.Store:
			wrapper(data, instr.val)
			wrapper(data, instr.addr)
		case ir.Call:
			wrapper(data, instr.dst)
			wrapper(data, instr.f)
			for arg in instr.args {
				wrapper(data, arg)
			}
		case ir.PhiWrite:
			wrapper(data, instr.dst)
			wrapper(data, instr.val)
		}
	}

	assert(b.action != nil)
	switch action in b.action {
	case ir.ActionJump:
	case ir.ActionReturn: wrapper(data, ir.Operand(action))
	case ir.ActionCond: wrapper(data, action.cond)
	}
}

@(private = "file")
solve_linear_interference :: proc(
	g: BlockGraph,
	is_last_use: map[ComponentLocal]struct{},
	cidx: int,
	locals: []ir.Local,
	dst: ^Interference,
) {
	if is_loop(g.components[cidx]) {
		// everything interferes with everything
		for lhs, i in locals {
			for rhs in locals[:i] {
				dst[{min(lhs, rhs), max(lhs, rhs)}] = {}
			}
		}

		return
	}

	block := g.components[cidx][0]

	Type :: enum u8 {
		DEFINITION,
		LAST_USE,
	}
	Event :: struct {
		// happens before instruction idx
		// for uses inside action idx == len(block.data) and after is len(block.data) +1
		idx:   int,
		local: ir.Local,
		type:  Type,
	}

	events: [dynamic]Event
	defer delete(events)

	// add definition events
	for instr, idx in block.data {
		dst: ir.Local
		switch instr in instr {
		case ir.Instr2: dst = instr.dst
		case ir.Instr1: dst = instr.dst
		case ir.Load: dst = instr.dst
		case ir.Store:
		case ir.Call: dst = instr.dst
		case ir.PhiWrite: dst = instr.dst // multiple phi writes to same dst cannot happen in the same block per invariant
		}

		if dst <= 0 {
			continue
		}

		append(&events, Event{idx = idx + 1, local = dst, type = .DEFINITION})
	}

	{
		last_use_found: map[ir.Local]struct{}
		defer delete(last_use_found)

		S :: struct {
			cidx:        int,
			ev:          ^[dynamic]Event,
			found:       ^map[ir.Local]struct{},
			is_last_use: map[ComponentLocal]struct{},
		}
		s := S {
			cidx        = cidx,
			ev          = &events,
			found       = &last_use_found,
			is_last_use = is_last_use,
		}

		add_last_use :: proc(s: S, op: ir.Operand, idx: int) {
			local, is_local := op.(ir.Local)
			if !is_local || local in s.found || (ComponentLocal{s.cidx, local}) not_in s.is_last_use {
				return
			}

			s.found[local] = {}
			append(s.ev, Event{type = .LAST_USE, idx = idx, local = local})
		}

		assert(block.action != nil)
		switch action in block.action {
		case ir.ActionJump:
		case ir.ActionReturn: add_last_use(s, ir.Operand(action), len(block.data) + 1)
		case ir.ActionCond: add_last_use(s, action.cond, len(block.data) + 1)
		}

		#reverse for instr, idx in block.data {
			switch instr in instr {
			case ir.Instr2:
				add_last_use(s, instr.dst, idx + 1)
				add_last_use(s, instr.lhs, idx + 1)
				add_last_use(s, instr.rhs, idx + 1)
			case ir.Instr1:
				add_last_use(s, instr.dst, idx + 1)
				add_last_use(s, instr.val, idx + 1)
			case ir.Load:
				add_last_use(s, instr.addr, idx + 1)
				add_last_use(s, instr.dst, idx + 1)
			case ir.Store:
				add_last_use(s, instr.addr, idx + 1)
				add_last_use(s, instr.val, idx + 1)
			case ir.Call:
				add_last_use(s, instr.dst, idx + 1)
				add_last_use(s, instr.f, idx + 1)
				for arg in instr.args {
					add_last_use(s, arg, idx + 1)
				}
			case ir.PhiWrite:
				add_last_use(s, instr.dst, idx + 1)
				add_last_use(s, instr.val, idx + 1)
			}
		}
	}

	slice.sort_by(events[:], proc(lhs, rhs: Event) -> bool {
		switch {
		case lhs.idx != rhs.idx: return lhs.idx < rhs.idx
		case lhs.type == .LAST_USE && rhs.type == .DEFINITION: return true
		case: return lhs.local < rhs.local
		}
	})

	live_locals: map[ir.Local]struct{}
	defer delete(live_locals)

	{
		defined_in_events: map[ir.Local]struct{}
		defer delete(defined_in_events)

		for ev in events {
			if ev.type == .DEFINITION {
				defined_in_events[ev.local] = {}
			}
		}

		for local in locals {
			if local not_in defined_in_events {
				live_locals[local] = {}
			}
		}
	}

	last_ev_instr_idx: int = -1
	if len(events) > 0 {
		last_ev_instr_idx = events[len(events) - 1].idx
	}

	ev_idx: int = 0
	for instr_idx := -1; instr_idx <= last_ev_instr_idx; instr_idx += 1 {
		for ; ev_idx < len(events) && events[ev_idx].idx <= instr_idx; ev_idx += 1 {
			switch ev := events[ev_idx]; ev.type {
			case .DEFINITION: live_locals[ev.local] = {}
			case .LAST_USE: delete_key(&live_locals, ev.local)
			}
		}

		for a in live_locals {
			for b in live_locals {
				if a >= b {
					continue
				}
				dst[{a, b}] = {}
			}
		}
	}
}

@(private = "file")
is_loop :: proc(c: []^ir.Block) -> bool {
	if len(c) > 1 { return true }

	b := c[0]
	assert(b.action != nil)
	switch action in b.action {
	case ir.ActionJump: return ir.Label(action) == b.label
	case ir.ActionCond: return action.non_zero_block == b.label || action.zero_block == b.label
	case ir.ActionReturn: return false
	}

	return false
}

@(private = "file")
is_local_used :: proc(l: ir.Local, b: ir.Block) -> bool {
	assert(b.action != nil)
	switch action in b.action {
	case ir.ActionJump:
	case ir.ActionReturn: if action == l { return true }
	case ir.ActionCond: if action.cond == l { return true }
	}

	for instr in b.data {
		switch instr in instr {
		case ir.Instr2: return instr.lhs == l || instr.rhs == l || instr.dst == l
		case ir.Instr1: return instr.val == l || instr.dst == l
		case ir.Load: return instr.addr == l || instr.dst == l
		case ir.Store: return instr.addr == l || instr.val == l
		case ir.Call:
			if instr.f == l || instr.dst == l {
				return true
			}
			for arg in instr.args {
				if arg == l {
					return true
				}
			}
			return false
		case ir.PhiWrite: return instr.dst == l || instr.val == l
		}
	}

	return false
}

destroy_interference :: proc(i: Interference) {
	delete(i)
}

compact :: proc(s: $S/[]$T) -> S where intrinsics.type_is_comparable(T) {
	if len(s) == 0 {
		return s
	}

	idx := 1
	for i in 1 ..< len(s) {
		if s[i] != s[i - 1] {
			s[idx] = s[i]; idx += 1
		}
	}

	return s[:idx]
}
