package astprint

TokenKind :: enum {
	NONE,
	ERROR,
	KEYWORD,
	PUNCT,
	OPERATOR,
	NAME,
	INT_LIT,
	STRING_LIT,
}

Token :: struct {
	kind: TokenKind,
	data: string,
}
