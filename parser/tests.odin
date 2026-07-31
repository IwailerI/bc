#+private package

package parser

import "core:fmt"
import "core:io"
import "core:log"
import "core:os"
import "core:strings"
import "core:testing"

import "ast"
import "tokenizer"

TokenLike :: union {
	tokenizer.Token,
	tokenizer.Kind,
	string,
}

new_token :: proc(t: TokenLike) -> tokenizer.Token {
	switch tok_data in t {
	case tokenizer.Token:
		res := tok_data
		res.span = {}
		return res
	case tokenizer.Kind:
		res := tokenizer.Token {
			kind = tok_data,
			text = tokenizer.KIND_STRING[tok_data],
		}
		res.span = {}
		return res
	case string:
		tok, ok := tokenizer.parse_single_token(tok_data)
		if !ok {
			fmt.panicf("invalid token: %q", tok_data)
		}
		tok.span = {}
		return tok
	case nil: return {}
	}

	unreachable()
}

tokenize :: proc(t: ^testing.T, s: string) -> []tokenizer.Token {
	it := tokenizer.Iterator {
		src = s,
	}

	dst := new([dynamic]tokenizer.Token)
	cleanup :: proc(ptr: rawptr) {
		s := (^[dynamic]tokenizer.Token)(ptr)
		delete(s^)
		free(s)
	}

	for token in tokenizer.iterate(&it) {
		append(dst, token)
	}

	if it.src != "" {
		fmt.panicf("string tail not tokenized: %q", it.src)
	}

	testing.cleanup(t, cleanup, dst)

	return dst[:]
}

get_parser_state :: proc(t: ^testing.T, src: string, fail_on_error := true) -> ^ParserState {
	tokens := tokenize(t, src)

	State :: struct {
		t:             ^testing.T,
		iterator:      []tokenizer.Token,
		fail_on_error: bool,
		state:         ParserState,
	}

	s := new(State)
	destroy_state :: proc(ptr: rawptr) {
		s := (^State)(ptr)
		free(s)
	}
	testing.cleanup(t, destroy_state, s)

	s.t = t
	s.fail_on_error = fail_on_error

	s.iterator = tokens[:]

	next :: proc(ptr: rawptr) -> (tokenizer.Token, bool) {
		s := (^State)(ptr)

		if len(s.iterator) == 0 {
			return {}, false
		}

		res := s.iterator[0]
		s.iterator = s.iterator[1:]

		return res, true
	}

	handle_error :: proc(ptr: rawptr, err: ParseError) {
		s := (^State)(ptr)

		level := log.Level.Info
		if s.fail_on_error {
			level = .Error
		}

		log.logf(level, "parse error: %w", err)
	}

	s.state = {
		next          = next,
		it            = s,
		error_data    = s,
		error_handler = handle_error,
	}

	return &s.state
}

destroy_defs :: proc(defs: []^ast.Def) {
	for def in defs {
		ast.destroy(def)
	}
	delete(defs)
}

reformat :: proc(t: ^testing.T, src: string) {
	res, errs := parse(src)
	for err in errs {
		log.errorf("error: %w", err)
	}
	delete(errs)
	log.infof("%#w (%v)", res, res)

	sb := strings.Builder{}
	defer strings.builder_destroy(&sb)

	w := strings.to_stream(&sb)
	for v in res {
		ast.print(w, v.concrete_node)
		ast.destroy(v)
	}
	delete(res)

	got := strings.to_string(sb)

	if src != got {
		log.errorf("reformat failed: BEFORE:\n%s\n--- AFTER:\nn%s\n-----", src, got)
	}
}

@(test)
test_reformat :: proc(t: ^testing.T) {
	matches, err := os.glob("testdata/reformat/*.b")
	if err != nil {
		log.errorf("glob test files: %v", err)
		return
	}
	defer delete(matches)

	for match in matches {
		data, err := os.read_entire_file(match, context.allocator)
		delete(match)
		defer delete(data)
		if err != nil {
			log.errorf("failed to read %s: %v", match, err)
			continue
		}
		log.infof("running %s...", match)
		reformat(t, string(data))
	}
}

