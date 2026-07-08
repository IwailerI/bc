#+feature dynamic-literals

package tokenizer

import "core:fmt"
import "core:math"
import "core:strings"
@(private)
ONE_CHAR_MAP := [?]Punct {
	'|'  = Punct.OR,
	'&'  = Punct.AND,
	'*'  = Punct.MUL,
	'%'  = Punct.MOD,
	'?'  = Punct.TERNARY,
	':'  = Punct.COLON,
	'('  = Punct.PAREN_L,
	')'  = Punct.PAREN_R,
	'['  = Punct.BRACKET_L,
	']'  = Punct.BRACKET_R,
	'{'  = Punct.CURLY_L,
	'}'  = Punct.CURLY_R,
	';'  = Punct.SEMI,
	','  = Punct.COMMA,
	0xff = Punct.INVALID,
}


@(private)
CHAR_ESCAPE := [?]u64 {
	'0'  = 0,
	'e'  = ~u64(0), // -1
	'('  = '{',
	')'  = '}',
	't'  = '\t',
	'*'  = '*',
	'\'' = '\'',
	'"'  = '"',
	'n'  = '\n',
	0xff = 0,
}

@(private)
get_escape :: proc(b: byte) -> (u64, bool) {
	res := CHAR_ESCAPE[b]
	return res, b == '0' || res != 0
}


@(private)
KEYWORD_MAP := map[string]Keyword {
	"if"     = Keyword.IF,
	"else"   = Keyword.ELSE,
	"while"  = Keyword.WHILE,
	"switch" = Keyword.SWITCH,
	"case"   = Keyword.CASE,
	"goto"   = Keyword.GOTO,
	"return" = Keyword.RETURN,
	"extrn"  = Keyword.EXTRN,
	"auto"   = Keyword.AUTO,
}

