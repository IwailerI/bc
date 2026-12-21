package runner

import "base:runtime"
import "core:fmt"
import "core:mem"

panic_on_err_allocator_proc :: proc(
	data: rawptr,
	mode: mem.Allocator_Mode,
	size, alignment: int,
	old_memory: rawptr,
	old_size: int,
	location := #caller_location,
) -> (
	[]byte,
	mem.Allocator_Error,
) {
	inner := (^mem.Allocator)(data)

	res, err := inner.procedure(inner.data, mode, size, alignment, old_memory, old_size, location)
	if err != nil {
		fmt.panicf("allocation error: %v", err, loc = location)
	}

	return res, nil
}

global_static_arena: mem.Allocator

@(init)
_init_global_static_arena :: proc "contextless" () {
	context = runtime.default_context()

	@(static) buffer: [4 << 10]byte

	@(static) arena: mem.Arena
	mem.arena_init(&arena, buffer[:])

	@(static) async: mem.Mutex_Allocator
	mem.mutex_allocator_init(&async, mem.arena_allocator(&arena))

	@(static) async_allocator: mem.Allocator
	async_allocator = mem.mutex_allocator(&async)

	panic_allocator := mem.Allocator {
		data      = &async_allocator,
		procedure = panic_on_err_allocator_proc,
	}

	global_static_arena = panic_allocator
}
