package ir

import "core:testing"
import "src:ir"
import "src:parser"

tu_from_source :: proc(t: ^testing.T, src: string) -> TranslationUnit {
	return ir.new_from_ast(parser.must_parse(t, src))
}

func_from_source :: proc(t: ^testing.T, src: string) -> FuncDef {
	tu := tu_from_source(t, src)

	testing.expect_value(t, len(tu.funcs), 1)

	res := tu.funcs[0]
	tu.funcs[0] = {}

	unit_destroy(tu)

	return res
}
