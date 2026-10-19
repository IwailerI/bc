#+private file
package ir

import "core:log"
import "core:strings"
import "core:testing"
import "src:checker"

import "src:ast"
import "src:parser"

B_SOURCE :: #load("testdata/file1.b", string)

// TODO: replace this test

@(test)
test_compile :: proc(t: ^testing.T) {
	res, errs := parser.parse(B_SOURCE)

	defer {
		for val in res {
			ast.destroy(val)
		}
		delete(res)
	}

	ensure(len(errs) == 0)
	delete(errs)

	checker_errs := checker.check(res)
	ensure(len(checker_errs) == 0)
	delete(checker_errs)

	sb: strings.Builder
	defer strings.builder_destroy(&sb)

	for def in res {
		ast.print_scheme(strings.to_stream(&sb), def)
		strings.write_byte(&sb, '\n')
	}
	log.debug(strings.to_string(sb))

	tu := from_ast(res)

	strings.builder_reset(&sb)
	// irprint.wprint(strings.to_stream(&sb), tu)

	log.debug(strings.to_string(sb))
}