// tokenize tokenizes src, appending resulting tokens to dst.
// If invalid token is encountered, tokenisation is stopped.
// Returns number of bytes successfully tokenized.
// Caller is responsible for all strings allocated inside tokens.
tokenize :: proc(src: string, dst: ^[dynamic]Token) -> (n: int) {
	src := src
	starting_size := len(src)

	loop: for len(src) > 0 {
		if is_whitespace(src[0]) {
			src = src[1:]
			continue
		}

		idx := starting_size - len(src)

		if x := ONE_CHAR_MAP[src[0]]; x != Punct.INVALID {
			append(dst, Token{data = x, span = {idx, idx + 1}})
			src = src[1:]
			continue
		}

		eof := len(src) == 1

		switch src[0] {
		case '+':
			if !eof && src[1] == '+' {
				append(dst, Token{data = Punct.INC, span = {idx, idx + 2}})
				src = src[2:]
			} else {
				append(dst, Token{data = Punct.ADD, span = {idx, idx + 1}})
				src = src[1:]
			}
		case '-':
			if !eof && src[1] == '-' {
				append(dst, Token{data = Punct.DEC, span = {idx, idx + 2}})
				src = src[2:]
			} else {
				append(dst, Token{data = Punct.SUB, span = {idx, idx + 1}})
				src = src[1:]
			}
		case '!':
			if !eof && src[1] == '=' {
				append(dst, Token{data = Punct.NEQ, span = {idx, idx + 2}})
				src = src[2:]
			} else {
				append(dst, Token{data = Punct.NOT, span = {idx, idx + 1}})
				src = src[1:]
			}
		case '=':
			if !eof && src[1] == '=' {
				append(dst, Token{data = Punct.EQ, span = {idx, idx + 2}})
				src = src[2:]
			} else {
				append(dst, Token{data = Punct.ASSIGN, span = {idx, idx + 1}})
				src = src[1:]
			}
		case '>':
			switch {
			case !eof && src[1] == '>':
				append(dst, Token{data = Punct.SHIFT_R, span = {idx, idx + 2}})
				src = src[2:]
			case !eof && src[1] == '=':
				append(dst, Token{data = Punct.GE, span = {idx, idx + 2}})
				src = src[2:]
			case:
				append(dst, Token{data = Punct.GT, span = {idx, idx + 1}})
				src = src[1:]
			}
		case '<':
			switch {
			case !eof && src[1] == '<':
				append(dst, Token{data = Punct.SHIFT_L, span = {idx, idx + 2}})
				src = src[2:]
			case !eof && src[1] == '=':
				append(dst, Token{data = Punct.LE, span = {idx, idx + 2}})
				src = src[2:]
			case:
				append(dst, Token{data = Punct.LT, span = {idx, idx + 1}})
				src = src[1:]
			}
		case '/':
			if !eof && src[1] == '*' {
				// comment
				i := index_2char(src[2:], {'*', '/'})
				if i == -1 {
					// unterminated comment
					break loop
				}

				src = src[i + 4:]
			} else {
				append(dst, Token{data = Punct.DIV, span = {idx, idx + 1}})
				src = src[1:]
			}
		case '\'':
			// char literal
			switch {
			case len(src) >= 4 && src[1] == '*' && src[3] == '\'':
				if res, valid := get_escape(src[2]); valid {
					append(dst, Token{data = IntLit(res), span = Span{idx, idx + 4}})
					src = src[4:]
				} else {
					break loop
				}

			case len(src) >= 3 && src[1] != '*' && src[2] == '\'':
				// fuck it, anything is valid, for example ''' or '<newline>'
				append(dst, Token{data = IntLit(src[1]), span = {idx, idx + 3}})
				src = src[3:]

			case:
				break loop
			}

		case '"':
			buf: [dynamic]u64

			consumed := false
			defer if !consumed do delete(buf)

			// string literal
			for i := 1; i < len(src); i += 1 {
				switch src[i] {
				case '*':
					if i == len(src) - 1 {
						break loop
					}
					r, valid := get_escape(src[+1])
					if !valid {
						break loop
					}
					append(&buf, r)

					i += 1 // skip 2 chars
				case '"':
					// string terminated
					append(dst, Token{data = StringLit(buf[:]), span = {idx, idx + i + 1}})
					consumed = true
					src = src[i + 1:]
					continue loop
				case:
					append(&buf, u64(src[i]))
				}
			}

			// unterminated string literal
			break loop

		case '0' ..= '9':
			// number literal
			end: int
			for end = 1; end < len(src) && is_digit(src[end]); end += 1 {}

			res: u64 = 0
			base: int = 8 if src[0] == '0' else 10

			for i in 0 ..< end {
				r := u128(res) * u128(base) + u128(src[i] - '0')
				res = u64(r)

				MAX_U64 := u128(~u64(0))
				if r > MAX_U64 {
					append(dst, Token{data = OverflownIntLit{}, span = {idx, idx + end}})
					src = src[end:]
					continue loop
				}
			}

			append(dst, Token{data = IntLit(res), span = {idx, idx + end}})
			src = src[end:]

		case 'a' ..= 'z', 'A' ..= 'Z', '_':
			end: int
			for end = 1; end < len(src) && is_alpha(src[end]) || is_digit(src[end]); end += 1 {}

			if kw, ok := KEYWORD_MAP[src[:end]]; ok {
				// keyword
				append(dst, Token{data = kw, span = {idx, idx + end}})
				src = src[end:]
			} else {
				// identifier
				s := strings.clone(src[:end])
				append(dst, Token{data = Ident(s), span = {idx, idx + end}})
				src = src[end:]
			}

		case:
			break loop
		}
	}

	return starting_size - len(src)
}


@(private)
is_alpha :: proc(r: byte) -> bool {
	// Note: backspace not supported.
	switch r {
	case 'a' ..= 'z', 'A' ..= 'Z', '_':
		return true
	case:
		return false
	}
	return ('a' <= r && r <= 'z') || ('A' <= r && r <= 'Z') || r == '_'
}

@(private)
is_digit :: proc(r: byte) -> bool {
	switch r {
	case '0' ..= '9':
		return true
	case:
		return false
	}
}

@(private)
is_whitespace :: proc(r: byte) -> bool {
	switch r {
	case '\t', '\n', '\v', '\f', '\r', ' ':
		return true
	case:
		return false
	}
}


// index_2char is finds first occurrence of 2-byte string in haystack or -1 if not found.
@(private)
index_2char :: proc(haystack: string, needle: [2]u8) -> int {
	if len(haystack) < 2 do return -1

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

@(private)
int_append_digit :: proc(dst: ^u64, d: u8, base: int) -> bool {
	res := u128(dst^) * u128(base) + u128(d)
	dst^ = u64(res)

	MAX_U64 := u128(~u64(0))
	return res <= MAX_U64
}