@(test)
test_parser_state :: proc(t: ^testing.T) {
	s := get_parser_state(t, "a b c d")

	{
		tok, ok := peek_token(s)
		testing.expect_value(t, tok, new_token("a"))
		testing.expect_value(t, ok, true)
	}

	{
		tok, ok := peek_token(s)
		testing.expect_value(t, tok, new_token("a"))
		testing.expect_value(t, ok, true)
	}

	discard_token(s)

	{
		toks, ok := peek_tokens(s, 2)
		testing.expect_value(t, len(toks), 2)
		testing.expect_value(t, toks[0], new_token("b"))
		testing.expect_value(t, toks[1], new_token("c"))
		testing.expect_value(t, ok, true)
	}

	{
		tok, ok := peek_token(s)
		testing.expect_value(t, tok, new_token("b"))
		testing.expect_value(t, ok, true)
	}

	discard_token(s)
	discard_token(s)

	{
		tok, ok := peek_token(s)
		testing.expect_value(t, tok, new_token("d"))
		testing.expect_value(t, ok, true)
	}

	discard_token(s)

	{
		tok, ok := peek_token(s)
		testing.expect_value(t, ok, false)
	}
}

@(test)
test_parse_def :: proc(t: ^testing.T) {
	TestCase :: struct {
		src:  string,
		want: ast.AnyNode,
	}
	// no ast.init because we are not downcasting
	tests := []TestCase {
		{"myvar;", &ast.VarDef{name = &ast.NameExpr{name = "myvar"}}},
		{"myvar 1;", &ast.VarDef{name = &ast.NameExpr{name = "myvar"}, vals = {&ast.IntExpr{value = 1}}}},
		{
			"myvar 1, 2, 3;",
			&ast.VarDef {
				name = &ast.NameExpr{name = "myvar"},
				vals = {&ast.IntExpr{value = 1}, &ast.IntExpr{value = 2}, &ast.IntExpr{value = 3}},
			},
		},
		{"myvar a;", &ast.VarDef{name = &ast.NameExpr{name = "myvar"}, vals = {&ast.NameExpr{name = "a"}}}},
		{
			"myvar a, b, c;",
			&ast.VarDef {
				name = &ast.NameExpr{name = "myvar"},
				vals = {&ast.NameExpr{name = "a"}, &ast.NameExpr{name = "b"}, &ast.NameExpr{name = "c"}},
			},
		},
		{
			"myvar 1, a, 2, c;",
			&ast.VarDef {
				name = &ast.NameExpr{name = "myvar"},
				vals = {
					&ast.IntExpr{value = 1},
					&ast.NameExpr{name = "a"},
					&ast.IntExpr{value = 2},
					&ast.NameExpr{name = "c"},
				},
			},
		},
		{"othername;", &ast.VarDef{name = &ast.NameExpr{name = "othername"}}},
		{"array[100];", &ast.VarDef{name = &ast.NameExpr{name = "array"}, size = &ast.IntExpr{value = 100}}},
		{"array[0];", &ast.VarDef{name = &ast.NameExpr{name = "array"}, size = &ast.IntExpr{value = 0}}},
		{"array['a'];", &ast.VarDef{name = &ast.NameExpr{name = "array"}, size = &ast.IntExpr{value = 'a'}}},
		{
			"array['a'] 1, 2, '3';",
			&ast.VarDef {
				name = &ast.NameExpr{name = "array"},
				size = &ast.IntExpr{value = 'a'},
				vals = {&ast.IntExpr{value = 1}, &ast.IntExpr{value = 2}, &ast.IntExpr{value = '3'}},
			},
		},
		{
			"array['a'] a, b, c;",
			&ast.VarDef {
				name = &ast.NameExpr{name = "array"},
				size = &ast.IntExpr{value = 'a'},
				vals = {&ast.NameExpr{name = "a"}, &ast.NameExpr{name = "b"}, &ast.NameExpr{name = "c"}},
			},
		},
		{
			"array['a'] a, 2, c;",
			&ast.VarDef {
				name = &ast.NameExpr{name = "array"},
				size = &ast.IntExpr{value = 'a'},
				vals = {&ast.NameExpr{name = "a"}, &ast.IntExpr{value = 2}, &ast.NameExpr{name = "c"}},
			},
		},
		{
			"array['a'] 1;",
			&ast.VarDef {
				name = &ast.NameExpr{name = "array"},
				size = &ast.IntExpr{value = 'a'},
				vals = {&ast.IntExpr{value = 1}},
			},
		},
		{
			"array    ['a'] a;",
			&ast.VarDef {
				name = &ast.NameExpr{name = "array"},
				size = &ast.IntExpr{value = 'a'},
				vals = {&ast.NameExpr{name = "a"}},
			},
		},
		{
			"array['*e'] a;",
			&ast.VarDef {
				name = &ast.NameExpr{name = "array"},
				size = &ast.IntExpr{value = ast.EOF},
				vals = {&ast.NameExpr{name = "a"}},
			},
		},
		{"array  [  '\n'  ]  ;", &ast.VarDef{name = &ast.NameExpr{name = "array"}, size = &ast.IntExpr{value = '\n'}}},
	}

	for test in tests {
		// FIXME: this leaks parser state until end of test
		s := get_parser_state(t, test.src)
		got, ok := parse_def(s)
		defer ast.destroy(got)

		switch {
		case !ok: log.errorf("parse_def(%w) failed", test.src)
		case !ast.eq(got.concrete_node, test.want):
			want := ast.print_to_string(test.want)
			defer delete(want)

			res := ast.print_to_string(got.concrete_node)
			defer delete(res)

			log.errorf("parse_def(%w) = %w, want %w", test.src, res, want)
		}
	}
}

