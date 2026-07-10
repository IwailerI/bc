package ast

import "../span"

Name :: string

Expression :: union {
	NameExpr,
	IntLit,
	OverflownInt,
	StringLit,
	Parens,
	FunctionCall,
	Conditional,
	BinOpExpr,
	UnaryOpExpr,
}

NameExpr :: struct {
	using span: span.Span,
	name:       Name,
}
IntLit :: distinct u64
OverflownInt :: struct {}
StringLit :: distinct []u64
Parens :: distinct ^Expression

FunctionCall :: struct {
	f:    ^Expression,
	args: []^Expression,
}

Conditional :: struct {
	cond:      ^Expression,
	true_val:  ^Expression,
	false_val: ^Expression,
}

BinOpExpr :: struct {
	lhs: ^Expression,
	rhs: ^Expression,
	op:  BinOp,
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
	val: ^Expression,
	op:  UnaryOp,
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

Statement :: span.WithSpan(StatementData)

StatementData :: union {
	Compound,
	If,
	Switch,
	Goto,
	Return,
	ExprStatement,
	Label,
	[]AutoDecl,
	[]ExternDecl,
}

Compound :: distinct []^Statement

If :: struct {
	cond:         ^Expression,
	true_branch:  ^Statement,
	false_branch: ^Statement,
}

While :: struct {
	cond: ^Expression,
	stmt: ^Statement,
}

Switch :: struct {
	expr:  ^Expression,
	cases: []SwitchCase,
}

SwitchCase :: struct {
	expr: ^Expression,
	stmt: ^Statement,
}

Goto :: distinct Name
Return :: distinct ^Expression
ExprStatement :: distinct ^Expression
Label :: distinct Name

AutoDecl :: struct {
	name: span.WithSpan(Name),
	size: Maybe(span.WithSpan(u64)),
}

ExternDecl :: distinct Name

DeclType :: enum {
	AUTO,
	EXTERN,
}

IVal :: union {
	u64,
	Name,
}

Definition :: span.WithSpan(union {
		VarDef,
		FunctionDef,
	})

VarDef :: struct {
	name: span.WithSpan(Name),
	size: span.WithSpan(u64),
	vals: []span.WithSpan(IVal),
}

FunctionDef :: struct {
	name: span.WithSpan(Name),
	args: []span.WithSpan(Name),
	body: ^Statement,
}
