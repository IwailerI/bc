myvar;
my_other_var[100];

/* this is my array */
array 1, 2, 3, 4, 5, 6;

--- AST ---
VarDef(name=NameExpr("myvar"), size=nil)
VarDef(name=NameExpr("my_other_var"), size=IntExpr(100))
VarDef(name=NameExpr("array"), size=nil, val=IntExpr(1), val=IntExpr(2), val=IntExpr(3), val=IntExpr(4), val=IntExpr(5), val=IntExpr(6))
