printn(n, b) {
    extrn putchar;
    auto a;
    if (a=(n/b)) printn(a, b);
    putchar(((n%b) + '0'));
}
--- AST ---
FuncDef(name=NameExpr("printn"), arg=NameExpr("n"), arg=NameExpr("b"), body=CompoundStmt([ExternDeclStmt([NameExpr("putchar")]), AutoDeclStmt([AutoDecl(name=NameExpr("a"))]), IfStmt(cond=BinOpExpr(op=ASSIGN, lhs=NameExpr("a"), rhs=BinOpExpr(op=DIV, lhs=NameExpr("n"), rhs=NameExpr("b"))), then_stmt=ImplicitStmt(CallExpr(f=NameExpr("printn"), arg=NameExpr("a"), arg=NameExpr("b")))), ImplicitStmt(CallExpr(f=NameExpr("putchar"), arg=BinOpExpr(op=ADD, lhs=BinOpExpr(op=MOD, lhs=NameExpr("n"), rhs=NameExpr("b")), rhs=IntExpr(48))))]))
