package astprint

TokenKind :: enum {
	NONE,
	ERROR,
	KEYWORD,
	PUNCT,
	NAME,
	INT_LIT,
	STRING_LIT,
}

Token :: struct {
	kind: TokenKind,
	data: string,
}
