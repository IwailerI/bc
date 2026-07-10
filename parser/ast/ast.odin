package ast

import "../tokenizer"

Node :: struct {
	span:          tokenizer.Span,
	concrete_node: AnyNode,
}

AnyNode :: union {
	^VarDef,
	^FuncDef,
	^BadExpr,
	^NameExpr,
	^IntExpr,
	^StringExpr,
	^ParensExpr,
	^CallExpr,
	^ConditionalExpr,
	^BinOpExpr,
	^UnaryOpExpr,
	^CompoundStmt,
	^IfStmt,
	^SwitchStmt,
	^GotoStmt,
	^ReturnStmt,
	^ImplicitStmt,
	^LabelStmt,
	^AutoDeclStmt,
	^ExternDeclStmt,
	^Case,
}

Expr :: struct {
	using node:    Node,
	concrete_expr: AnyExpr,
}

AnyExpr :: union {
	^BadExpr,
	^NameExpr,
	^IntExpr,
	^StringExpr,
	^ParensExpr,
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

ParensExpr :: struct {
	using expr: Expr,
	inner:      ^Expr,
}

CallExpr :: struct {
	using expr: ^Expr,
	f:          ^Expr,
	args:       []^Expr,
}

ConditionalExpr :: struct {
	using expr: ^Expr,
	cond:       ^Expr,
	then_val:   ^Expr,
	else_val:   ^Expr,
}

BinOpExpr :: struct {
	using expr: ^Expr,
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
}

UnaryOpExpr :: struct {
	using expr: ^Expr,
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

AnyStmt :: union {
	^CompoundStmt,
	^IfStmt,
	^SwitchStmt,
	^GotoStmt,
	^ReturnStmt,
	^ImplicitStmt,
	^LabelStmt,
	^AutoDeclStmt,
	^ExternDeclStmt,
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
	val:        ^Expr,
	body:       ^Stmt,
}

GotoStmt :: struct {
	using stmt: Stmt,
	label:      string,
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
	label:      string,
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

AnyDef :: union {
	^VarDef,
	^FuncDef,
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
