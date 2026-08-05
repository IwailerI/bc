package ast

import "../tokenizer"

EOF :: ~u64(0)

Node :: struct {
	span:          tokenizer.Span,
	concrete_node: AnyNode,
}

AnyNode :: union #shared_nil {
	^BadDef,
	^VarDef,
	^FuncDef,
	^BadExpr,
	^NameExpr,
	^IntExpr,
	^StringExpr,
	^CallExpr,
	^ConditionalExpr,
	^BinOpExpr,
	^UnaryOpExpr,
	^BadStmt,
	^CompoundStmt,
	^IfStmt,
	^WhileStmt,
	^SwitchStmt,
	^GotoStmt,
	^ReturnStmt,
	^ImplicitStmt,
	^LabelStmt,
	^AutoDeclStmt,
	^ExternDeclStmt,
	^AutoDecl,
	^Case,
}

Expr :: struct {
	using node:    Node,
	concrete_expr: AnyExpr,
	state:         bit_set[ExprState],
}

ExprState :: enum {
	LVALUE,
}

AnyExpr :: union #shared_nil {
	^BadExpr,
	^NameExpr,
	^IntExpr,
	^StringExpr,
	^CallExpr,
	^ConditionalExpr,
	^BinOpExpr,
	^UnaryOpExpr,
}

BadExpr :: struct {
	using expr: Expr,
}

NameExpr :: struct {
	using expr: Expr,
	name:       string,
}

IntExpr :: struct {
	using expr: Expr,
	value:      u64,
}

StringExpr :: struct {
	using expr: Expr,
	data:       []u64,
}

CallExpr :: struct {
	using expr: Expr,
	f:          ^Expr,
	args:       []^Expr,
}

ConditionalExpr :: struct {
	using expr: Expr,
	cond:       ^Expr,
	then_val:   ^Expr,
	else_val:   ^Expr,
}

BinOpExpr :: struct {
	using expr: Expr,
	lhs:        ^Expr,
	rhs:        ^Expr,
	op:         BinOp,
}

BinOp :: enum {
	INDEX,
	MUL,
	DIV,
	MOD,
	ADD,
	SUB,
	SHIFT_L,
	SHIFT_R,
	LT,
	LE,
	GT,
	GE,
	EQ,
	NEQ,
	AND,
	OR,
	ASSIGN,
	ASSIGN_MUL,
	ASSIGN_DIV,
	ASSIGN_MOD,
	ASSIGN_ADD,
	ASSIGN_SUB,
	ASSIGN_SHIFT_L,
	ASSIGN_SHIFT_R,
	ASSIGN_LT,
	ASSIGN_LE,
	ASSIGN_GT,
	ASSIGN_GE,
	ASSIGN_EQ,
	ASSIGN_NEQ,
	ASSIGN_AND,
	ASSIGN_OR,
}

UnaryOpExpr :: struct {
	using expr: Expr,
	val:        ^Expr,
	op:         UnaryOp,
}

UnaryOp :: enum {
	NEG,
	NOT,
	PRE_INC,
	PRE_DEC,
	POST_INC,
	POST_DEC,
	DEREF,
	REF,
}

Stmt :: struct {
	using node:    Node,
	concrete_stmt: AnyStmt,
}

AnyStmt :: union #shared_nil {
	^BadStmt,
	^CompoundStmt,
	^IfStmt,
	^WhileStmt,
	^SwitchStmt,
	^GotoStmt,
	^ReturnStmt,
	^ImplicitStmt,
	^LabelStmt,
	^AutoDeclStmt,
	^ExternDeclStmt,
}

BadStmt :: struct {
	using stmt: Stmt,
}

CompoundStmt :: struct {
	using stmt: Stmt,
	body:       []^Stmt,
}

IfStmt :: struct {
	using stmt: Stmt,
	cond:       ^Expr,
	then_stmt:  ^Stmt,
	else_stmt:  ^Stmt, // may be nil
}

WhileStmt :: struct {
	using stmt: Stmt,
	cond:       ^Expr,
	body:       ^Stmt,
}

SwitchStmt :: struct {
	using stmt: Stmt,
	val:        ^Expr,
	cases:      []^Case,
}

Case :: struct {
	using node: Node,
	val:        ^IntExpr,
	body:       ^Stmt,
}

GotoStmt :: struct {
	using stmt: Stmt,
	label:      ^NameExpr,
}

ReturnStmt :: struct {
	using stmt: Stmt,
	val:        ^Expr,
}

ImplicitStmt :: struct {
	using stmt: Stmt,
	val:        ^Expr,
}

LabelStmt :: struct {
	using stmt: Stmt,
	label:      ^NameExpr,
}

AutoDeclStmt :: struct {
	using stmt: Stmt,
	decls:      []^AutoDecl,
}

AutoDecl :: struct {
	using node: Node,
	name:       ^NameExpr,
	size:       ^IntExpr, // may be nil
}

ExternDeclStmt :: struct {
	using stmt: Stmt,
	decls:      []^NameExpr,
}

IVal :: union {
	^IntExpr,
	^NameExpr,
}

Def :: struct {
	using node:   Node,
	concrete_def: AnyDef,
}

AnyDef :: union #shared_nil {
	^BadDef,
	^VarDef,
	^FuncDef,
}

BadDef :: struct {
	using def: Def,
}

VarDef :: struct {
	using def: Def,
	name:      ^NameExpr,
	size:      ^IntExpr, // may be nil
	vals:      []IVal,
}

FuncDef :: struct {
	using def: Def,
	name:      ^NameExpr,
	args:      []^NameExpr,
	body:      ^Stmt,
}
