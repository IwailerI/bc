package std

import "base:runtime"
import "core:fmt"

add :: proc "naked" () {
	a := param(1)
	b := param(2)
	ret(a + b)
}

main :: proc() {
	fmt.println(call_from_odin(add, 1, 2))
}
