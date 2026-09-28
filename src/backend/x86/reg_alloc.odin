package x86

import "core:container/queue"
import "core:rexcode/isa/x86"

import "src:ir"
import "src:ir/passes"

StackSlot :: int

Slot :: union {
	x86.GPR64,
	StackSlot, // 0 based
}

@(rodata)
REG_SEQ := [?]x86.GPR64 {
	// RAX, RDX reserved for division
	// RCX reserved for bit shifts
	// RSP reserved for stack pointer
	.RSI,
	.RBX,
	.RBP,
	.RDI,
	.R8,
	.R9,
	.R10,
	.R11,
	.R12,
	.R13,
	.R14,
	.R15,
}

RegState :: struct {
	real:  bit_set[x86.GPR64],
	stack: uint,
}

// TODO: alloc arguments into proper slots
reg_alloc :: proc(interference: passes.Interference, dst: ^map[ir.Local]Slot) {
	append_val :: proc(arr: [dynamic]$T, val: T) -> [dynamic]T {
		arr := arr
		append(&arr, val)
		return arr
	}

	adj: map[ir.Local][dynamic]ir.Local
	defer {
		for _, v in adj {
			delete(v)
		}
		delete(adj)
	}

	min_local: ir.Local = ir.Local(1) << (size_of(ir.Local) - 2)

	for pair in interference {
		min_local = min(min_local, pair.x, pair.y)

		adj[pair.x] = append_val(adj[pair.x], pair.y)
		adj[pair.y] = append_val(adj[pair.y], pair.x)
	}

	q: queue.Queue(ir.Local)
	queue.push(&q, min_local)

	visited: map[ir.Local]struct{}
	defer delete(visited)

	visited[min_local] = {}

	seen: map[Slot]struct{}
	defer delete(seen)

	res: map[ir.Local]Slot

	outer: for queue.len(q) > 0 {
		node := queue.pop_back(&q)

		cons := adj[node]

		clear(&seen)
		for con in cons {
			seen[res[con]] = {}

			if con not_in visited {
				queue.push(&q, con)
				visited[con] = {}
			}
		}

		for reg in REG_SEQ {
			if reg not_in seen {
				res[node] = reg
				continue outer
			}
		}

		for slot := StackSlot(0);; slot += 1 {
			if slot not_in seen {
				res[node] = slot
				continue outer
			}
		}
	}

	return res
}
