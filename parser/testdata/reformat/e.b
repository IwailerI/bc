/* The following program will calculate the constant e-2 to about
   4000 decimal digits, and print it 50 characters to the line in
   groups of 5 characters.  The method is simple output conversion
   of the expansion
     1/2! + 1/3! + ... = .111....
   where the bases of the digits are 2, 3, 4, . . . */

main() {
	extrn putchar, n, v;
	auto i, c, col, a;

	i = col = 0;
	while(i<n)
		v[i++] = 1;
	while(col<2*n) {
		a = n+1 ;
		c = i = 0;
		while (i<n) {
			c =+ v[i] *10;
			v[i++]  = c%a;
			c =/ a--;
		}

		putchar(c+'0');
		if(!(++col%5))
			putchar(col%50?' ': '*n');
	}
	putchar('*n');
	putchar('*n');
}

v[2000];
n 2000;
--- AST ---
FuncDef(name=NameExpr("main"), body=CompoundStmt([ExternDeclStmt([NameExpr("putchar"), NameExpr("n"), NameExpr("v")]), AutoDeclStmt([AutoDecl(name=NameExpr("i")), AutoDecl(name=NameExpr("c")), AutoDecl(name=NameExpr("col")), AutoDecl(name=NameExpr("a"))]), ImplicitStmt(BinOpExpr(op=ASSIGN, lhs=NameExpr("i"), rhs=BinOpExpr(op=ASSIGN, lhs=NameExpr("col"), rhs=IntExpr(0)))), WhileStmt(cond=BinOpExpr(op=LT, lhs=NameExpr("i"), rhs=NameExpr("n")), body=ImplicitStmt(BinOpExpr(op=ASSIGN, lhs=BinOpExpr(op=INDEX, lhs=NameExpr("v"), rhs=UnaryOpExpr(op=POST_INC, val=NameExpr("i"))), rhs=IntExpr(1)))), WhileStmt(cond=BinOpExpr(op=LT, lhs=NameExpr("col"), rhs=BinOpExpr(op=MUL, lhs=IntExpr(2), rhs=NameExpr("n"))), body=CompoundStmt([ImplicitStmt(BinOpExpr(op=ASSIGN, lhs=NameExpr("a"), rhs=BinOpExpr(op=ADD, lhs=NameExpr("n"), rhs=IntExpr(1)))), ImplicitStmt(BinOpExpr(op=ASSIGN, lhs=NameExpr("c"), rhs=BinOpExpr(op=ASSIGN, lhs=NameExpr("i"), rhs=IntExpr(0)))), WhileStmt(cond=BinOpExpr(op=LT, lhs=NameExpr("i"), rhs=NameExpr("n")), body=CompoundStmt([ImplicitStmt(BinOpExpr(op=ASSIGN_ADD, lhs=NameExpr("c"), rhs=BinOpExpr(op=MUL, lhs=BinOpExpr(op=INDEX, lhs=NameExpr("v"), rhs=NameExpr("i")), rhs=IntExpr(10)))), ImplicitStmt(BinOpExpr(op=ASSIGN, lhs=BinOpExpr(op=INDEX, lhs=NameExpr("v"), rhs=UnaryOpExpr(op=POST_INC, val=NameExpr("i"))), rhs=BinOpExpr(op=MOD, lhs=NameExpr("c"), rhs=NameExpr("a")))), ImplicitStmt(BinOpExpr(op=ASSIGN_DIV, lhs=NameExpr("c"), rhs=UnaryOpExpr(op=POST_DEC, val=NameExpr("a"))))])), ImplicitStmt(CallExpr(f=NameExpr("putchar"), arg=BinOpExpr(op=ADD, lhs=NameExpr("c"), rhs=IntExpr(48)))), IfStmt(cond=UnaryOpExpr(op=NOT, val=BinOpExpr(op=MOD, lhs=UnaryOpExpr(op=PRE_INC, val=NameExpr("col")), rhs=IntExpr(5))), then_stmt=ImplicitStmt(CallExpr(f=NameExpr("putchar"), arg=ConditionalExpr(cond=BinOpExpr(op=MOD, lhs=NameExpr("col"), rhs=IntExpr(50)), then_val=IntExpr(32), else_val=IntExpr(10)))))])), ImplicitStmt(CallExpr(f=NameExpr("putchar"), arg=IntExpr(10))), ImplicitStmt(CallExpr(f=NameExpr("putchar"), arg=IntExpr(10)))]))
VarDef(name=NameExpr("v"), size=IntExpr(2000))
VarDef(name=NameExpr("n"), size=nil, val=IntExpr(2000))
