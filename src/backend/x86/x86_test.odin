#+test
package x86

import "src:ir"
import "src:parser"
test_compile_func :: proc() {

	defs, _ := parser.parse(
		`
main() {}
printn(n, b) {
    extrn putchar;
    auto a;
    if (a=(n/b)) printn(a, b);
    putchar(((n%b) + '0'));
}

	`,
	)

	tu := ir.new_from_ast(defs)

	compile_globals(s, tu)
}
