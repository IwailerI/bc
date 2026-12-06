package parser

import "core:fmt"
import "core:io"
import "core:strings"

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

error_string :: proc(src: Source, err: ParseError, allocator := context.allocator) -> string {
	sb: strings.Builder
	pretty_print_error(strings.to_stream(&sb), src, err)

	return strings.to_string(sb)
}

pretty_print_error :: proc(w: io.Writer, src: Source, err: ParseError) {
	GRAY :: "\x1b[90m"
	RESET :: "\x1b[0m"
	RED :: "\x1b[91m"
	ERROR :: RED + "ERROR" + RESET

	print_code_segment :: proc(w: io.Writer, src: Source, span: tokenizer.Span, ctx_lines: int = 2) {

		idx_start := find_source_line(src, span.start) or_else -1
		idx_end := find_source_line(src, span.end) or_else -1

		if idx_start == -1 { idx_start = idx_end } else if idx_end == -1 { idx_end = idx_start }
		if idx_start == -1 || idx_end == -1 {
			fmt.wprintf(w, "%s<invalid source offset>%s\n", RED, RESET)
			return
		}

		idx_before := max(idx_start - ctx_lines, 0)
		idx_after := min(idx_end + ctx_lines, len(src.lines) - 1)

		for line_num in idx_before ..= idx_after {
			line := src.lines[line_num]
			fmt.wprintf(w, "%s%3d | %s", GRAY, line_num + 1, RESET)
			if idx_start <= line_num && line_num <= idx_end {
				before := source_line_segment(line, {line.span.start, span.start - 1})
				segment := source_line_segment(line, span)
				after := source_line_segment(line, {span.end, line.span.end})
				fmt.wprintf(w, "%s%s%s%s%s\n", before, RED, segment, RESET, after)
			} else {
				fmt.wprintf(w, "%s\n", line.data)
			}
		}
	}

	switch err in err {
	case nil: return
	case UnexpectedEOFError: fmt.wprintf(w, "%s: unexpected EOF\n", ERROR)
	case WrongTokenError:
		fmt.wprintf(w, "%s: wrong token, expected %w, got %w (%q):\n", ERROR, err.want, err.got.kind, err.got.text)
		print_code_segment(w, src, err.got.span)
	case BadTokenError:
		fmt.wprintf(w, "%s: bad token: %w:\n", ERROR, err.kind)
		print_code_segment(w, src, err.token.span)
	case BadStringEscapeError:
		fmt.wprintf(w, "%s: bad string escape:\n", ERROR)
		print_code_segment(w, src, err.token.span)
	}
}
