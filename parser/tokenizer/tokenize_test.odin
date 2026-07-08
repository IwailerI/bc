package tokenizer

import "core:fmt"
import "core:log"
import "core:strings"
import "core:testing"

@(test)
test_tokenize :: proc(t: ^testing.T) {
	src := `/* The following function will print a non-negative number, n, to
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

/* The following function is a general formatting, printing, and
   conversion subroutine.  The first argument is a format string.
   Character sequences of the form '%x' are interpreted and cause
   conversion of type 'x' of the next argument, other character
   sequences are printed verbatim.   Thus

    printf("delta is %d*n", delta);

    will convert the variable delta to decimal (%d) and print the
    string with the converted form of delta in place of %d.   The
    conversions %d-decimal, %o-octal, *s-string and %c-character
    are allowed.

    This program calls upon the function 'printn'. (see section
    9.1) */

printf(fmt, x1,x2,x3,x4,x5,x6,x7,x8,x9) {
	extrn printn, char, putchar;
	auto adx, x, c, i, j;

	i= 0;	/* fmt index */
	adx = &x1;	/* argument pointer */
loop :
	while((c=char(fmt,i++) ) != '%') {
		if(c == '*e')
			return;
		putchar(c);
	}
	x = *adx++;
	switch c = char(fmt,i++) {

	case 'd': /* decimal */
	case 'o': /* octal */
		if(x < O) {
			x = -x ;
			putchar('-');
		}
		printn(x, c=='o'?8:1O);
		goto loop;

	case 'c' : /* char */
		putchar(x);
		goto loop;

	case 's': /* string */
		while(c=char(x, j++)) != '*e')
			putchar(c);
		goto loop;
	}
	putchar('%') ;
	i--;
	adx--;
	goto loop;
}
`

	res: [dynamic]Token

	defer destroy_tokens(res[:])
	defer delete(res)

	n := tokenize(src, &res)

	if n < len(src) {
		log.errorf("source not tokenized:\n%q", src[n:])
	}

	sb := strings.builder_make()
	defer strings.builder_destroy(&sb)

	write_token_stream(&sb, res[:], format = true)

	want := `printn ( n , b ) {
	extrn putchar ;
	auto a ;
	if ( a = n / b ) printn ( a , b ) ;
	putchar ( n % b + 48 /*'0'*/ ) ;
}
printf ( fmt , x1 , x2 , x3 , x4 , x5 , x6 , x7 , x8 , x9 ) {
	extrn printn , char , putchar ;
	auto adx , x , c , i , j ;
	i = 0 ;
	adx = & x1 ;
	loop : while ( ( c = char ( fmt , i ++ ) ) != 37 /*'%'*/ ) {
		if ( c == 18446744073709551615 /*'*e'*/ ) return ;
		putchar ( c ) ;
	}
	x = * adx ++ ;
	switch c = char ( fmt , i ++ ) {
		case 100 /*'d'*/ : case 111 /*'o'*/ : if ( x < O ) {
			x = - x ;
			putchar ( 45 /*'-'*/ ) ;
		}
		printn ( x , c == 111 /*'o'*/ ? 8 : 1 O ) ;
		goto loop ;
		case 99 /*'c'*/ : putchar ( x ) ;
		goto loop ;
		case 115 /*'s'*/ : while ( c = char ( x , j ++ ) ) != 18446744073709551615 /*'*e'*/ ) putchar ( c ) ;
		goto loop ;
	}
	putchar ( 37 /*'%'*/ ) ;
	i -- ;
	adx -- ;
	goto loop ;
}
`
	got := strings.to_string(sb)

	if got != want {
		log.errorf(
			"wrong tokenization\n==== GOT ====\n%s\n==== WANT ====\n%s\n===========\n",
			got,
			want,
		)
	}
}
