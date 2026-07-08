package tokenizer

import "core:fmt"
import "core:strings"

write_token_data :: proc(dst: ^strings.Builder, t: TokenData) -> (n: int) {
	switch t in t {
	case Keyword: n += strings.write_string(dst, KEYWORD_STRING[t])
	case Punct: n += strings.write_string(dst, PUNCT_STRING[t])
	case IntLit:
		n += strings.write_u64(dst, u64(t))

		switch u64(t) {
		case ~u64(0): n += strings.write_string(dst, " /*'*e'*/")
		case '\n': n += strings.write_string(dst, " /*'*n'*/")
		case '\t': n += strings.write_string(dst, " /*'*t'*/")
		case '*': n += strings.write_string(dst, " /*'**'*/")
		case '\'': n += strings.write_string(dst, " /*'*''*/")
		case ' ' ..= '~':
			was := strings.builder_len(dst^)
			fmt.sbprintf(dst, " /*'%c'*/", u64(t))
			n += strings.builder_len(dst^) - was
		}

	case OverflownIntLit: n += strings.write_string(dst, "<bad int>")
	case Ident: n += strings.write_string(dst, string(t))
	case StringLit:
		n += strings.write_byte(dst, '"')
		for c in t {
			n += write_string_escaped(dst, c)
		}
		n += strings.write_byte(dst, '"')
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

@(private)
write_string_escaped :: proc(dst: ^strings.Builder, c: u64) -> int {
	switch c {
	case 0: return strings.write_string(dst, "*0")
	case ~u64(0): return strings.write_string(dst, "*e")
	case '\n': return strings.write_string(dst, "*n")
	case '\t': return strings.write_string(dst, "*t")
	case '*': return strings.write_string(dst, "**")
	case '"': return strings.write_string(dst, "*\"")
	// latin1
	case 1 ..= 0x7f: return strings.write_byte(dst, u8(c))
	case:
		was := strings.builder_len(dst^)
		fmt.sbprintf(dst, "*{0x%016x}", c)
		return strings.builder_len(dst^) - was
	}
}

// token_string writes user-friendly token value. May be lossy.
write_token_string :: proc(dst: ^strings.Builder, t: TokenData) -> string {
	switch t in t {
	case Keyword: return fmt.sbprintf(dst, "keyword '%s'", KEYWORD_STRING[t])
	case Punct: return fmt.sbprintf(dst, "punct '%s'", PUNCT_STRING[t])
	case Ident: return fmt.sbprintf(dst, "identifier '%s'", t)
	case IntLit: return fmt.sbprintf(dst, "integer '%d'", t)
	case OverflownIntLit:
		strings.write_string(dst, "integer")
		return strings.to_string(dst^)
	case StringLit:
		N :: 20
		if len(t) < N {
			// write full string
			strings.write_byte(dst, '"')
			for c in t {
				write_string_escaped(dst, c)
			}
			strings.write_byte(dst, '"')
		} else {

			strings.write_byte(dst, '"')
			for c in t[:N] {
				write_string_escaped(dst, c)
			}
			fmt.sbprintf(dst, "... +%d\"", len(t) - N)
		}

		return strings.to_string(dst^)
	case: return fmt.sbprintf(dst, "%w", t)
	}

}
