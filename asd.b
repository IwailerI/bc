/* The following function is a general formatting, printing, and
   conversion subroutine.  The first argument is a format string.
   Character sequences of the form `%x' are interpreted and cause
   conversion of type 'x' of the next argument, other character
   sequences are printed verbatim.   Thus

    printf("delta is %d*n", delta);

    will convert the variable delta to decimal (%d) and print the
    string with the converted form of delta in place of %d.   The
    conversions %d-decimal, %o-octal, *s-string and %c-character
    are allowed.

    This program calls upon the function `printn'. (see section
    9.1) */

custom_printf_vec(fmt, args) {
    extrn printn, char, putchar, blackbox;
    auto adx, x, c, i, j;

    i= 0;	/* fmt index */
    adx = args;	/* argument pointer */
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
        if(x < 0) {
            x = -x ;
            putchar('-');
        }
        printn(x, c=='o'?8:10);
        goto loop;

    case 'c' : /* char */
        putchar(x);
        goto loop;

    case 's': /* string */
        j = 0;
        while((c=char(x, j++)) != '*e')
            putchar(c);
        goto loop;
    }
    putchar('%') ;
    i--;
    adx--;
    goto loop;
}

custom_printf(fmt, a1, a2, a3, a4, a5, a6, a7, a8, a9) {
    auto vec 9;
    vec[0] = a1;
    vec[1] = a2;
    vec[2] = a3;
    vec[3] = a4;
    vec[4] = a5;
    vec[5] = a6;
    vec[6] = a7;
    vec[7] = a8;
    vec[8] = a9;
    custom_printf_vec(fmt, vec);
}

main () {
    /* Basic decimal printing */
    custom_printf("Number: %d*n", 42);
    custom_printf("Negative: %d*n", -123);
    custom_printf("Zero: %d*n", 0);

    /* Octal printing */
    custom_printf("Octal: %o*n", 10);
    custom_printf("Octal: %o*n", 64);
    custom_printf("Octal: %o*n", 255);

    /* Character printing */
    custom_printf("Character: %c*n", 'A');
    custom_printf("Symbol: %c*n", '+');
    custom_printf("Digit: %c*n", '7');

    /* String printing */
    custom_printf("Hello, %s!*n", "world");
    custom_printf("Name: %s*n", "Alice");
    custom_printf("Message: %s*n", "B language is fun");

    /* Multiple arguments */
    custom_printf("Name: %s, Age: %d*n", "Alice", 25);
    custom_printf("Character: %c, Number: %d, Octal: %o*n",
                  'X', 42, 42);
    custom_printf("%s scored %d points*n", "Bob", 100);

    /* Mixed formatting */
    custom_printf("User: %s, ID: %d, Initial: %c*n",
                  "John", 123, 'J');
    custom_printf("Decimal: %d, Octal: %o, Character: %c*n",
                  64, 64, 'A');

    /* Literal percent */
    custom_printf("Progress: 100% complete*n");

    /* Maximum nine arguments */
    custom_printf("%d %d %d %d %d %d %d %d %d*n",
                  1, 2, 3, 4, 5, 6, 7, 8, 9);
}
