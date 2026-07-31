package parser

import "ast"
import "core:log"
import "tokenizer"

@(private)
parse_def :: proc(s: ^ParserState) -> (def: ^ast.Def, success: bool) {
	if at_eof(s) {
		return nil, false
	}

	name := parse_name(s) or_return

	#partial switch token := peek_token(s) or_else {}; token.kind {
	case .SEMI:
		// name ;
		discard_token(s) // ;

		def := new(ast.VarDef)
		def^ = {
			name = name,
			span = tokenizer.span_combine(name.span, token.span),
		}
		ast.init(def)

		return def, true

	case .BRACKET_L:
		// name [ constant? ] (ival (,ival)*)? ;
		discard_token(s) // [

		vec_len: ^ast.IntExpr = nil
		if t, ok := peek_token(s); ok && t.kind != .BRACKET_R {
			vec_len = parse_int(s) or_return
		}
		take_token(s, .BRACKET_R) or_return

		vals, vals_span := parse_ival_list(s) or_return
		def := new(ast.VarDef)
		def^ = {
			span = tokenizer.span_combine(name.span, vals_span),
			name = name,
			vals = vals,
			size = vec_len,
		}
		ast.init(def)

		return def, true

	case .PAREN_L:
		// name ( args ) stmt
		discard_token(s) // (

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

			for next_is(s, .COMMA) {
				discard_token(s) // ,
				append(&args, parse_name(s) or_return)
			}
		}

		take_token(s, .PAREN_R) or_return
		stmt := parse_stmt(s) or_return

		def := new(ast.FuncDef)
		def^ = {
			name = name,
			body = stmt,
			args = args[:],
		}
		ast.init(def)

		return def, true

	case:
		// name (ival (,ival)*)? ;
		vals, vals_span := parse_ival_list(s) or_return

		def := new(ast.VarDef)
		def^ = {
			name = name,
			vals = vals,
			span = tokenizer.span_combine(vals_span, name.span),
		}
		ast.init(def)

		return def, true
	}
}

// parse_ival_list parses `(ival ,)* ;`
@(private)
parse_ival_list :: proc(s: ^ParserState) -> (res: []ast.IVal, span: tokenizer.Span, success: bool) {
	if next_is(s, .SEMI) {
		t, _ := take_token(s)
		return nil, t.span, true
	}

	vals: [dynamic]ast.IVal
	defer if !success {
		for v in vals {
			ast.destroy(v)
		}
		delete(vals)
	}

	loop: for {
		next, ok := peek_token(s)
		if !ok {
			push_error(s, UnexpectedEOFError{})
			return {}, {}, false
		}

		#partial switch next.kind {
		case .INT_LIT, .CHAR_LIT:
			val := parse_int(s) or_return
			append(&vals, val)
			span = tokenizer.span_combine(span, val.span)
		case .IDENT:
			val := parse_name(s) or_return
			append(&vals, val)
			span = tokenizer.span_combine(span, val.span)
		case:
			push_error(s, WrongTokenError{got = next, want = {.INT_LIT, .CHAR_LIT, .IDENT}})
			return {}, {}, false
		}

		punct := peek_token(s) or_return
		#partial switch punct.kind {
		case .SEMI: break loop
		case .COMMA: take_token(s)
		case:
			push_error(s, WrongTokenError{got = punct, want = {.SEMI, .COMMA}})
			return {}, {}, false
		}
	}

	semi, _ := take_token(s, .SEMI)
	span = tokenizer.span_combine(span, semi.span)
	return vals[:], span, true
}
