package parser

import "core:log"
import "core:testing"

import "ast"

@(test)
test_parse :: proc(t: ^testing.T) {
	SRC :: `
    /* The following function will print a non-negative number, n, to
      the base b, where 2<=b<=10,  This routine uses the fact that
      in the ANSCII character set, the digits O to 9 have sequential
      code values.  */

    printn(n,b) {
    	extrn putchar;
    	auto a;

    	if(a=n/b) /* assignment, not test for equality */
    		printn(a, b); /* recursive */
    	putchar(n%b + '0');
    }

	`

	res, errs := parse(SRC)

	defer {
		for res in res {
			ast.destroy(res)
		}
		delete(res)
		delete(errs)
	}

	for err in errs {
		log.errorf("ERROR: %w", err)
	}

	for res in res {
		log.infof("---\n%w", res)
	}
}
