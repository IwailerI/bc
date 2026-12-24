package std

import "linux"

MAX_ARENA_SIZE :: 100 << 20 // 100 MiB

Arena :: struct {
	buf:    []byte,
	offset: int,
	init:   bool,
}

arena: Arena

arena_init :: proc() {
	if arena.init {
		return
	}

	ptr, err := linux.mmap(0, MAX_ARENA_SIZE, {.READ, .WRITE}, {.PRIVATE, .ANONYMOUS})
	if err != nil || ptr == nil {
		panic("b runtime: memory allocation failed")
	}

	arena = {
		init   = true,
		offset = 0,
		buf    = ([^]byte)(ptr)[:MAX_ARENA_SIZE],
	}
}

arena_reset :: proc() {
	if !arena.init {
		return
	}

	arena.offset = 0
}

arena_alloc :: proc(size: int, align: int = 1) -> []byte {
	assert(size >= 0)

	arena_init()

	offset := align_forward(arena.offset, align)

	ensure(len(arena.buf[offset:]) >= size, "b runtime: arena: out of memory")

	res := arena.buf[offset:][:size]
	arena.offset = offset + size

	return res
}

ArenaTemp :: distinct int

arena_begin_temp :: proc() -> ArenaTemp {
	if !arena.init {
		return 0
	}

	return ArenaTemp(arena.offset)
}

arena_end_temp :: proc(t: ArenaTemp) {
	if !arena.init {
		return
	}

	arena.offset = min(arena.offset, int(t))
}

@(deferred_out = arena_end_temp)
arena_temp_guard :: proc() -> ArenaTemp {
	return arena_begin_temp()
}

arena_alloc_slice :: proc($T: typeid, size: int) -> []T {
	if size == 0 {
		return nil
	}

	assert(size > 0)
	buf := arena_alloc(size_of(T) * size, align_of(T))

	return ([^]T)(raw_data(buf))[:size]
}
