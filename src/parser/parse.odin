package parser

import "base:runtime"
import "core:mem"
import vmem "core:mem/virtual"
import "core:slice"
import "core:strings"

import "src:ast"
import "src:tokenizer"

EOF :: 4 // ASCII EOT

TempProcs :: struct {
	start:  proc(alloc: mem.Allocator) -> (rawptr, mem.Allocator_Error),
	end:    proc(alloc: mem.Allocator, temp: rawptr) -> mem.Allocator_Error,
	forget: proc(alloc: mem.Allocator, temp: rawptr) -> mem.Allocator_Error,
}

parse :: proc(src: string, alloc: mem.Allocator, temp := TempProcs{}) -> (result: []^ast.Def, errors: []ParseError) {
	drop_comments :: proc(it: rawptr) -> (tokenizer.Token, bool) {
		for t in tokenizer.iterate((^tokenizer.Iterator)(it)) {
			if t.kind != .COMMENT {
				return t, true
			}
		}

		return {}, false
	}

	error_handler :: proc(it: rawptr, err: ParseError) {
		append((^[dynamic]ParseError)(it), err)
	}

	temp := temp

	it := tokenizer.Iterator {
		src = src,
	}

	error_buf: [dynamic]ParseError

	if temp == {} && alloc.procedure == vmem.arena_allocator_proc {
		temp = {
			start = proc(alloc: mem.Allocator) -> (temp: rawptr, err: mem.Allocator_Error) {
				arena := (^vmem.Arena)(alloc.data)
				temp := vmem.arena_temp_begin(arena) // TODO
			},
		}
	}

	ps := ParserState {
		it            = &it,
		next          = drop_comments,
		error_data    = &error_buf,
		error_handler = error_handler,
		alloc         = alloc,
		temp          = temp,
		scratch_alloc = context.allocator,
	}

	res_buf: [dynamic]^ast.Def

	{
		context.allocator = mem.panic_allocator()

		for def in parse_def(&ps) {
			append(&res_buf, def)
		}
	}

	return slice.clone(res_buf[:], alloc), slice.clone(error_buf[:], alloc)
}

@(private)
PARSER_LOOKAHEAD :: 2

@(private)
ParserState :: struct {
	// token source
	it:            rawptr,
	next:          proc(it: rawptr) -> (tokenizer.Token, bool),

	// memory
	alloc:         mem.Allocator,
	temp:          TempProcs,
	scratch_alloc: mem.Allocator,

	// error handling
	error_data:    rawptr,
	error_handler: proc(errdata: rawptr, err: ParseError),

	// cached lookahead
	cached:        [PARSER_LOOKAHEAD]tokenizer.Token,
	cached_n:      int,
}

@(private)
push_error :: proc(s: ^ParserState, err: ParseError) {
	if s.error_handler != nil {
		s.error_handler(s.error_data, err)
	}
}

@(private)
fill_lookahead :: proc(s: ^ParserState) {
	for i in s.cached_n ..< PARSER_LOOKAHEAD {
		s.cached[i] = s.next(s.it) or_break
		s.cached_n += 1
	}
}

@(private)
peek_token :: proc(s: ^ParserState) -> (token: tokenizer.Token, ok: bool) {
	res := peek_tokens(s, 1) or_return
	return res[0], true
}

@(private)
peek_tokens :: proc(s: ^ParserState, $n: int) -> (tokens: []tokenizer.Token, ok: bool) {
	#assert(n > 0)
	#assert(n <= PARSER_LOOKAHEAD)
	fill_lookahead(s)
	tokens = s.cached[:min(n, s.cached_n)]
	return tokens, len(tokens) == n
}

@(private)
next_is :: proc(s: ^ParserState, kind: tokenizer.Kind) -> bool {
	next, ok := peek_token(s)
	return ok && next.kind == kind
}

@(private)
at_eof :: proc(s: ^ParserState) -> bool {
	_, ok := peek_token(s)
	return !ok
}

@(private)
discard_token :: proc(s: ^ParserState) {
	fill_lookahead(s)
	ensure(s.cached_n > 0, "discard_token() with no tokens left")

	for i in 1 ..< PARSER_LOOKAHEAD {
		s.cached[i - 1] = s.cached[i]
	}

	s.cached_n -= 1
}

@(private)
take_token :: proc(s: ^ParserState, want := tokenizer.Kind.INVALID) -> (tokenizer.Token, bool) {
	t, ok := peek_token(s)
	if !ok {
		push_error(s, UnexpectedEOFError{})
		return {}, false
	}

	if want != .INVALID && t.kind != want {
		push_error(s, WrongTokenError{got = t, want = {want}})
		return {}, false
	}

	discard_token(s)
	return t, true
}

@(private)
parse_name :: proc(s: ^ParserState) -> (expr: ^ast.NameExpr, ok: bool) {
	t := take_token(s, .IDENT) or_return
	if !is_valid_ident(t.text) {
		push_error(s, BadTokenError{t, .BAD_IDENTIFIER})
		return nil, false
	}

	res := new(ast.NameExpr, s.alloc)
	res^ = {
		name = strings.clone(t.text, s.alloc),
		span = t.span,
	}
	ast.init(res)

	return res, true
}

