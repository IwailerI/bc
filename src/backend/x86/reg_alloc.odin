package x86

import "core:container/queue"
import "core:fmt"
import "core:log"
import "core:rexcode/isa/x86"
import "core:slice"

import "src:ir"
import "src:ir/passes"

StackSlot :: int

Slot :: union {
	x86.GPR64,
	StackSlot, // 0 based
}

@(rodata)
REG_ALLOC_SEQ := [?]x86.GPR64 {
	// RAX, RDX reserved for division
	// RCX reserved for bit shifts
	// RSP reserved for stack pointer

	// These will contain arguments, they should be allocated first
	.RDI,
	.RSI,
	.R8,
	.R9,
	// RDX is reserved
	// RCX is reserved

	// These are in no particular order
	.RBX,
	.RBP,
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

func_reg_alloc :: proc(interference: passes.Interference, locals: []ir.Local, args: []ir.Local) -> map[ir.Local]Slot {
	res: map[ir.Local]Slot

	reg_args := min(len(args), len(ARG_REGISTERS))

	for arg, idx in args[:reg_args] {
		if !slice.contains(REG_ALLOC_SEQ[:], ARG_REGISTERS[idx]) {
			continue
		}

		res[arg] = ARG_REGISTERS[idx]
	}

	for arg, idx in args[reg_args:] {
		res[arg] = -StackSlot(idx + 1)
	}

	reg_alloc(interference, locals, &res)

	log.debugf("reg alloc: %#w", res)

	return res
}

reg_alloc :: proc(interference: passes.Interference, locals: []ir.Local, dst: ^map[ir.Local]Slot) {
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

	for pair in interference {
		adj[pair.x] = append_val(adj[pair.x], pair.y)
		adj[pair.y] = append_val(adj[pair.y], pair.x)
	}

	locals := slice.clone(locals)
	defer delete(locals)
	slice.sort(locals)

	visited: map[ir.Local]struct{}
	defer delete(visited)

	for key in dst {
		visited[key] = {}
	}

	q: queue.Queue(ir.Local)
	defer queue.destroy(&q)

	for elem in locals {
		if elem in visited { continue }

		queue.push(&q, elem)

		visited[elem] = {}

		seen: map[Slot]struct{}
		defer delete(seen)

		outer: for queue.len(q) > 0 {
			node := queue.pop_back(&q)

			cons := adj[node]

			clear(&seen)
			for con in cons {
				seen[dst[con]] = {}

				if con not_in visited {
					queue.push(&q, con)
					visited[con] = {}
				}
			}

			for reg in REG_ALLOC_SEQ {
				if reg not_in seen {
					dst[node] = reg
					continue outer
				}
			}

			for slot := StackSlot(0);; slot += 1 {
				if slot not_in seen {
					dst[node] = slot
					continue outer
				}
			}
		}
	}

	when !ODIN_DISABLE_ASSERT {
		for key in locals {
			fmt.assertf(key in dst, "unallocated local %w", key)
			fmt.assertf(dst[key] != nil, "nil slot for local %w", key)
		}
	}
}
