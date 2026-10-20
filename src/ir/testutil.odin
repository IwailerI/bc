package ir

import "core:log"
import "core:testing"
import "src:ast"
import "src:ir"
import "src:parser"

tu_from_source :: proc(t: ^testing.T, src: string) -> TranslationUnit {
	res, errs := parser.parse(src)
	for err in errs {
		log.errorf("parse error: %w", err)
	}

	testing.expect_value(t, len(errs), 0)
	delete(errs)

	defer {
		for v in res {
			ast.destroy(v)
		}
		delete(res)
	}

	return ir.new_from_ast(res)
}

func_from_source :: proc(t: ^testing.T, src: string) -> FuncDef {
	tu := tu_from_source(t, src)

	testing.expect_value(t, len(tu.funcs), 1)

	res := tu.funcs[0]
	tu.funcs[0] = {}

	unit_destroy(tu)

	return res
}
