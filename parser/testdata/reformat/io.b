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
		printn(x, c=='o'?8:10);
		goto loop;

	case 'c' : /* char */
		putchar(x);
		goto loop;

	case 's': /* string */
		while(c=char(x, j++) != '*e')
			putchar(c);
		goto loop;
	}
	putchar('%') ;
	i--;
	adx--;
	goto loop;
}
--- AST ---
FuncDef(name=NameExpr("printf"), arg=NameExpr("fmt"), arg=NameExpr("x1"), arg=NameExpr("x2"), arg=NameExpr("x3"), arg=NameExpr("x4"), arg=NameExpr("x5"), arg=NameExpr("x6"), arg=NameExpr("x7"), arg=NameExpr("x8"), arg=NameExpr("x9"), body=CompoundStmt([ExternDeclStmt([NameExpr("printn"), NameExpr("char"), NameExpr("putchar")]), AutoDeclStmt([AutoDecl(name=NameExpr("adx")), AutoDecl(name=NameExpr("x")), AutoDecl(name=NameExpr("c")), AutoDecl(name=NameExpr("i")), AutoDecl(name=NameExpr("j"))]), ImplicitStmt(BinOpExpr(op=ASSIGN, lhs=NameExpr("i"), rhs=IntExpr(0))), ImplicitStmt(BinOpExpr(op=ASSIGN, lhs=NameExpr("adx"), rhs=UnaryOpExpr(op=REF, val=NameExpr("x1")))), LabelStmt(NameExpr("loop")), WhileStmt(cond=BinOpExpr(op=NEQ, lhs=BinOpExpr(op=ASSIGN, lhs=NameExpr("c"), rhs=CallExpr(f=NameExpr("char"), arg=NameExpr("fmt"), arg=UnaryOpExpr(op=POST_INC, val=NameExpr("i")))), rhs=IntExpr(37)), body=CompoundStmt([IfStmt(cond=BinOpExpr(op=EQ, lhs=NameExpr("c"), rhs=IntExpr(18446744073709551615)), then_stmt=ReturnStmt), ImplicitStmt(CallExpr(f=NameExpr("putchar"), arg=NameExpr("c")))])), ImplicitStmt(BinOpExpr(op=ASSIGN, lhs=NameExpr("x"), rhs=UnaryOpExpr(op=DEREF, val=UnaryOpExpr(op=POST_INC, val=NameExpr("adx"))))), SwitchStmt(val=BinOpExpr(op=ASSIGN, lhs=NameExpr("c"), rhs=CallExpr(f=NameExpr("char"), arg=NameExpr("fmt"), arg=UnaryOpExpr(op=POST_INC, val=NameExpr("i")))), case=Case(val=IntExpr(100), body=CompoundStmt([])), case=Case(val=IntExpr(111), body=CompoundStmt([IfStmt(cond=BinOpExpr(op=LT, lhs=NameExpr("x"), rhs=NameExpr("O")), then_stmt=CompoundStmt([ImplicitStmt(BinOpExpr(op=ASSIGN, lhs=NameExpr("x"), rhs=UnaryOpExpr(op=NEG, val=NameExpr("x")))), ImplicitStmt(CallExpr(f=NameExpr("putchar"), arg=IntExpr(45)))])), ImplicitStmt(CallExpr(f=NameExpr("printn"), arg=NameExpr("x"), arg=ConditionalExpr(cond=BinOpExpr(op=EQ, lhs=NameExpr("c"), rhs=IntExpr(111)), then_val=IntExpr(8), else_val=IntExpr(10)))), GotoStmt(NameExpr("loop"))])), case=Case(val=IntExpr(99), body=CompoundStmt([ImplicitStmt(CallExpr(f=NameExpr("putchar"), arg=NameExpr("x"))), GotoStmt(NameExpr("loop"))])), case=Case(val=IntExpr(115), body=CompoundStmt([WhileStmt(cond=BinOpExpr(op=ASSIGN, lhs=NameExpr("c"), rhs=BinOpExpr(op=NEQ, lhs=CallExpr(f=NameExpr("char"), arg=NameExpr("x"), arg=UnaryOpExpr(op=POST_INC, val=NameExpr("j"))), rhs=IntExpr(18446744073709551615))), body=ImplicitStmt(CallExpr(f=NameExpr("putchar"), arg=NameExpr("c")))), GotoStmt(NameExpr("loop"))]))), ImplicitStmt(CallExpr(f=NameExpr("putchar"), arg=IntExpr(37))), ImplicitStmt(UnaryOpExpr(op=POST_DEC, val=NameExpr("i"))), ImplicitStmt(UnaryOpExpr(op=POST_DEC, val=NameExpr("adx"))), GotoStmt(NameExpr("loop"))]))
