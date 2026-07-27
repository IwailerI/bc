package parser

import "core:fmt"
import "core:io"
import "core:strings"

import "tokenizer"

ParseError :: union {
	UnexpectedEOFError,
	WrongTokenError,
	BadTokenError,
	BadStringEscapeError,
}

UnexpectedEOFError :: struct {}

WrongTokenError :: struct {
	got:  tokenizer.Token,
	want: bit_set[tokenizer.Kind],
}

BadTokenError :: struct {
	token: tokenizer.Token,
	kind:  BadTokenKind,
}

BadTokenKind :: enum {
	BAD_IDENTIFIER,
	BAD_INT,
	INT_OVERFLOW,
	BAD_CHAR_LITERAL,
	BAD_STRING_LITERAL,
}

BadStringEscapeError :: struct {
	token: tokenizer.Token,
	span:  tokenizer.Span,
}

pretty_print_error :: proc(w: io.Writer, src: string, err: ParseError) {
	last_nth_byte :: proc(s: string, c: byte, n: int) -> int {
		s := s

		ensure(n >= 1)

		idx: int
		for _ in 0 ..< n {
			idx = strings.last_index_byte(s[:idx], c)
			if idx == -1 {
				return -1
			}
		}

		return idx
	}

	get_context_lines :: proc(s: string, span: tokenizer.Span, n: int) {

	}

	print_code_segment :: proc(w: io.Writer, s: string, span: tokenizer.Span) {
		start := clamp(span.start, 0, len(s))
		end := clamp(span.end, start, len(s))

		prev_line := max(strings.last_index_byte(s[:start], '\n'), 0)
		prev_line = max(strings.last_index_byte(s[:prev_line], '\n'), 0)

		next_line := byte_index_starting(s, '\n', end)
		if next_line == -1 {
			next_line = len(s)
		}
		next_line := byte_index_starting(s, '\n', end)
		if next_line == -1 {
			next_line = len(s)
		}
	}

	switch err in err {
	case nil: return
	case UnexpectedEOFError: fmt.wprintf(w, "unexpected EOF\n")
	case WrongTokenError: fmt.wprintfln(w, "")
	case BadTokenError:
	case BadStringEscapeError:
	}
}
