package x86

import "src:ir"

in_range :: proc "contextless" (val: ir.Operand, lo: i64, hi: i64) -> bool {
	v := i64(val.(ir.Word) or_return)
	return lo <= v && v <= hi
}
