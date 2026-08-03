#+private package

package parser

import "core:fmt"
import "core:io"
import "core:log"
import "core:os"
import "core:strings"
import "core:testing"

import "../ast"
import "../tokenizer"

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

		if s.fail_on_error {
			log.errorf("parse error: %w", err)
		}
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

reformat :: proc(t: ^testing.T, src, ans: string) {
	res, errs := parse(src)
	defer {
		for v in res {
			ast.destroy(v)
		}
		delete(res)
	}

	for err in errs {
		log.errorf("error: %w", err)
	}
	had_errs := len(errs) > 0
	delete(errs)
	if had_errs {
		log.error("parse failed with errors")
		return
	}

	sb := strings.Builder{}
	defer strings.builder_destroy(&sb)

	sb2 := strings.Builder{}
	defer strings.builder_destroy(&sb2)

	w := strings.to_stream(&sb)
	for v in res {
		ast.print_scheme(w, v)
		fmt.wprintln(w)

		ast.print(strings.to_stream(&sb2), v)
	}

	got := strings.trim_space(strings.to_string(sb))

	if ans != got {
		log.errorf("reformat failed:\nhave: %s\nwant: %s\nreconstructed code:\n%s", got, ans, strings.to_string(sb2))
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

		MARKER :: "--- AST ---"

		idx := strings.index(string(data), MARKER)
		if idx == -1 {
			log.errorf("file %w does not contain answer marker (%w)", match, MARKER)
			continue
		}

		src := data[:idx]
		ans := data[idx + len(MARKER):]

		log.debugf("running %s...", match)
		reformat(t, string(src), strings.trim_space(string(ans)))
	}
}

@(test)
test_parser_state :: proc(t: ^testing.T) {
	s := get_parser_state(t, "a b c d")

	{
		tok, ok := peek_token(s)
		tok.span = {}
		testing.expect_value(t, tok, new_token("a"))
		testing.expect_value(t, ok, true)
	}

	{
		tok, ok := peek_token(s)
		tok.span = {}
		testing.expect_value(t, tok, new_token("a"))
		testing.expect_value(t, ok, true)
	}

	discard_token(s)

	{
		toks, ok := peek_tokens(s, 2)
		for &val in toks {
			val.span = {}
		}
		testing.expect_value(t, len(toks), 2)
		testing.expect_value(t, toks[0], new_token("b"))
		testing.expect_value(t, toks[1], new_token("c"))
		testing.expect_value(t, ok, true)
	}

	{
		tok, ok := peek_token(s)
		tok.span = {}
		testing.expect_value(t, tok, new_token("b"))
		testing.expect_value(t, ok, true)
	}

	discard_token(s)
	discard_token(s)

	{
		tok, ok := peek_token(s)
		tok.span = {}
		testing.expect_value(t, tok, new_token("d"))
		testing.expect_value(t, ok, true)
	}

	discard_token(s)

	{
		tok, ok := peek_token(s)
		tok.span = {}
		testing.expect_value(t, ok, false)
	}
}

