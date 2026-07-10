package parser

import "ast"
import "core:fmt"
import "core:strings"
import "tokenizer"

ParseError :: struct {
	span:    tokenizer.Span,
	message: string,
}

parse :: proc(dst: ^[dynamic]^ast.Def, errors: ^[dynamic]ParseError, tokens: []tokenizer.Token) {  }

@(private)
ParserState :: struct {
	it:     rawptr,
	next:   proc(it: rawptr) -> (tokenizer.Token, bool),
	cached: tokenizer.Token,
	errors: ^[dynamic]ParseError,
}

peek_token :: proc(s: ^ParserState) -> (token: tokenizer.Token, ok: bool) {
	if s.cached.kind != .INVALID {
		return s.cached, true
	}
	s.cached = s.next(s.it) or_return
	return s.cached, true
}

discard_token :: proc(s: ^ParserState) {
	_, ok := peek_token(s)
	ensure(ok, "discard_token() with no tokens left")
	s.cached = {}
}

@(private)
take_token :: proc(
	s: ^ParserState,
	want := tokenizer.Kind.INVALID,
	eof_error := "unexpected EOF",
) -> (
	tokenizer.Token,
	bool,
) {
	t, ok := peek_token(s)
	if !ok {
		append(s.errors, ParseError{span = tokenizer.EOF, message = strings.clone(eof_error)})
		return {}, false
	}

	if want != .INVALID && t.kind != want {
		append(
			s.errors,
			ParseError {
				span = t.span,
				message = fmt.aprintf("expected %s, found %s", tokenizer.KIND_NOUN[want], tokenizer.KIND_NOUN[t.kind]),
			},
		)
		return {}, false
	}

	discard_token(s)
	return t, true
}

@(private)
parse_name :: proc(s: ^ParserState) -> (expr: ^ast.NameExpr, ok: bool) {
	valid_ident :: proc(s: string) -> bool {
		if s == "" { return false }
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

	t := take_token(s, .IDENT) or_return
	if !valid_ident(t.text) {
		append(s.errors, ParseError{span = t.span, message = strings.clone("invalid identifier")})
		return nil, false
	}

	return ast.make_name_expr(t.text, t.span), true
}

@(private)
parse_int :: proc(s: ^ParserState) -> (expr: ^ast.IntExpr, ok: bool) {
	t := take_token(s, .INT_LIT) or_return

	if len(t.text) == 0 {
		append(s.errors, ParseError{span = t.span, message = strings.clone("empty integer literal")})
		return nil, false
	}

	res: u128 = 0
	base: u128 = 8 if t.text[0] == '0' else 10

	for i in 0 ..< len(t.text) {
		if t.text[i] < '0' || t.text[i] > '9' {
			append(
				s.errors,
				ParseError {
					span = {t.span.start + i, t.span.start + i + 1},
					message = strings.clone("bad int literal character"),
				},
			)
			return nil, false
		}

		res = res * base + u128(t.text[i] - '0')
	}

	MAX_U64 :: u128(~u64(0))
	if res > MAX_U64 {
		append(
			s.errors,
			ParseError{span = t.span, message = strings.clone("integer constant overflows 64 bit unsinged integer")},
		)
		// Non fatal
		res = 0
	}

	return ast.make(u64(res), t.span), true
}

@(private)
parse_def :: proc(s: ^ParserState) -> (def: ^ast.Def, success: bool) {
	name := parse_name(s) or_return

	#partial switch token := peek_token(s) or_else {}; token.kind {
	case .SEMI:
		// name ;
		discard_token(s) // ;
		def := new(ast.VarDef)
		def.concrete_def = def
		def.concrete_node = def
		def.name = name
		def.span = tokenizer.span_combine(name.span, token.span)
		return def, true

	case .BRACKET_L:
		// name [ constant? ] (ival (,ival)*)? ;
		discard_token(s) // [

		vec_len: ^ast.IntExpr = nil
		if t, ok := peek_token(s); ok && t.kind != .BRACKET_R {
			vec_len = parse_int(s) or_return
		}
		take_token(s, .BRACKET_R) or_return

		def := parse_var_def_tail(s, name, vec_len) or_return
		return def, true

	case .PAREN_L:
		// name ( args ) stmt

		args: [dynamic]^ast.NameExpr
		defer if !success {
			for name in args {
				ast.destroy(name)
			}
			delete(args)
		}

		next := peek_token(s) or_return
		if next.kind != .PAREN_R {
			// read args ident (, ident)*
			append(&args, parse_name(s) or_return)

			for (peek_token(s) or_else {}).kind == .COMMA {
				discard_token(s) // ,
				append(&args, parse_name(s) or_return)
			}
		}

		take_token(s, .PAREN_R) or_return
		stmt := parse_stmt(s) or_return

		def := ast.FuncDef {
			name = {FuncDef = name.span, FuncDef = strings.clone(name.data)},
			body = new_clone(stmt),
			args = args[:],
		}

		append(s.dst, ast.Definition{span = span.combine(name.span, stmt.span), data = def})

		return true
	case:
		// name (ival (,ival)*)? ;
		def := parse_var_def_tail(s, name, {}) or_return
		append(s.dst, def)
		return true
	}
}

