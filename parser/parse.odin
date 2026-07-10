package parser

import "ast"
import "core:fmt"
import "core:strings"
import "span"
import "tokenizer"

ParseError :: struct {
	span:    span.Span,
	message: string,
}

parse :: proc(dst: ^[dynamic]ast.Definition, errors: ^[dynamic]ParseError, tokens: []tokenizer.Token) {  }

@(private)
ParserState :: struct {
	src:    []tokenizer.Token,
	dst:    ^[dynamic]ast.Definition,
	errors: ^[dynamic]ParseError,
}

@(private)
take_token :: proc(s: ^ParserState, noun := "token") -> (tokenizer.Token, bool) {
	if len(s.src) == 0 {
		append(s.errors, ParseError{span = span.EOF, message = fmt.aprintf("expected %s, found EOF", noun)})
		return {}, false
	}

	res := s.src[0]
	s.src = s.src[1:]

	return res, true
}

@(private)
take_ident :: proc(s: ^ParserState) -> (span.WithSpan(tokenizer.Ident), bool) {
	if len(s.src) == 0 {
		append(s.errors, ParseError{span = span.EOF, message = strings.clone("expected name, found EOF")})
		return {}, false
	}

	name, ok := s.src[0].data.(tokenizer.Ident)
	if !ok {
		sb := strings.builder_make()
		strings.write_string(&sb, "expected name, found ")
		tokenizer.write_token_string(&sb, s.src[0].data)
		append(s.errors, ParseError{span = s.src[0].span, message = strings.to_string(sb)})
		return {}, false
	}
	span := s.src[0].span
	s.src = s.src[1:]

	return {data = name, span = span}, true
}

@(private)
take_punct :: proc(s: ^ParserState, p: tokenizer.Punct = nil) -> (span.WithSpan(tokenizer.Punct), bool) {
	want := "punctuation"
	if p != nil {
		want = tokenizer.PUNCT_STRING[p]
	}

	if len(s.src) == 0 {
		append(s.errors, ParseError{span = span.EOF, message = fmt.aprintf("expected %s, found EOF", want)})
		return {}, false
	}

	punct, ok := s.src[0].data.(tokenizer.Punct)
	if !ok || (p != nil && punct != p) {
		sb := strings.builder_make()
		fmt.sbprintf(&sb, "expected %s, found ", want)
		tokenizer.write_token_string(&sb, s.src[0].data)
		append(s.errors, ParseError{span = s.src[0].span, message = strings.to_string(sb)})
		return {}, false
	}

	span := s.src[0].span
	s.src = s.src[1:]

	return {span = span, data = punct}, true
}

@(private)
take_keyword :: proc(s: ^ParserState, k: tokenizer.Keyword = nil) -> (span.WithSpan(tokenizer.Keyword), bool) {
	want := "keyword"
	if k != nil {
		want = tokenizer.KEYWORD_STRING[k]
	}

	if len(s.src) == 0 {
		append(s.errors, ParseError{span = span.EOF, message = fmt.aprintf("expected %s, found EOF", want)})
		return {}, false
	}

	keyword, ok := s.src[0].data.(tokenizer.Keyword)
	if !ok || (k != nil && keyword != k) {
		sb := strings.builder_make()
		fmt.sbprintf(&sb, "expected %s, found ", want)
		tokenizer.write_token_string(&sb, s.src[0].data)
		append(s.errors, ParseError{span = s.src[0].span, message = strings.to_string(sb)})
		return {}, false
	}

	span := s.src[0].span
	s.src = s.src[1:]

	return {span = span, data = keyword}, true
}

@(private)
peek_token :: proc(s: ^ParserState) -> (tokenizer.Token, bool) {
	if len(s.src) == 0 {
		return {}, false
	}
	return s.src[0], true
}

@(private)
is_punct :: proc(td: tokenizer.TokenData, punct: tokenizer.Punct) -> bool {
	#partial switch v in td {
	case tokenizer.Punct: return v == punct
	case: return false
	}
}

@(private)
parse_def :: proc(s: ^ParserState) -> (success: bool) {
	name := take_ident(s) or_return

	#partial switch n := peek_token(s) or_else {}; n.data.(tokenizer.Punct) or_else tokenizer.Punct.INVALID {
	case .SEMI:
		// name ;
		semi, _ := take_token(s)
		append(
			s.dst,
			ast.Definition {
				span = span.combine(semi.span, name.span),
				data = ast.VarDef{name = {span = name.span, data = strings.clone(name.data)}},
			},
		)

		return true
	case .BRACKET_L:
		// name [ constant? ] (ival (,ival)*)? ;
		take_punct(s, tokenizer.Punct.BRACKET_L) or_return

		vec_len: span.WithSpan(u64)

		// TODO: handle overflown int token
		if l, hasLen := (peek_token(s) or_else {}).data.(tokenizer.IntLit); hasLen {
			t, _ := take_token(s)

			vec_len = {
				span = t.span,
				data = u64(l),
			}
		}

		take_punct(s, tokenizer.Punct.BRACKET_R) or_return

		def := parse_var_def(s, name, vec_len) or_return
		append(s.dst, def)
		return true
	case .PAREN_L:
		// name ( args ) stmt

		Arg :: span.WithSpan(ast.Name)

		args: [dynamic]Arg
		defer if !success {
			for s in args {
				delete(s.data)
			}
			delete(args)
		}

		next := peek_token(s) or_return
		if !is_punct(next.data, .BRACKET_R) {
			// read args ident (, ident)*

			first := take_ident(s) or_return
			append(&args, Arg{span = first.span, data = strings.clone(first.data)})

			for is_punct((peek_token(s) or_else {}).data, .COMMA) {
				take_token(s)
				name := take_ident(s) or_return
				name.data = strings.clone(name.data)
				append(&args, name)
			}
		}

		take_punct(s, .PAREN_R) or_return
		stmt := parse_stmt(s) or_return

		def := ast.FunctionDef {
			name = {span = name.span, data = strings.clone(name.data)},
			body = new_clone(stmt),
			args = args[:],
		}

		append(s.dst, ast.Definition{span = span.combine(name.span, stmt.span), data = def})

		return true
	case:
		// name (ival (,ival)*)? ;
		def := parse_var_def(s, name, {}) or_return
		append(s.dst, def)
		return true
	}
}

parse_var_def :: proc(
	s: ^ParserState,
	name: span.WithSpan(tokenizer.Ident),
	vec_len: span.WithSpan(u64),
) -> (
	res: ast.Definition,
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

	ASD: typeid = type_of(data.true_branch)

	return span.WithSpan(ast.If){span = span.combine(if_keyword.span, {}), data = data}, true
}

@(private)
parse_expr :: proc(s: ^ParserState) -> (ast.Expression, bool) {
	unimplemented()
}
