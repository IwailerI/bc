package bfs

import "core:container/queue"
import "core:fmt"
import "core:slice"
import "testlib:input"

cons: [100][dynamic]int

main :: proc() {
	input.words()
	n := input.read_int()

	for _ in 0 ..< n - 1 {
		a := input.read_int(); a -= 1
		b := input.read_int(); b -= 1

		append(&cons[a], b)
		append(&cons[b], a)
	}

	for cons in cons {
		slice.sort(cons[:])
	}

	Q :: struct {
		node:  int,
		prev:  int,
		depth: int,
	}

	q: queue.Queue(Q)
	defer queue.destroy(&q)

	queue.push(&q, {node = 0, prev = -1, depth = 1})

	for queue.len(q) > 0 {
		elem := queue.pop_front(&q)
		fmt.printfln("%d %d", elem.depth, elem.node + 1, flush = false)

		for con in cons[elem.node] {
			if con == elem.prev {
				continue
			}

			queue.push(&q, Q{node = con, prev = elem.node, depth = elem.depth + 1})
		}
	}
}
