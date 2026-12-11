// TODO: make binary / judge binary be named with test name instead of random blob
package runner

import "base:runtime"
import "core:slice"
import "core:strings"

ParseError :: union {
	runtime.Allocator_Error,
	ParserSemanticError,
}

ParserSemanticError :: struct {
	line:    int,
	problem: TestSuiteProblem,
}

TestSuiteProblem :: enum {
	NONE,
	DIRECTIVE_TOO_LONG, // Too many words in a directive.
	MISSING_VERB, // Directive without verb.
	UNKNOWN_VERB, // Unknown verb in directive.
	WRONG_ARG_COUNT, // Directive requires different argument count.
	BAD_ARG, // Argument is wrong.
	ORPHAN_DIRECTIVE, // Directive must be inside "TEST" or "CASE" directive.
	MISPLACED_DIRECTIVE, // Directive not valid in this context.
	NO_TEST_CASES, // No CASEs in TEST.
	DUPLICATE_SECTION, // Section defined multiple times.
	BAD_NAME, // Invalid name.
}

TestFlag :: enum {
	WSTOKENS,
	COMPFAIL,
}

FileRef :: struct #all_or_none {
	data:   string,
	inline: bool,
}

Suite :: []Test

Test :: struct #all_or_none {
	name:   string,
	cases:  []TestCase,
	judge:  FileRef,
	source: FileRef,
	flags:  bit_set[TestFlag],
}

TestCase :: struct #all_or_none {
	name:   string,
	args:   []string,
	stdin:  FileRef,
	stdout: FileRef,
}

TestParser :: struct {
	alloc:      runtime.Allocator,
	alloc_temp: runtime.Allocator,
	path:       string,
	tests:      [dynamic]Test,

	// last open test
	test_data:  Test,
	test_line:  int,
	test_cases: [dynamic]TestCase,

	// last open case
	case_data:  TestCase,
	case_line:  int,
	case_args:  [dynamic]string,
}

clone_strings :: proc(from: []string, to: runtime.Allocator) -> (res: []string, err: runtime.Allocator_Error) {
	if len(from) == 0 {
		return nil, nil
	}

	res = slice.clone(from, to) or_return

	for &v in res {
		v = strings.clone(v, to) or_return
	}

	return res, nil
}

clone_file_ref :: proc(from: FileRef, to: runtime.Allocator) -> (res: FileRef, err: runtime.Allocator_Error) {
	data := strings.clone(from.data, to) or_return
	return {inline = from.inline, data = data}, nil
}

parser_finish_case :: proc(p: ^TestParser) -> ParseError {
	switch {
	case p.case_line == 0: return nil
	case p.test_line == 0: return ParserSemanticError{line = p.case_line, problem = .ORPHAN_DIRECTIVE}
	}

	append(
		&p.test_cases,
		TestCase {
			name = strings.clone(p.case_data.name, p.alloc) or_return,
			args = clone_strings(p.case_args[:], p.alloc) or_return,
			stdin = clone_file_ref(p.case_data.stdin, p.alloc) or_return,
			stdout = clone_file_ref(p.case_data.stdout, p.alloc) or_return,
		},
	) or_return

	clear(&p.case_args)
	p.case_data = {}
	p.case_line = 0

	return nil
}

parser_finish_test :: proc(p: ^TestParser) -> ParseError {
	parser_finish_case(p) or_return

	switch {
	case p.test_line == 0: return nil
	case len(p.test_cases) == 0: return ParserSemanticError{line = p.test_line, problem = .NO_TEST_CASES}
	}

	append(
		&p.tests,
		Test {
			name = strings.clone(p.test_data.name, p.alloc) or_return,
			cases = slice.clone(p.test_cases[:], p.alloc) or_return,
			judge = clone_file_ref(p.test_data.judge, p.alloc) or_return,
			source = clone_file_ref(p.test_data.source, p.alloc) or_return,
			flags = p.test_data.flags,
		},
	)

	clear(&p.test_cases)
	p.test_data = {}
	p.test_line = 0

	return nil
}

