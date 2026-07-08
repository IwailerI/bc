package tokenizer

Token :: struct {
	data:       TokenData,
	using span: Span,
}

Span :: struct {
	start: int, // inclusive
	end:   int, // exclusive
}

TokenData :: union {
	Keyword,
	Punct,
	IntLit,
	OverflownIntLit,
	Ident,
	StringLit,
}

Ident :: distinct string
IntLit :: distinct u64
OverflownIntLit :: distinct struct{}
StringLit :: distinct []u64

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
	TERNARY,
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
	Punct.INVALID   = "<invalid>",
	Punct.INC       = "++",
	Punct.DEC       = "--",
	Punct.NOT       = "!",
	Punct.OR        = "|",
	Punct.AND       = "&",
	Punct.EQ        = "==",
	Punct.NEQ       = "!=",
	Punct.GT        = ">",
	Punct.LT        = "<",
	Punct.GE        = ">=",
	Punct.LE        = "<=",
	Punct.SHIFT_L   = "<<",
	Punct.SHIFT_R   = ">>",
	Punct.SUB       = "-",
	Punct.ADD       = "+",
	Punct.MUL       = "*",
	Punct.DIV       = "/",
	Punct.MOD       = "%",
	Punct.ASSIGN    = "=",
	Punct.TERNARY   = "?",
	Punct.COLON     = ":",
	Punct.PAREN_L   = "(",
	Punct.PAREN_R   = ")",
	Punct.BRACKET_L = "[",
	Punct.BRACKET_R = "]",
	Punct.CURLY_L   = "{",
	Punct.CURLY_R   = "}",
	Punct.SEMI      = ";",
	Punct.COMMA     = ",",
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
	Keyword.INVALID = "<invalid>",
	Keyword.IF      = "if",
	Keyword.ELSE    = "else",
	Keyword.WHILE   = "while",
	Keyword.SWITCH  = "switch",
	Keyword.CASE    = "case",
	Keyword.GOTO    = "goto",
	Keyword.RETURN  = "return",
	Keyword.EXTRN   = "extrn",
	Keyword.AUTO    = "auto",
}


destroy_tokens :: proc(buf: []Token) {
	for t in buf {
		switch v in t.data {
		case Ident:
			delete(string(v))
		case StringLit:
			delete(([]u64)(v))
		case Keyword:
		case Punct:
		case IntLit:
		case OverflownIntLit:
		}
	}
}
