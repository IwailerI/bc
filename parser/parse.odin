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
peek_token :: proc(s: ^ParserState) -> (tokenizer.Token, bool) {
	if len(s.src) == 0 {
		return {}, false
	}
	return s.src[0], true
}

@(private)
is_punct :: proc(td: tokenizer.TokenData, punct: tokenizer.Punct) -> bool {
	switch v in td {
	case tokenizer.Punct: return v == punct
	case tokenizer.Keyword, tokenizer.IntLit, tokenizer.OverflownIntLit, tokenizer.Ident, tokenizer.StringLit:
	}
	return false
}

@(private)
sclone :: proc(s: $S/string) -> S {
	return S(strings.clone(string(s)))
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
				data = ast.VarDef{name = {span = name.span, data = sclone(ast.Name(name.data))}},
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
	case .PAREN_L: // name ( args ) stmt
			unimplemented()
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
				data = ast.VarDef{name = {span = name.span, data = sclone(ast.Name(name.data))}, size = vec_len},
			},
			true
	}
	V :: span.WithSpan(ast.IVal)

	vals: [dynamic]V
	defer if !success { delete(vals) }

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
			append(&vals, V{span = next.span, data = sclone(ast.Name(t))})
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
				name = {span = name.span, data = sclone(ast.Name(name.data))},
				size = vec_len,
				vals = vals[:],
			},
		},
		true
}