@(test)
test_parse_int :: proc(t: ^testing.T) {
	TestCase :: struct {
		src:      string,
		want_err: bool,
		want:     u64,
	}

	tests := []TestCase {
		// Decimal
		{"0", false, 0},
		{"1", false, 1},
		{"123", false, 123},
		{"100000", false, 100000},
		{"18446744073709551615", false, ~u64(0)},
		// Octal
		{"0123", false, 0o123},
		// Character
		{"'a'", false, 'a'},
		{"'*n'", false, '\n'},
		{"'*e'", false, ast.EOF},
		{"'*0'", false, 0},
		{"'**'", false, '*'},
		// Errors
		{"'*l'", true, 0},
	}

	for test in tests {
		// FIXME: this leaks parser state until end of test
		s := get_parser_state(t, test.src, fail_on_error = !test.want_err)
		got, ok := parse_int(s)
		defer ast.destroy(got)

		switch {
		case !ok && !test.want_err: log.errorf("parse_int(%w) failed", test.src)
		case ok && test.want_err:
			log.errorf("parse_int(%w) = %w, want error", test.src, got.value)
			continue
		}

		if test.want_err {
			continue
		}

		switch {
		case got == nil: log.errorf("parse_int(%w) = nil, want %w", test.src, test.want)
		case got.value != test.want: log.errorf("parse_int(%w) = %w, want %w", test.src, got.value, test.want)
		}
	}
}

@(test)
test_parse_int_overflow :: proc(t: ^testing.T) {
	SRC :: "18446744073709551615999999999"
	s := get_parser_state(t, SRC, fail_on_error = false)
	got, ok := parse_int(s)
	defer ast.destroy(got)

	if !ok {
		log.errorf("parse_int(%w) failed", SRC)
	} else if got == nil {
		log.errorf("parse_int(%w) = nil")
	} else if got.value != 0 {
		log.errorf("parse_int(%w) = %w, want 0", SRC, got.value)
	}
}

@(test)
test_parse_def_simple_var_init :: proc(t: ^testing.T) {
	s := get_parser_state(t, "myvar 1, 2, 3, 4, abc;")

	got, ok := parse_def(s)
	testing.expect(t, ok)
	if ok {
		defer ast.destroy(got)
	}

	res := ast.print_to_string(got.concrete_node)
	defer delete(res)

	testing.expect_value(t, res, "myvar 1, 2, 3, 4, abc;\n")
}

@(test)
test_parse :: proc(t: ^testing.T) {
	if true { return }

	SRC :: string(#load("testdata/simple.b"))

	src := make_source(SRC)
	defer destroy_source(src)

	res, errs := parse(SRC)

	defer {
		destroy_defs(res)
		delete(errs)
	}

	sb: strings.Builder
	w := strings.to_stream(&sb)
	for err in errs {
		log.errorf("error: %w", err)
		pretty_print_error(w, src, err)
	}

	log.info(strings.to_string(sb))

	for res in res {
		log.infof("---\n%w", res)
	}
}