parse_var_def_tail :: proc(
	s: ^ParserState,
	name: ^ast.NameExpr,
	vec_len: ^ast.IntExpr,
) -> (
	res: ^ast.VarDef,
	success: bool,
) {
	if p, ok := (peek_token(s) or_else {}).data.(tokenizer.Punct); (ok && p == tokenizer.Punct.SEMI) {
		t, _ := take_token(s)
		return ast.Definition {
				span = span.combine(name.span, t.span),
				data = ast.VarDef{name = {span = name.span, data = strings.clone(name.data)}, size = vec_len},
			},
			true
	}
	V :: span.WithSpan(ast.IVal)

	vals: [dynamic]V
	defer if !success {
		for v in vals {
			name := v.data.(ast.Name) or_continue
			delete(name)
		}
		delete(vals)
	}

	loop: for {
		next, ok := peek_token(s)
		if !ok {
			append(s.errors, ParseError{span = span.EOF, message = strings.clone("expected integer value, found EOF")})
			return {}, false
		}

		#partial switch t in next.data {
		case tokenizer.IntLit:
			take_token(s)
			append(&vals, V{span = next.span, data = u64(t)})
		case tokenizer.Ident:
			take_token(s)
			append(&vals, V{span = next.span, data = strings.clone(t)})
		case:
			sb := strings.builder_make()
			strings.write_string(&sb, "expected integer value, found ")
			tokenizer.write_token_string(&sb, next.data)
			append(s.errors, ParseError{span = next.span, message = strings.to_string(sb)})
			return {}, false
		}

		punct := take_punct(s) or_return
		#partial switch punct.data {
		case .SEMI: break loop
		case .COMMA: take_token(s)
		case:
			sb := strings.builder_make()
			strings.write_string(&sb, "expected ',' or ';', found ")
			tokenizer.write_token_string(&sb, punct.data)
			append(s.errors, ParseError{span = punct.span, message = strings.to_string(sb)})
			return {}, false
		}
	}

	semi, _ := take_punct(s, tokenizer.Punct.SEMI)
	return ast.Definition {
			span = span.combine(name.span, semi.span),
			data = ast.VarDef {
				name = {span = name.span, data = strings.clone(name.data)},
				size = vec_len,
				vals = vals[:],
			},
		},
		true
}

@(private)
parse_stmt :: proc(s: ^ParserState) -> (ast.Statement, bool) {
	next, ok := peek_token(s)
	if !ok {
		append(s.errors, ParseError{span = span.EOF, message = strings.clone("expected statement, found EOF")})
		return {}, false
	}

	#partial switch t in next.data {
	case tokenizer.Keyword: #partial switch t {
			case .IF:
			case .WHILE:
			case .SWITCH:
			case .GOTO:
			case .RETURN:
			case .EXTRN:
			case .AUTO:
			}
	case tokenizer.Punct: #partial switch t {
			case .CURLY_L:
			}
	case tokenizer.Ident:
	// Label,
	}

	// ExprStatement,

	return {}, false
}

@(private)
parse_if :: proc(s: ^ParserState) -> (result: span.WithSpan(ast.If), success: bool) {
	// if ( expr ) statement (else statement)
	if_keyword := take_keyword(s, .IF) or_return
	take_punct(s, .PAREN_L) or_return
	cond := parse_expr(s) or_return
	take_punct(s, .PAREN_R) or_return
	true_statement := parse_stmt(s) or_return

	false_statement: ast.Statement

	if kw, ok := (peek_token(s) or_else {}).data.(tokenizer.Keyword); ok && kw == .ELSE {
		// else statement
		take_token(s)
		false_statement = parse_stmt(s) or_return
	}

	false_ptr: ^ast.Statement
	if false_statement.data != nil {
		false_ptr = new_clone(false_statement)
	}
	true_ptr: ^ast.Statement = new_clone(true_statement)

	data := ast.If {
		cond = new_clone(cond),
		// true_branch  = true_ptr,
		// false_branch = false_ptr,
	}

	ASD: typeid = type_of(data.then_stmt)

	return span.WithSpan(ast.If){span = span.combine(if_keyword.span, {}), data = data}, true
}

@(private)
parse_expr :: proc(s: ^ParserState) -> (ast.Expression, bool) {
	unimplemented()
}