parse_file_ref :: proc(line: int, args: []string, body: string) -> (ref: FileRef, err: ParseError) {
	switch len(args) {
	case 0: return FileRef{data = body, inline = true}, nil
	case 1: return FileRef{data = args[0], inline = false}, nil
	case: return {}, ParserSemanticError{line = line, problem = .WRONG_ARG_COUNT}
	}
}

is_valid_name :: proc(s: string) -> bool {
	for r in s {
		ok := ('0' <= r && r <= '9') || ('a' <= r && r <= 'z') || ('A' <= r && r <= 'Z') || r == '_' || r == '-'
		if !ok {
			return false
		}
	}
	return len(s) > 0
}

parser_add_section :: proc(p: ^TestParser, line: int, verb: string, args: []string, body: string) -> ParseError {
	SE :: ParserSemanticError

	switch verb {
	case "TEST":
		// TEST name [flag1 flag2 flag3 ...]
		// flag = WSTOKENS | COMPFAIL
		// body = description (discarded)
		parser_finish_test(p) or_return

		switch {
		case len(args) == 0: return SE{line = line, problem = .WRONG_ARG_COUNT}
		case !is_valid_name(args[0]): return SE{line = line, problem = .BAD_NAME}
		}

		for arg in args[1:] {
			switch arg {
			case "WSTOKENS": p.test_data.flags |= {.WSTOKENS}
			case "COMPFAIL": p.test_data.flags |= {.COMPFAIL}
			case: return SE{line = line, problem = .BAD_ARG}
			}
		}

		p.test_line = line
		p.test_data.name = args[0]

		return nil

	case "SOURCE":
		// SOURCE (fileref)
		switch {
		case p.test_line == 0: return SE{line = line, problem = .ORPHAN_DIRECTIVE}
		case p.case_line != 0: return SE{line = line, problem = .MISPLACED_DIRECTIVE}
		case p.test_data.source != {}: return SE{line = line, problem = .DUPLICATE_SECTION}
		}

		ref := parse_file_ref(line, args, body) or_return
		p.test_data.source = ref

		return nil

	case "JUDGE":
		// JUDGE (fileref)
		switch {
		case p.test_line == 0: return SE{line = line, problem = .ORPHAN_DIRECTIVE}
		case p.case_line != 0: return SE{line = line, problem = .MISPLACED_DIRECTIVE}
		case p.test_data.judge != {}: return SE{line = line, problem = .DUPLICATE_SECTION}
		}

		ref := parse_file_ref(line, args, body) or_return
		p.test_data.judge = ref

		return nil

	case "CASE":
		// CASE name
		// body = description (discarded)
		parser_finish_case(p) or_return

		switch {
		case p.test_line == 0: return SE{line = line, problem = .ORPHAN_DIRECTIVE}
		case len(args) != 1: return SE{line = line, problem = .WRONG_ARG_COUNT}
		case !is_valid_name(args[0]): return SE{line = line, problem = .BAD_NAME}
		}

		p.case_data.name = args[0]
		p.case_line = line

		return nil

	case "ARGS":
		// ARGS [arg1 arg2 ...]
		// body = newline delimited args
		switch {
		case p.case_line == 0: return SE{line = line, problem = .ORPHAN_DIRECTIVE}
		}

		append(&p.case_args, ..args) or_return

		iter := body
		for line in strings.split_lines_iterator(&iter) {
			line := strings.trim_space(line)
			append(&p.case_args, line) or_return
		}

		return nil

	case "STDIN":
		// STDIN (fileref)
		switch {
		case p.case_line == 0: return SE{line = line, problem = .ORPHAN_DIRECTIVE}
		case p.case_data.stdin != {}: return SE{line = line, problem = .DUPLICATE_SECTION}
		}

		ref := parse_file_ref(line, args, body) or_return
		p.case_data.stdin = ref

		return nil

	case "STDOUT":
		// STDOUT (fileref)
		switch {
		case p.case_line == 0: return SE{line = line, problem = .ORPHAN_DIRECTIVE}
		case p.case_data.stdout != {}: return SE{line = line, problem = .DUPLICATE_SECTION}
		}

		ref := parse_file_ref(line, args, body) or_return
		p.case_data.stdout = ref

		return nil

	case: return ParserSemanticError{line = line, problem = .UNKNOWN_VERB}
	}
}