@(test)
test_parse_def :: proc(t: ^testing.T) {
	TestCase :: struct {
		src:  string,
		want: string,
	}

	tests := []TestCase {
		// Variables
		{"myvar;", `VarDef(name=NameExpr("myvar"), size=nil)`},
		{"myvar 1;", `VarDef(name=NameExpr("myvar"), size=nil, val=IntExpr(1))`},
		{
			"myvar 1,  2, \t3;",
			`VarDef(name=NameExpr("myvar"), size=nil, val=IntExpr(1), val=IntExpr(2), val=IntExpr(3))`,
		},
		{"myvar a;", `VarDef(name=NameExpr("myvar"), size=nil, val=NameExpr("a"))`},
		{
			"myvar a, b, c;",
			`VarDef(name=NameExpr("myvar"), size=nil, val=NameExpr("a"), val=NameExpr("b"), val=NameExpr("c"))`,
		},
		{
			"myvar 1, a, 2, c;",
			`VarDef(name=NameExpr("myvar"), size=nil, val=IntExpr(1), val=NameExpr("a"), val=IntExpr(2), val=NameExpr("c"))`,
		},
		{"othername;", `VarDef(name=NameExpr("othername"), size=nil)`},
		{"array[100];", `VarDef(name=NameExpr("array"), size=IntExpr(100))`},
		{"array[0];", `VarDef(name=NameExpr("array"), size=IntExpr(0))`},
		{"array['a'];", `VarDef(name=NameExpr("array"), size=IntExpr(97))`},
		{
			"array['a'] 1, 2, '3';",
			`VarDef(name=NameExpr("array"), size=IntExpr(97), val=IntExpr(1), val=IntExpr(2), val=IntExpr(51))`,
		},
		{
			"array['a'] a, b, c;",
			`VarDef(name=NameExpr("array"), size=IntExpr(97), val=NameExpr("a"), val=NameExpr("b"), val=NameExpr("c"))`,
		},
		{
			"array['a'] a, 2, c;",
			`VarDef(name=NameExpr("array"), size=IntExpr(97), val=NameExpr("a"), val=IntExpr(2), val=NameExpr("c"))`,
		},
		{"array['a'] 1;", `VarDef(name=NameExpr("array"), size=IntExpr(97), val=IntExpr(1))`},
		{"array    ['a'] a;", `VarDef(name=NameExpr("array"), size=IntExpr(97), val=NameExpr("a"))`},
		{"array['*e'] a;", `VarDef(name=NameExpr("array"), size=IntExpr(18446744073709551615), val=NameExpr("a"))`},
		{"array  [  '\n'  ]  ;", `VarDef(name=NameExpr("array"), size=IntExpr(10))`},

		// Functions
		{
			"myfunc(a, b, c) {}",
			`FuncDef(name=NameExpr("myfunc"), arg=NameExpr("a"), arg=NameExpr("b"), arg=NameExpr("c"), body=CompoundStmt([]))`,
		},
		{"noargs() {}", `FuncDef(name=NameExpr("noargs"), body=CompoundStmt([]))`},
	}

	for test in tests {
		// FIXME: this leaks parser state until end of test
		s := get_parser_state(t, test.src)

		got, ok := parse_def(s)
		defer ast.destroy(got)

		if !ok {
			log.errorf("parse_def(%w) failed", test.src)
		}

		gots := ast.print_schema_to_string(got)
		defer delete(gots)

		gots = strings.trim_space(gots)

		want := test.want
		if gots != want {
			log.errorf("parse_def(%w):\nhave: %v\nwant: %v", test.src, gots, want)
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
		{"0999", false, 9 * 8 * 8 + 9 * 8 + 9},
		// Character
		{"'a'", false, 'a'},
		{"'*n'", false, '\n'},
		{"'*e'", false, ast.EOF},
		{"'*0'", false, 0},
		{"'**'", false, '*'},
		// Errors
		{"'*l'", true, 0},
		{"abc", true, 0},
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
test_parse_stmt :: proc(t: ^testing.T) {
	TestCase :: struct {
		src:  string,
		want: string,
	}

	tests := []TestCase {
		// Compound
		{`{}`, `CompoundStmt([])`},
		{`;`, `CompoundStmt([])`},

		// Conditional
		{`if (1) a:`, `IfStmt(cond=IntExpr(1), then_stmt=LabelStmt(NameExpr("a")))`},
		{
			`if (1) a: else b:`,
			`IfStmt(cond=IntExpr(1), then_stmt=LabelStmt(NameExpr("a")), else_stmt=LabelStmt(NameExpr("b")))`,
		},

		// While
		{`while (1) {}`, `WhileStmt(cond=IntExpr(1), body=CompoundStmt([]))`},

		// Switch
		{`switch 1 if(1) {}`, `SwitchStmt(val=IntExpr(1))`},
		{
			`switch 1 {blabla: case 2: a: case 3: b:}`,
			`SwitchStmt(val=IntExpr(1), case=Case(val=IntExpr(2), body=LabelStmt(NameExpr("a"))), case=Case(val=IntExpr(3), body=LabelStmt(NameExpr("b"))))`,
		},

		// Goto
		{`goto asd;`, `GotoStmt(NameExpr("asd"))`},

		// Return
		{`return 1 + 2;`, `ReturnStmt(BinOpExpr(op=ADD, lhs=IntExpr(1), rhs=IntExpr(2)))`},
		{`return;`, `ReturnStmt`},

		// Implicit
		{`1 + 2;`, `ImplicitStmt(BinOpExpr(op=ADD, lhs=IntExpr(1), rhs=IntExpr(2)))`},
		{`print("hello world!");`, `ImplicitStmt(CallExpr(f=NameExpr("print"), arg=StringExpr("hello world!")))`},

		// External
		{`extrn a, b, c;`, `ExternDeclStmt([NameExpr("a"), NameExpr("b"), NameExpr("c")])`},
		{`extrn a;`, `ExternDeclStmt([NameExpr("a")])`},

		// Auto
		{`auto a;`, `AutoDeclStmt([AutoDecl(name=NameExpr("a"))])`},
		{
			`auto a, b, c;`,
			`AutoDeclStmt([AutoDecl(name=NameExpr("a")), AutoDecl(name=NameExpr("b")), AutoDecl(name=NameExpr("c"))])`,
		},
		{`auto a 2;`, `AutoDeclStmt([AutoDecl(name=NameExpr("a"), size=IntExpr(2))])`},
		{
			`auto a, b 1, c;`,
			`AutoDeclStmt([AutoDecl(name=NameExpr("a")), AutoDecl(name=NameExpr("b"), size=IntExpr(1)), AutoDecl(name=NameExpr("c"))])`,
		},
		{
			`auto a, b, c 2;`,
			`AutoDeclStmt([AutoDecl(name=NameExpr("a")), AutoDecl(name=NameExpr("b")), AutoDecl(name=NameExpr("c"), size=IntExpr(2))])`,
		},
	}

	for test in tests {
		log.debugf("test: %w", test)

		// FIXME: this leaks parser state until end of test
		s := get_parser_state(t, test.src)

		got, ok := parse_stmt(s)
		defer ast.destroy(got)

		if !ok {
			log.errorf("parse_stmt(%w) failed", test.src)
			continue
		}

		gots := ast.print_schema_to_string(got)
		defer delete(gots)

		gots = strings.trim_space(gots)

		want := test.want
		if gots != want {
			log.errorf("parse_stmt(%w):\nhave: %v\nwant: %v", test.src, gots, want)
			continue
		}

		log.debugf("OK!")
	}
}

@(test)
test_parse_expr :: proc(t: ^testing.T) {
	TestCase :: struct {
		src:  string,
		want: string,
	}

	tests := []TestCase {
		// Literals
		{`123`, `IntExpr(123)`},
		{`"Hello!"`, `StringExpr("Hello!")`},
		{`"newline:*n quote:*" <-"`, `StringExpr("newline:\n quote:\" <-")`},
		{`"a a a *e <-"`, `StringExpr([97, 32, 97, 32, 97, 32, 18446744073709551615, 32, 60, 45])`},
		// Unary operations
		{`+1`, `IntExpr(1)`}, // non-standard
		{`-1`, `UnaryOpExpr(op=NEG, val=IntExpr(1))`}, // non-standard
		{`!1`, `UnaryOpExpr(op=NOT, val=IntExpr(1))`},
		{`++1`, `UnaryOpExpr(op=PRE_INC, val=IntExpr(1))`},
		{`1++`, `UnaryOpExpr(op=POST_INC, val=IntExpr(1))`},
		{`--1`, `UnaryOpExpr(op=PRE_DEC, val=IntExpr(1))`},
		{`1--`, `UnaryOpExpr(op=POST_DEC, val=IntExpr(1))`},
		{`*1`, `UnaryOpExpr(op=DEREF, val=IntExpr(1))`},
		{`&1`, `UnaryOpExpr(op=REF, val=IntExpr(1))`},
		// Binary operations
		{`1[2]`, `BinOpExpr(op=INDEX, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 * 2`, `BinOpExpr(op=MUL, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 / 2`, `BinOpExpr(op=DIV, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 % 2`, `BinOpExpr(op=MOD, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 + 2`, `BinOpExpr(op=ADD, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 - 2`, `BinOpExpr(op=SUB, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 << 2`, `BinOpExpr(op=SHIFT_L, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 >> 2`, `BinOpExpr(op=SHIFT_R, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 < 2`, `BinOpExpr(op=LT, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 > 2`, `BinOpExpr(op=GT, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 <= 2`, `BinOpExpr(op=LE, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 >= 2`, `BinOpExpr(op=GE, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 == 2`, `BinOpExpr(op=EQ, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 != 2`, `BinOpExpr(op=NEQ, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 & 2`, `BinOpExpr(op=AND, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 | 2`, `BinOpExpr(op=OR, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 = 2`, `BinOpExpr(op=ASSIGN, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 =* 2`, `BinOpExpr(op=ASSIGN_MUL, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 =/ 2`, `BinOpExpr(op=ASSIGN_DIV, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 =% 2`, `BinOpExpr(op=ASSIGN_MOD, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 =+ 2`, `BinOpExpr(op=ASSIGN_ADD, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 =- 2`, `BinOpExpr(op=ASSIGN_SUB, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 =<< 2`, `BinOpExpr(op=ASSIGN_SHIFT_L, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 =>> 2`, `BinOpExpr(op=ASSIGN_SHIFT_R, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 =< 2`, `BinOpExpr(op=ASSIGN_LT, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 => 2`, `BinOpExpr(op=ASSIGN_GT, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 =<= 2`, `BinOpExpr(op=ASSIGN_LE, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 =>= 2`, `BinOpExpr(op=ASSIGN_GE, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 === 2`, `BinOpExpr(op=ASSIGN_EQ, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 =!= 2`, `BinOpExpr(op=ASSIGN_NEQ, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 =& 2`, `BinOpExpr(op=ASSIGN_AND, lhs=IntExpr(1), rhs=IntExpr(2))`},
		{`1 =| 2`, `BinOpExpr(op=ASSIGN_OR, lhs=IntExpr(1), rhs=IntExpr(2))`},
		// Associativity
		{`1 + 2 + 3`, `BinOpExpr(op=ADD, lhs=BinOpExpr(op=ADD, lhs=IntExpr(1), rhs=IntExpr(2)), rhs=IntExpr(3))`},
		{
			`1 = 2 = 3`,
			`BinOpExpr(op=ASSIGN, lhs=IntExpr(1), rhs=BinOpExpr(op=ASSIGN, lhs=IntExpr(2), rhs=IntExpr(3)))`,
		},
		// Other operations
		{`1(2, 3)`, `CallExpr(f=IntExpr(1), arg=IntExpr(2), arg=IntExpr(3))`},
		{`1()`, `CallExpr(f=IntExpr(1))`},
		{`1 ? 2 : 3`, `ConditionalExpr(cond=IntExpr(1), then_val=IntExpr(2), else_val=IntExpr(3))`},
		// Grouping / precedence
		{`1 + (2 + 3)`, `BinOpExpr(op=ADD, lhs=IntExpr(1), rhs=BinOpExpr(op=ADD, lhs=IntExpr(2), rhs=IntExpr(3)))`},
		{
			`(((((((1 + 2)))))) + 3)`,
			`BinOpExpr(op=ADD, lhs=BinOpExpr(op=ADD, lhs=IntExpr(1), rhs=IntExpr(2)), rhs=IntExpr(3))`,
		},
		{`1 + 2 * 3`, `BinOpExpr(op=ADD, lhs=IntExpr(1), rhs=BinOpExpr(op=MUL, lhs=IntExpr(2), rhs=IntExpr(3)))`},
		{`1 * 2 + 3`, `BinOpExpr(op=ADD, lhs=BinOpExpr(op=MUL, lhs=IntExpr(1), rhs=IntExpr(2)), rhs=IntExpr(3))`},
		// Realistic cases
		{
			`a = n+1`,
			`BinOpExpr(op=ASSIGN, lhs=NameExpr("a"), rhs=BinOpExpr(op=ADD, lhs=NameExpr("n"), rhs=IntExpr(1)))`,
		},
		{
			`c = i = 0`,
			`BinOpExpr(op=ASSIGN, lhs=NameExpr("c"), rhs=BinOpExpr(op=ASSIGN, lhs=NameExpr("i"), rhs=IntExpr(0)))`,
		},
		{
			`c =+ v[i] *10`,
			`BinOpExpr(op=ASSIGN_ADD, lhs=NameExpr("c"), rhs=BinOpExpr(op=MUL, lhs=BinOpExpr(op=INDEX, lhs=NameExpr("v"), rhs=NameExpr("i")), rhs=IntExpr(10)))`,
		},
		{
			`v[i++] = c%a`,
			`BinOpExpr(op=ASSIGN, lhs=BinOpExpr(op=INDEX, lhs=NameExpr("v"), rhs=UnaryOpExpr(op=POST_INC, val=NameExpr("i"))), rhs=BinOpExpr(op=MOD, lhs=NameExpr("c"), rhs=NameExpr("a")))`,
		},
		{`c =/ a--`, `BinOpExpr(op=ASSIGN_DIV, lhs=NameExpr("c"), rhs=UnaryOpExpr(op=POST_DEC, val=NameExpr("a")))`},
	}

	for test in tests {
		// FIXME: this leaks parser state until end of test
		s := get_parser_state(t, test.src)

		log.debugf("test %w", test)
		got, ok := parse_expr(s)
		defer ast.destroy(got)

		if !ok {
			log.errorf("parse_expr(%w) failed", test.src)
		}

		gots := ast.print_schema_to_string(got)
		defer delete(gots)

		gots = strings.trim_space(gots)

		want := test.want
		if gots != want {
			log.errorf("parse_expr(%w):\nhave: %v\nwant: %v", test.src, gots, want)
			continue
		}

		log.debugf("OK!")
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

	res := ast.print_to_string(got)
	defer delete(res)

	testing.expect_value(t, res, "myvar 1, 2, 3, 4, abc;\n")
}
