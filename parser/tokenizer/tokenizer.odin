package tokenizer

import "../span"

Token :: span.WithSpan(TokenData)

TokenData :: union {
	Keyword,
	Punct,
	IntLit,
	OverflownIntLit,
	Ident,
	StringLit,
}

Ident :: string
IntLit :: u64
OverflownIntLit :: struct {}
StringLit :: []u64

Punct :: enum {
	INVALID = 0,
	INC,
	DEC,
	NOT,
	OR,
	AND,
	EQ,
	NEQ,
	GT,
	LT,
	GE,
	LE,
	SHIFT_L,
	SHIFT_R,
	SUB,
	ADD,
	MUL,
	DIV,
	MOD,
	ASSIGN,
	CONDITIONAL,
	COLON,
	PAREN_L,
	PAREN_R,
	BRACKET_L,
	BRACKET_R,
	CURLY_L,
	CURLY_R,
	SEMI,
	COMMA,
}

PUNCT_STRING := [Punct]string {
	.INVALID     = "<invalid>",
	.INC         = "++",
	.DEC         = "--",
	.NOT         = "!",
	.OR          = "|",
	.AND         = "&",
	.EQ          = "==",
	.NEQ         = "!=",
	.GT          = ">",
	.LT          = "<",
	.GE          = ">=",
	.LE          = "<=",
	.SHIFT_L     = "<<",
	.SHIFT_R     = ">>",
	.SUB         = "-",
	.ADD         = "+",
	.MUL         = "*",
	.DIV         = "/",
	.MOD         = "%",
	.ASSIGN      = "=",
	.CONDITIONAL = "?",
	.COLON       = ":",
	.PAREN_L     = "(",
	.PAREN_R     = ")",
	.BRACKET_L   = "[",
	.BRACKET_R   = "]",
	.CURLY_L     = "{",
	.CURLY_R     = "}",
	.SEMI        = ";",
	.COMMA       = ",",
}

Keyword :: enum {
	INVALID = 0,
	IF,
	ELSE,
	WHILE,
	SWITCH,
	CASE,
	GOTO,
	RETURN,
	EXTRN,
	AUTO,
}

KEYWORD_STRING := [Keyword]string {
	.INVALID = "<invalid>",
	.IF      = "if",
	.ELSE    = "else",
	.WHILE   = "while",
	.SWITCH  = "switch",
	.CASE    = "case",
	.GOTO    = "goto",
	.RETURN  = "return",
	.EXTRN   = "extrn",
	.AUTO    = "auto",
}

destroy_tokens :: proc(buf: []Token) {
	for t in buf {
		switch v in t.data {
		case Ident: delete(string(v))
		case StringLit: delete(([]u64)(v))
		case Keyword:
		case Punct:
		case IntLit:
		case OverflownIntLit:
		}
	}
}
