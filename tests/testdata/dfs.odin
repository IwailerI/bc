package dfs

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

	dfs(0)
}

dfs :: proc(node: int, prev := -1) {
	fmt.println(node + 1, flush = false)

	for next in cons[node] {
		if next == prev {
			continue
		}
		dfs(next, node)
	}
}
