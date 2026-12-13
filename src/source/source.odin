package source

import "core:fmt"
import "core:io"
import "core:slice"
import "core:strings"

import "src:tokenizer"

Span :: tokenizer.Span

Source :: struct {
	lines: []SourceLine,
}

SourceLine :: struct {
	data: string,
	span: Span,
}

make_source :: proc(src: string) -> Source {
	n := strings.count(src, "\n")

	source_line_iter :: proc(s: string, offset: ^int) -> (SourceLine, bool) {
		if offset^ >= len(s) {
			return {}, false
		}

		idx := strings.index_byte(s[offset^:], '\n')
		if idx == -1 {
			start := offset^
			end := max(len(strings.trim_right_space(s)), start)
			offset^ = len(s)
			return {data = s[start:end], span = {start, end}}, start != end
		}

		idx += offset^
		start := offset^
		end := max(len(strings.trim_right_space(s[:idx])), start)
		offset^ = idx + 1
		return {data = s[start:end], span = {start, end}}, true
	}

	lines := make([dynamic]SourceLine, 0, n + 1)

	it := 0
	for line in source_line_iter(src, &it) {
		append(&lines, line)
	}

	return Source{lines = lines[:]}

}

destroy_source :: proc(src: Source) {
	delete(src.lines)
}

find_source_line :: proc(src: Source, pos: int) -> (line: int, ok: bool) {
	switch {
	case pos < 0, len(src.lines) == 0, pos > slice.last(src.lines).span.end: return {}, false
	case pos == slice.last(src.lines).span.end: return len(src.lines) - 1, true
	}

	l := 0
	r := len(src.lines)

	loop: for r - l > 1 {
		c := (l + r) / 2
		span := src.lines[c].span

		switch pos {
		case span.start ..< span.end:
			l = c
			r = c + 1
			break loop
		case 0 ..< span.start: r = c
		case: l = c + 1
		}
	}

	ensure(l + 1 == r)

	return l, true
}

source_line_segment :: proc(line: SourceLine, segment: Span) -> string {
	start := clamp(segment.start - line.span.start, 0, len(line.data))
	end := clamp(segment.end - line.span.start, start, len(line.data))
	return line.data[start:end]
}

wprint_segment :: proc(w: io.Writer, src: Source, span: Span, ctx_lines: int = 2, color := true) {
	ANSII_GRAY :: "\x1b[90m"
	ANSII_RESET :: "\x1b[0m"
	ANSII_RED :: "\x1b[91m"
	ANSII_ERROR :: ANSII_RED + "ERROR" + ANSII_RESET

	GRAY := ANSII_GRAY if color else ""
	RESET := ANSII_RESET if color else ""
	RED := ANSII_RED if color else ""
	ERROR := ANSII_ERROR if color else "ERROR"

	idx_start := find_source_line(src, span.start) or_else -1
	idx_end := find_source_line(src, span.end) or_else -1

	if idx_start == -1 {
		idx_start = idx_end
	} else if idx_end == -1 {
		idx_end = idx_start
	}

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
			before := source_line_segment(line, {line.span.start, span.start - 0})
			segment := source_line_segment(line, span)
			after := source_line_segment(line, {span.end, line.span.end})
			fmt.wprintf(w, "%s%s%s%s%s\n", before, RED, segment, RESET, after)
		} else {
			fmt.wprintf(w, "%s\n", line.data)
		}
	}
}