ptr_to_idx :: proc(s: $S/[]$T, elem: ^T) -> int {
	start := int(transmute(uintptr)raw_data(s))
	p := int(transmute(uintptr)elem)
	idx := (p - start) / size_of(T)

	_ = s[idx] // bounds check

	return idx
}

parser_parse_string :: proc(p: ^TestParser, s: string) -> ParseError {
	DIRECTIVE_CHAR :: "-"
	DIRECTIVE_PREFIX :: DIRECTIVE_CHAR + DIRECTIVE_CHAR + DIRECTIVE_CHAR

	last_section_end: int

	src := s
	iter := s

	last_start_line: int
	last_header_end_off: int

	word_buf := make([dynamic]string, 16, allocator = p.alloc_temp) or_return
	defer delete(word_buf)

	line_idx := 0
	for line in strings.split_lines_after_iterator(&iter) {
		line_idx += 1
		start_off := ptr_to_idx(transmute([]byte)src, raw_data(line))
		end_off := start_off + len(line)

		if !strings.has_prefix(line, DIRECTIVE_PREFIX) {
			continue
		}

		// New section, flush previous.
		if last_start_line != 0 {
			body := src[last_header_end_off:start_off]
			parser_add_section(p, last_start_line, word_buf[0], word_buf[1:], body) or_return

			last_start_line = 0
			last_header_end_off = 0
		}

		clean := strings.trim(strings.trim_space(line), DIRECTIVE_CHAR)

		clear(&word_buf)
		fields_iter := clean
		for field in strings.fields_iterator(&fields_iter) {
			append(&word_buf, field) or_return
		}

		// Section end marker.
		if len(word_buf) == 0 {
			continue
		}

		last_start_line = line_idx
		last_header_end_off = end_off
	}

	if last_start_line != 0 {
		body := src[last_header_end_off:]
		parser_add_section(p, last_start_line, word_buf[0], word_buf[1:], body) or_return
	}

	return nil
}

parser_make :: proc(
	allocator_result := context.allocator,
	allocator_intermediate := context.allocator,
) -> (
	p: TestParser,
	err: runtime.Allocator_Error,
) {
	return TestParser {
			alloc = allocator_result,
			alloc_temp = allocator_intermediate,
			case_args = make([dynamic]string, allocator = allocator_intermediate) or_return,
			test_cases = make([dynamic]TestCase, allocator = allocator_intermediate) or_return,
			tests = make([dynamic]Test, allocator = allocator_intermediate) or_return,
		},
		nil
}

parser_destroy :: proc(p: ^TestParser) -> runtime.Allocator_Error {
	if p == nil {
		return nil
	}

	delete(p.case_args) or_return
	delete(p.test_cases) or_return
	delete(p.tests) or_return

	p^ = {}

	return nil
}

// parse_suite parses test suite in s.
//
// Final result will be fully allocated in `allocator_result`. Allocations there are not freed nor moved.
//
// `allocator_intermediate` is used to allocate intermediate state. All allocations there are freed.
parse_suite :: proc(
	s: string,
	allocator_result := context.allocator,
	allocator_intermediate := context.allocator,
) -> (
	res: Suite,
	err: ParseError,
) {
	context.allocator = runtime.panic_allocator()
	context.temp_allocator = runtime.panic_allocator()

	p := parser_make(allocator_result, allocator_intermediate) or_return
	defer parser_destroy(&p)

	parser_parse_string(&p, s) or_return
	parser_finish_test(&p) or_return

	res = slice.clone(p.tests[:], allocator_result) or_return

	parser_destroy(&p) or_return

	return res, nil
}
