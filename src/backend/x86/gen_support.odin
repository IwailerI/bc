// This file defines supporting functions for the generated file.
package x86

import "src:ir"

in_range :: proc "contextless" (val: ir.Operand, lo: i64, hi: i64) -> bool {
	v := i64(val.(ir.Word) or_return)
	return lo <= v && v <= hi
}

operand_eq :: proc(s: ^FuncCompilerState, a, b: ir.Operand) -> bool {
	if a == b {
		return true
	}

	a, ok_a := a.(ir.Local)
	b, ok_b := b.(ir.Local)

	return ok_a && ok_b && s.locals[a] == s.locals[b]
}
