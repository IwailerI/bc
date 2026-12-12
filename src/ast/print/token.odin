package print

TokenKind :: enum {
	NONE,
	KEYWORD,
	PUNCT,
	NAME,
	ERROR,
	INT_LIT,
	STRING_LIT,
}

Token :: struct {
	kind: TokenKind,
	data: string,
}
