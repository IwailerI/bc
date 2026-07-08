package tokenizer

import "core:fmt"
import "core:strings"

write_token_data :: proc(dst: ^strings.Builder, t: TokenData) -> (n: int) {
	switch t in t {
	case Keyword:
		n += strings.write_string(dst, KEYWORD_STRING[t])
	case Punct:
		n += strings.write_string(dst, PUNCT_STRING[t])
	case IntLit:
		n += strings.write_u64(dst, u64(t))

		switch u64(t) {
		case ~u64(0):
			n += strings.write_string(dst, " /*'*e'*/")
		case '\n':
			n += strings.write_string(dst, " /*'*n'*/")
		case '\t':
			n += strings.write_string(dst, " /*'*t'*/")
		case '*':
			n += strings.write_string(dst, " /*'**'*/")
		case '\'':
			n += strings.write_string(dst, " /*'*''*/")
		case ' ' ..= '~':
			was := strings.builder_len(dst^)
			fmt.sbprintf(dst, " /*'%c'*/", u64(t))
			n += strings.builder_len(dst^) - was
		}

	case OverflownIntLit:
		n += strings.write_string(dst, "<bad int>")
	case Ident:
		n += strings.write_string(dst, string(t))
	case StringLit:
		n += strings.write_byte(dst, '\'')
		for c in t {
			switch c {
			case 0:
				n += strings.write_string(dst, "*0")
			case ~u64(0):
				n += strings.write_string(dst, "*e")
			case '\n':
				n += strings.write_string(dst, "*n")
			case '\t':
				n += strings.write_string(dst, "*t")
			case '*':
				n += strings.write_string(dst, "**")
			case '"':
				n += strings.write_string(dst, "*\"")
			// latin1
			case 1 ..= 0x7f:
				n += strings.write_byte(dst, u8(c))
			case:
				was := strings.builder_len(dst^)
				fmt.sbprintf(dst, "*{0x%016x}", c)
				n += strings.builder_len(dst^) - was
			}
		}
		n += strings.write_byte(dst, '\'')
	}

	return n
}

write_token_stream :: proc(dst: ^strings.Builder, tokens: []Token, format := true) {
	indent := 0

	newline_after := bit_set[Punct]{Punct.SEMI, Punct.CURLY_L, Punct.CURLY_R}

	start_of_line := true
	for t in tokens {
		if (t.data.(Punct) or_else Punct.INVALID) == Punct.CURLY_R {
			indent -= 1
		}

		if start_of_line {
			if format {
				for _ in 0 ..< indent {
					strings.write_byte(dst, '\t')
				}
			}
		} else {
			strings.write_byte(dst, ' ')
		}

		start_of_line = false

		write_token_data(dst, t.data)

		if format && (t.data.(Punct) or_else Punct.INVALID) in newline_after {
			strings.write_byte(dst, '\n')
			start_of_line = true
		}

		if format && (t.data.(Punct) or_else Punct.INVALID) == Punct.CURLY_L {
			indent += 1
		}
	}

	if format && !start_of_line {
		strings.write_byte(dst, '\n')
	}
}
