package parser

import "core:fmt"
import "core:io"
import "core:strings"

import "src:source"
import "src:tokenizer"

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

error_string :: proc(src: source.Source, err: ParseError, allocator := context.allocator) -> string {
	sb: strings.Builder
	pretty_print_error(strings.to_stream(&sb), src, err)

	return strings.to_string(sb)
}

pretty_print_error :: proc(w: io.Writer, src: source.Source, err: ParseError) {
	GRAY :: "\x1b[90m"
	RESET :: "\x1b[0m"
	RED :: "\x1b[91m"
	ERROR :: RED + "ERROR" + RESET

	switch err in err {
	case nil: return
	case UnexpectedEOFError: fmt.wprintf(w, "%s: unexpected EOF\n", ERROR)
	case WrongTokenError:
		fmt.wprintf(w, "%s: wrong token, expected %w, got %w (%q):\n", ERROR, err.want, err.got.kind, err.got.text)
		source.wprint_segment(w, src, err.got.span)
	case BadTokenError:
		fmt.wprintf(w, "%s: bad token: %w:\n", ERROR, err.kind)
		source.wprint_segment(w, src, err.token.span)
	case BadStringEscapeError:
		fmt.wprintf(w, "%s: bad string escape:\n", ERROR)
		source.wprint_segment(w, src, err.token.span)
	}
}
