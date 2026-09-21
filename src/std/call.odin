package std

import "core:slice"

foreign import magic "magic.s"

foreign magic {
	magic_call_from_odin :: proc "c" (stack: rawptr, func: rawptr) -> i64 ---
}

param :: #force_inline proc "contextless" ($n: u32) -> i64 {
	#assert(u64(n) * 8 / 8 == u64(n))
	return _param(n * 8)
}

ret0 :: #force_inline proc "contextless" () -> ! {
	_ret0()
}

ret1 :: #force_inline proc "contextless" (v: i64) -> ! {
	_ret1(v)
}

ret :: proc {
	ret0,
	ret1,
}

call_from_odin :: proc(fn: proc "naked" (), args: ..i64) -> i64 {
	stack := slice.reinterpret([]i64, make([]byte, 1024 * 1024 * 8))
	defer delete(stack)

	// stack[len(stack)-8] -> rip
	for arg, idx in args {
		stack[len(stack) - 9 - idx] = arg
	}

	return magic_call_from_odin(&stack[len(stack) - 1], rawptr(fn))
}
