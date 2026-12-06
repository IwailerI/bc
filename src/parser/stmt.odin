package parser

import "core:slice"

import "src:ast"
import "src:tokenizer"

@(private)
parse_stmt :: proc(s: ^ParserState) -> (stmt: ^ast.Stmt, success: bool) {
	next, ok := peek_token(s)
	if !ok {
		push_error(s, UnexpectedEOFError{})
		return {}, false
	}

	#partial switch next.kind {
	case .SEMI:
		// null statement
		t, _ := take_token(s) // ;
		return make_null_stmt(t.span), true

	case .IF:
		kw, _ := take_token(s) // if
		take_token(s, .PAREN_L) or_return

		cond := parse_expr(s) or_return
		defer if !success {
			ast.destroy(cond)
		}

		take_token(s, .PAREN_R) or_return

		then_branch := parse_stmt(s) or_return
		defer if !success {
			ast.destroy(then_branch)
		}

		last_span := then_branch.span

		else_branch: ^ast.Stmt
		if next_is(s, .ELSE) {
			discard_token(s) // else
			else_branch = parse_stmt(s) or_return
			last_span = else_branch.span
		}

		res := new(ast.IfStmt)
		res^ = {
			cond      = cond,
			then_stmt = then_branch,
			else_stmt = else_branch,
			span      = tokenizer.span_combine(kw.span, last_span),
		}
		ast.init(res)

		return res, true

	case .WHILE:
		kw, _ := take_token(s) // while
		take_token(s, .PAREN_L)

		cond := parse_expr(s) or_return
		defer if !success {
			ast.destroy(cond)
		}

		take_token(s, .PAREN_R)

		body := parse_stmt(s) or_return

		res := new(ast.WhileStmt)
		res^ = {
			cond = cond,
			body = body,
			span = tokenizer.span_combine(kw.span, body.span),
		}
		ast.init(res)

		return res, true

	case .GOTO:
		kw, _ := take_token(s) // goto

		label := parse_name(s) or_return
		defer if !success {
			ast.destroy(label)
		}

		semi := take_token(s, .SEMI) or_return

		res := new(ast.GotoStmt)
		res^ = {
			label = label,
			span  = tokenizer.span_combine(kw.span, semi.span),
		}
		ast.init(res)

		return res, true

	case .RETURN:
		kw, _ := take_token(s) // return

		if (peek_token(s) or_else {}).kind == .SEMI {
			semi, _ := take_token(s)
			res := new(ast.ReturnStmt)
			res^ = {
				span = tokenizer.span_combine(kw.span, semi.span),
			}
			ast.init(res)

			return res, true
		}

		expr := parse_expr(s) or_return
		defer if !success {
			ast.destroy(expr)
		}

		semi := take_token(s, .SEMI) or_return

		res := new(ast.ReturnStmt)
		res^ = {
			val  = expr,
			span = tokenizer.span_combine(kw.span, semi.span),
		}
		ast.init(res)

		return res, true

	case .CURLY_L:
		// compound statement
		open, _ := take_token(s) // {

		stmts: [dynamic]^ast.Stmt
		defer if !success {
			for stmt in stmts {
				ast.destroy(stmt)
			}
			delete(stmts)
		}

		for {
			if next := peek_token(s) or_return; next.kind == .CURLY_R {
				break
			}

			stmt := parse_stmt(s) or_return
			append(&stmts, stmt)
		}

		close, _ := take_token(s) // }

		res := new(ast.CompoundStmt)
		res^ = {
			body = stmts[:],
			span = tokenizer.span_combine(open.span, close.span),
		}
		ast.init(res)

		return res, true

	case .EXTRN:
		kw, _ := take_token(s) // extrn

		names: [dynamic]^ast.NameExpr
		defer if !success {
			for name in names {
				ast.destroy(name)
			}
			delete(names)
		}

		first := parse_name(s) or_return
		append(&names, first)

		for {
			if !next_is(s, .COMMA) {
				break
			}

			discard_token(s) // ,
			name := parse_name(s) or_return
			append(&names, name)
		}

		semi := take_token(s, .SEMI) or_return

		res := new(ast.ExternDeclStmt)
		res^ = {
			decls = names[:],
			span  = tokenizer.span_combine(kw.span, semi.span),
		}
		ast.init(res)

		return res, true

	case .AUTO:
		kw, _ := take_token(s) // auto

		parse_decl :: proc(s: ^ParserState) -> (decl: ^ast.AutoDecl, success: bool) {
			name := parse_name(s) or_return
			size := parse_int(s, silent = true) or_else nil

			res := new(ast.AutoDecl)
			res^ = {
				name = name,
				size = size,
				span = name.span if size == nil else tokenizer.span_combine(name.span, size.span),
			}
			ast.init(res)

			return res, true

		}

		first := parse_decl(s) or_return

		decls: [dynamic]^ast.AutoDecl
		defer if !success {
			for decl in decls {
				ast.destroy(decl)
			}
			delete(decls)
		}

		append(&decls, first)

		for next_is(s, .COMMA) {
			discard_token(s) // ,
			append(&decls, parse_decl(s) or_return)
		}

		semi := take_token(s, .SEMI) or_return

		res := new(ast.AutoDeclStmt)
		res^ = {
			decls = decls[:],
			span  = tokenizer.span_combine(kw.span, semi.span),
		}
		ast.init(res)

		return res, true

	case .SWITCH:
		kw, _ := take_token(s) // switch
		val := parse_expr(s) or_return
		defer if !success {
			ast.destroy(val)
		}

		if !next_is(s, .CURLY_L) {
			// no-op switch
			stmt := parse_stmt(s) or_return
			span := stmt.span
			ast.destroy(stmt)

			res := new(ast.SwitchStmt)
			res^ = {
				val  = val,
				span = tokenizer.span_combine(kw.span, span),
			}
			ast.init(res)

			return res, true
		}

		discard_token(s) // {

		last_case: ^ast.Case
		stmts: [dynamic]^ast.Stmt
		cases: [dynamic]^ast.Case
		defer delete(stmts)
		defer delete(cases)
		defer if !success {
			ast.destroy(last_case)

			for c in cases {
				ast.destroy(c)
			}
			delete(cases)

			for stmt in stmts {
				ast.destroy(stmt)
			}
		}

		combine_stmts :: proc(stmts: []^ast.Stmt, null_span: tokenizer.Span) -> ^ast.Stmt {
			switch len(stmts) {
			case 0: return make_null_stmt(null_span)
			case 1: return stmts[0]
			case:
				compound := new(ast.CompoundStmt)
				compound.body = slice.clone(stmts[:])
				ast.init(compound)
				return compound
			}
		}

		for !next_is(s, .CURLY_R) {
			if next_is(s, .CASE) {
				// new case, flush previous statements
				if last_case == nil {
					for stmt in stmts {
						ast.destroy(stmt)
					}
				} else {
					null_span := tokenizer.Span{last_case.span.end, last_case.span.end}
					last_case.body = combine_stmts(stmts[:], null_span)
					append(&cases, last_case)
				}

				clear(&stmts)

				kw, _ := take_token(s)
				val := parse_int(s) or_return
				colon := take_token(s, .COLON) or_return

				last_case = new(ast.Case)
				last_case^ = {
					val  = val,
					span = tokenizer.span_combine(kw.span, colon.span),
				}
				ast.init(last_case)

			} else {
				stmt := parse_stmt(s) or_return
				append(&stmts, stmt)
			}
		}

		if last_case == nil {
			for stmt in stmts {
				ast.destroy(stmt)
			}
		} else {
			null_span := tokenizer.Span{last_case.span.end, last_case.span.end}
			last_case.body = combine_stmts(stmts[:], null_span)
			append(&cases, last_case)
		}

		closing := take_token(s, .CURLY_R) or_return

		res := new(ast.SwitchStmt)
		res^ = {
			val   = val,
			cases = cases[:],
			span  = tokenizer.span_combine(kw.span, closing.span),
		}
		ast.init(res)

		return res, true

	case:
		if next2, ok := peek_tokens(s, 2); ok && next2[0].kind == .IDENT && next2[1].kind == .COLON {
			// label
			name := parse_name(s) or_return
			defer if !success {
				ast.destroy(name)
			}

			colon := take_token(s, .COLON) or_return

			res := new(ast.LabelStmt)
			res^ = {
				label = name,
				span  = tokenizer.span_combine(name.span, colon.span),
			}
			ast.init(res)

			return res, true
		}

		// implicit stmt
		expr := parse_expr(s) or_return
		defer if !success {
			ast.destroy(expr)
		}

		semi := take_token(s, .SEMI) or_return

		res := new(ast.ImplicitStmt)
		res^ = {
			val  = expr,
			span = expr.span,
		}
		ast.init(res)

		return res, true

	}
}
