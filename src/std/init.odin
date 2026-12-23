package std

import "base:runtime"
import "lib"
import "linux"

init_finished: bool
runtime_internal_func :: proc "contextless" (loc := #caller_location) {
	if !init_finished {
		return
	}

	context = runtime.default_context()

	panic("__b_runtime_* function called from usercode", loc = loc)
}

MAX_ARGS :: 1023

// On initial glance, B's spec matches linux system v abi, if we point argv to the initial rsp.
// This will not work for a multitude of reasons:
// - Strings are 0 terminated, not \x04 terminated.
// - Pointers are not encoded (not divided by 8).
//
// One might assume that dividing pointers by 8 and replacing termination of the strings will be enough (valid in linux).
// It will not work, since no alignment guarantees are present for strings and we require 8-aligned pointers.
// Instead, we declare our own argv vector.
argv_data: [MAX_ARGS + 1]i64

// Compiler knows this symbol.
// Initialized in __b_runtime_init_argv.
@(export)
argv: i64

allocate :: proc(size: uint) -> []byte {
	if size == 0 {
		return nil
	}

	ptr, err := linux.mmap(0, uint(size), {.READ, .WRITE}, {.ANONYMOUS, .PRIVATE})
	if err != nil || ptr == nil {
		panic("b runtime: memory allocation failed")
	}

	return ([^]byte)(ptr)[:size]
}

// len of c string not including 0 termination
@(optimization_mode = "none") // required so that compiler does not collapse this to a strlen call.
cstring_len :: proc "c" (s: cstring) -> int {
	s := ([^]byte)(s)

	if s == nil {
		return 0
	}

	size: int
	for ; s[size] != 0; size += 1 {  }

	return size
}

// copy data of a cstring, 0 termination is not copied
@(require = true)
cstring_copy_data :: proc(dst: []byte, s: cstring) -> int {
	l := cstring_len(s)
	return copy(dst, ([^]byte)(s)[:l])
}

align_backward :: proc "contextless" (v: $I, align: I) -> I {
	assert_contextless(align & (align - 1) == 0 && align != 0)
	return v &~ (align - 1)
}

align_forward :: proc "contextless" (v: $I, align: I) -> I {
	return align_backward(v + (align - 1), align)
}

// Compiler knows this signature, do not change it.
@(export)
__b_runtime_init_finish :: proc "c" () {
	runtime_internal_func()

	init_finished = true
}

// Compiler knows this signature, do not change it.
@(export)
__b_runtime_init_argv :: proc "c" (entry_rsp: rawptr) {
	runtime_internal_func()

	context = runtime.default_context()

	argv = lib.make_raw_pointer(&argv_data)

	argc := (^i64)(entry_rsp)^

	if argc < 0 || argc > MAX_ARGS {
		panic("b runtime: too many args")
	}

	args := ([^]cstring)(uintptr(entry_rsp) + 8)[:argc]

	total_size: uint = 0
	for s in args {
		size := uint(cstring_len(s)) + 2
		total_size += align_forward(size, 8)
	}

	string_arena := allocate(total_size)
	n := 0

	argv_data[0] = argc
	for arg, idx in args {
		argv_data[idx + 1] = lib.make_raw_pointer(&string_arena[n])

		n += cstring_copy_data(string_arena[n:], arg)
		string_arena[n] = 4
		string_arena[n + 1] = 0
		n += 2

		n = align_forward(n, 8)
	}

}
