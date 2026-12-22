package parser

import "core:log"
import vmem "core:mem/virtual"
import "core:testing"

import "src:ast"

must_parse :: proc(t: ^testing.T, src: string) -> []^ast.Def {
	assert(ODIN_TEST) // runtime assertion, we sill want to compile

	arena := new(vmem.Arena)
	testing.expect_value(t, vmem.arena_init_growing(arena), nil)

	testing.cleanup(t, proc(ptr: rawptr) {
			arena := (^vmem.Arena)(ptr)
			vmem.arena_destroy(arena)
			free(arena)
		}, arena)

	res, errs := parse(src, vmem.arena_allocator(arena))
	for err in errs {
		log.errorf("parse error: %w", err)
	}

	if len(errs) > 0 {
		testing.fail_now(t, "parse failed")
	}

	return res
}
