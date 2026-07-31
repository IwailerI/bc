#+feature dynamic-literals

package tokenizer

@(private)
CHAR_MAP1 := [256]Kind {
	'|' = .OR,
	'&' = .AND,
	'*' = .MUL,
	'%' = .MOD,
	'?' = .CONDITIONAL,
	':' = .COLON,
	'(' = .PAREN_L,
	')' = .PAREN_R,
	'[' = .BRACKET_L,
	']' = .BRACKET_R,
	'{' = .CURLY_L,
	'}' = .CURLY_R,
	';' = .SEMI,
	',' = .COMMA,
	'!' = .NOT,
	'>' = .GT,
	'<' = .LT,
	'-' = .SUB,
	'+' = .ADD,
	'/' = .DIV,
	'=' = .ASSIGN,
}

@(private)
CHAR_MAP2 := map[[2]byte]Kind {
	"++" = .INC,
	"--" = .DEC,
	"==" = .EQ,
	"!=" = .NEQ,
	">=" = .GE,
	"<=" = .LE,
	"<<" = .SHIFT_L,
	">>" = .SHIFT_R,
	"=|" = .ASSIGN_OR,
	"=&" = .ASSIGN_AND,
	"=<" = .ASSIGN_LT,
	"=>" = .ASSIGN_GT,
	"=+" = .ASSIGN_ADD,
	"=-" = .ASSIGN_SUB,
	"=%" = .ASSIGN_MOD,
	"=*" = .ASSIGN_MUL,
	"=/" = .ASSIGN_DIV,
}

@(private)
CHAR_MAP3 := map[[3]byte]Kind {
	"===" = .ASSIGN_EQ,
	"=!=" = .ASSIGN_NEQ,
	"=<=" = .ASSIGN_LE,
	"=>=" = .ASSIGN_GE,
	"=<<" = .ASSIGN_SHIFT_L,
	"=>>" = .ASSIGN_SHIFT_R,
}

@(private)
KEYWORD_MAP := map[string]Kind {
	"if"     = .IF,
	"else"   = .ELSE,
	"while"  = .WHILE,
	"switch" = .SWITCH,
	"case"   = .CASE,
	"goto"   = .GOTO,
	"return" = .RETURN,
	"extrn"  = .EXTRN,
	"auto"   = .AUTO,
}

Iterator :: struct {
	src:    string, // will be re-sliced
	offset: int, // only used for span reporting
}

parse_single_token :: proc(s: string) -> (token: Token, ok: bool) {
	it := Iterator {
		src = s,
	}
	token = iterate(&it) or_return
	return token, it.src == ""
}

iterate :: proc(it: ^Iterator) -> (token: Token, ok: bool) {
	// trim whitespace
	for len(it.src) > 0 && is_whitespace(it.src[0]) {
		take_token(it, .INVALID, 1)
	}

	if len(it.src) >= 3 {
		arr := [3]u8{it.src[0], it.src[1], it.src[2]}
		if k, ok := CHAR_MAP3[arr]; ok {
			return take_token(it, k, 3), true
		}
	}

	if len(it.src) >= 2 {
		if it.src[:2] == "/*" {
			i := index_2char(it.src, "*/")
			if i == -1 {
				i = len(it.src)
			} else {
				i += len("*/")
			}

			return take_token(it, .COMMENT, i), true
		}

		arr := [2]u8{it.src[0], it.src[1]}
		if k, ok := CHAR_MAP2[arr]; ok {
			return take_token(it, k, 2), true
		}
	}

	if len(it.src) == 0 {
		return {}, false
	}

	if k := CHAR_MAP1[it.src[0]]; k != .INVALID {
		return take_token(it, k, 1), true
	}

	switch it.src[0] {
	case '\'': // char literal
			switch {
			case len(it.src) >= 4 && it.src[1] == '*' && it.src[3] == '\'': return take_token(it, .CHAR_LIT, 4), true

			// fuck it, anything is valid, for example ''' or '<newline>'
			case len(it.src) >= 3 && it.src[1] != '*' && it.src[2] == '\'': return take_token(it, .CHAR_LIT, 3), true
			}

	case '"':
		// string literal
		end: int
		for end = 1; end < len(it.src) && it.src[end] != '"'; end += 1 {
			if it.src[end] == '*' {
				end += 1 // skip 2 bytes
			}
		}

		if end < len(it.src) && it.src[end] == '"' {
			end += 1
		}

		return take_token(it, .STRING_LIT, end), true

	case '0' ..= '9':
		// number literal
		size: int
		for size = 1; size < len(it.src) && is_digit(it.src[size]); size += 1 {  }
		return take_token(it, .INT_LIT, size), true

	case 'a' ..= 'z', 'A' ..= 'Z', '_':
		size: int
		for size = 1; size < len(it.src) && (is_alpha(it.src[size]) || is_digit(it.src[size])); size += 1 {  }
		kind := KEYWORD_MAP[it.src[:size]] or_else .IDENT
		return take_token(it, kind, size), true
	}

	return take_token(it, .INVALID, 1), true
}

@(private)
take_token :: proc(it: ^Iterator, kind: Kind, size: int) -> Token {
	token := Token {
		kind = kind,
		span = {it.offset, it.offset + size},
		text = it.src[:size],
	}
	it.src = it.src[size:]
	it.offset += size
	return token
}

@(private)
is_alpha :: proc(r: byte) -> bool {
	// Note: backspace not supported.
	switch r {
	case 'a' ..= 'z', 'A' ..= 'Z', '_': return true
	case: return false
	}
	return ('a' <= r && r <= 'z') || ('A' <= r && r <= 'Z') || r == '_'
}

@(private)
is_digit :: proc(r: byte) -> bool {
	switch r {
	case '0' ..= '9': return true
	case: return false
	}
}

@(private)
is_whitespace :: proc(r: byte) -> bool {
	switch r {
	case '\t', '\n', '\v', '\f', '\r', ' ': return true
	case: return false
	}
}

// index_2char is finds first occurrence of 2-byte string in haystack or -1 if not found.
@(private)
index_2char :: proc(haystack: string, needle: [2]u8) -> int {
	if len(haystack) < 2 { return -1 }

	target := u16(needle[0]) << 8 | u16(needle[1])

	buf := u16(haystack[0]) << 8 | u16(haystack[1])

	if buf == target {
		return 0
	}

	for i in 2 ..< len(haystack) {
		buf = buf << 8 | u16(haystack[i])
		if buf == target {
			return i - 1
		}
	}

	return -1
}
