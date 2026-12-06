package parser

import "core:slice"
import "core:strings"

import "src:tokenizer"

Source :: struct {
	lines: []SourceLine,
}

SourceLine :: struct {
	data: string,
	span: tokenizer.Span,
}

make_source :: proc(src: string) -> Source {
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

	lines: [dynamic]SourceLine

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

source_line_segment :: proc(line: SourceLine, segment: tokenizer.Span) -> string {
	start := clamp(segment.start - line.span.start, 0, len(line.data))
	end := clamp(segment.end - line.span.start, start, len(line.data))
	return line.data[start:end]
}
