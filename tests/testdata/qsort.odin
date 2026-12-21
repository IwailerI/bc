package qsort

import "core:fmt"
import "core:slice"
import "testlib:input"

main :: proc() {
	input.words()
	n := input.read_int()

	buf := make([]int, n)

	for &elem in buf {
		elem = input.read_int()
	}

	slice.sort(buf)

	for elem in buf {
		fmt.printf(" %d", elem)
	}

	fmt.println()
}