@(private)
parse_int :: proc(s: ^ParserState, silent := false) -> (expr: ^ast.IntExpr, ok: bool) {
	t := peek_token(s) or_return

	#partial switch t.kind {
	case .INT_LIT:
		if len(t.text) == 0 {
			if !silent {
				push_error(s, BadTokenError{t, .BAD_INT})
			}
			return nil, false
		}

		res: u128 = 0
		base: u128 = 8 if t.text[0] == '0' else 10

		for i in 0 ..< len(t.text) {
			if t.text[i] < '0' || t.text[i] > '9' {
				if !silent {
					push_error(s, BadTokenError{t, .BAD_INT})
				}
				return nil, false
			}

			res = res * base + u128(t.text[i] - '0')
		}

		MAX_U64 :: u128(~u64(0))
		if res > MAX_U64 {
			if !silent {
				push_error(s, BadTokenError{t, .INT_OVERFLOW})
			}
			// Non fatal
			res = 0
		}

		discard_token(s)

		val := new(ast.IntExpr, s.alloc)
		val^ = {
			value = u64(res),
			span  = t.span,
		}
		ast.init(val)

		return val, true
	case .CHAR_LIT:
		val: u64
		ok: bool = true

		if len(t.text) == 3 && t.text[0] == '\'' && t.text[1] != '*' && t.text[2] == '\'' {
			val = u64(t.text[1])
			ok = true
		} else if len(t.text) == 4 && t.text[:2] == "'*" && t.text[3] == '\'' {
			ok = true
			switch t.text[2] {
			case '0': val = 0
			case 'e': val = EOF
			case 't': val = '\t'
			case 'n': val = '\n'
			case '\'', '(', ')', '*', '"': val = u64(t.text[2])
			case: ok = false
			}
		}

		if !ok {
			if !silent {
				push_error(s, BadTokenError{t, .BAD_CHAR_LITERAL})
			}

			return {}, false
		}

		discard_token(s)
		res := new(ast.IntExpr)
		res^ = {
			value = val,
			span  = t.span,
		}
		ast.init(res)
		return res, true

	case:
		if !silent {
			push_error(s, WrongTokenError{got = t, want = {.INT_LIT, .CHAR_LIT}})
		}
		return {}, false
	}
}

@(private)
make_null_stmt :: proc(span: tokenizer.Span) -> ^ast.CompoundStmt {
	res := new(ast.CompoundStmt)
	res.span = span
	ast.init(res)
	return res
}

@(private)
parse_string :: proc(s: ^ParserState) -> (expr: ^ast.StringExpr, success: bool) {
	t := take_token(s, .STRING_LIT) or_return
	if len(t.text) < 2 || t.text[0] != '"' || t.text[len(t.text) - 1] != '"' {
		push_error(s, BadTokenError{t, .BAD_STRING_LITERAL})
		return nil, false
	}

	data := t.text[1:len(t.text) - 1]
	offset := 1

	parsed: [dynamic]byte
	defer if !success {
		delete(parsed)
	}

	reserve(&parsed, len(data))

	for len(data) > 0 {
		if data[0] != '*' {
			append(&parsed, data[0])
			data = data[1:]
			offset += 1
			continue
		}

		if len(data) == 1 {
			push_error(s, BadStringEscapeError{t, {offset, offset + 1}})
			break
		}

		v: byte
		switch data[1] {
		case '0': v = 0
		case 'e': v = EOF
		case 't': v = '\t'
		case 'n': v = '\n'
		case ')', '(', '\'', '"', '*': v = data[1]
		case:
			push_error(s, BadStringEscapeError{t, {offset, offset + 2}})
			v = data[1]
		}

		append(&parsed, v)
		data = data[2:]
		offset += 2
	}

	res := new(ast.StringExpr)
	res^ = {
		data = parsed[:],
		span = t.span,
	}
	ast.init(res)

	return res, true
}

@(private)
discard_up_to :: proc(s: ^ParserState, want: tokenizer.Kind) {
	for {
		t := peek_token(s) or_break
		discard_token(s)
		if t.kind == want {
			break
		}
	}
}

is_valid_ident :: proc(s: string) -> bool {
	switch s {
	case "", "if", "else", "while", "switch", "case", "goto", "return", "extrn", "auto": return false
	}

	switch s[0] {
	case 'a' ..= 'z', 'A' ..= 'Z', '_':
	case: return false
	}

	for i in 1 ..< len(s) {
		switch s[i] {
		case 'a' ..= 'z', 'A' ..= 'Z', '0' ..= '9', '_':
		case: return false
		}
	}

	return true
}
@(private)
_parser_start_temp_guard_end :: proc(s: ^ParserState, temp: rawptr) {
	if temp != {} {
		s.temp.end(s.alloc, temp)
	}
}

@(private, deferred_in_out = _parser_start_temp_guard_end)
parser_state_temp_guard :: proc(s: ^ParserState) -> rawptr {
	if s.temp != {} {
		res, _ := s.temp.start(s.alloc)
		return res
	}

	return nil
}
