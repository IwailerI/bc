package parser

import "core:slice"

import "src:ast"
import "src:tokenizer"

@(private)
parse_expr :: proc(s: ^ParserState) -> (expr: ^ast.Expr, success: bool) {
	TernaryCondition :: ^ast.Expr
	Op :: union {
		ast.BinOp,
		TernaryCondition,
	}

	parse_atom :: proc(s: ^ParserState) -> (expr: ^ast.Expr, success: bool) {
		Call :: []^ast.Expr
		Index :: ^ast.Expr
		Pos :: struct {}
		UnaryOp :: union {
			ast.UnaryOp,
			Pos,
			Call,
			Index,
		}

		Op :: struct {
			op:   UnaryOp,
			span: tokenizer.Span,
		}

		// higher = tighter binding
		unop_prec :: proc(o: Op) -> int {
			switch o in o.op {
			case ast.UnaryOp: switch o {
					case .DEREF: return 0
					case .REF: return -1
					case .NEG: return -2
					case .NOT: return -3
					case .PRE_INC: return -4
					case .PRE_DEC: return -4
					case .POST_INC: return -5
					case .POST_DEC: return -5
					}
			case Pos: return -2 // same as neg
			case Call: return 101
			case ^ast.Expr: return 102
			}

			unreachable()
		}

		// last elem = first eligible to combine
		prefix_ops := make([dynamic]Op, s.scratch_alloc)
		defer delete(prefix_ops)

		// parse prefix
		loop: for {
			#partial switch next := peek_token(s) or_return; next.kind {
			case .INC:
				append(&prefix_ops, Op{ast.UnaryOp.PRE_INC, next.span})
				discard_token(s)
			case .DEC:
				append(&prefix_ops, Op{ast.UnaryOp.PRE_DEC, next.span})
				discard_token(s)
			case .NOT:
				append(&prefix_ops, Op{ast.UnaryOp.NOT, next.span})
				discard_token(s)
			case .MUL:
				append(&prefix_ops, Op{ast.UnaryOp.DEREF, next.span})
				discard_token(s)
			case .AND:
				append(&prefix_ops, Op{ast.UnaryOp.REF, next.span})
				discard_token(s)
			case .SUB:
				append(&prefix_ops, Op{ast.UnaryOp.NEG, next.span})
				discard_token(s)
			case .ADD:
				// not standard
				append(&prefix_ops, Op{Pos{}, next.span})
				discard_token(s)
			case: break loop
			}
		}

		// parse atom
		#partial switch next := peek_token(s) or_return; next.kind {
		case .IDENT: expr = parse_name(s) or_return
		case .INT_LIT, .CHAR_LIT: expr = parse_int(s) or_return
		case .STRING_LIT: expr = parse_string(s) or_return
		case .PAREN_L:
			// ( expr )
			l := take_token(s) or_return // (
			inner := parse_expr(s) or_return
			r := take_token(s, .PAREN_R) or_return // )
			inner.span = tokenizer.span_combine(l.span, r.span)
			expr = inner
		case:
			WANT :: bit_set[tokenizer.Kind]{.IDENT, .INT_LIT, .CHAR_LIT, .STRING_LIT, .PAREN_L}
			push_error(s, WrongTokenError{got = next, want = WANT})
			return {}, false
		}

		// first elem = first eligible to combine
		suffix_ops := make([dynamic]Op, s.scratch_alloc)
		defer delete(suffix_ops)

		// parse suffix
		loop2: for {
			#partial switch next := peek_token(s) or_break; next.kind {
			case .INC:
				append(&suffix_ops, Op{ast.UnaryOp.POST_INC, next.span})
				discard_token(s)
			case .DEC:
				append(&suffix_ops, Op{ast.UnaryOp.POST_DEC, next.span})
				discard_token(s)
			case .BRACKET_L:
				// index
				l, _ := take_token(s) // [
				expr := parse_expr(s) or_return
				r := take_token(s, .BRACKET_R) or_return
				append(&suffix_ops, Op{expr, tokenizer.span_combine(l.span, r.span)})
			case .PAREN_L:
				// function call
				l, _ := take_token(s) // (
				if next_is(s, .PAREN_R) {
					// ( )
					r, _ := take_token(s) // )
					append(&suffix_ops, Op{Call(nil), tokenizer.span_combine(l.span, r.span)})
					continue
				}

				args := make([dynamic]^ast.Expr, s.scratch_alloc)
				defer delete(args)

				append(&args, parse_expr(s) or_return)

				for !next_is(s, .PAREN_R) {
					take_token(s, .COMMA) or_return
					append(&args, parse_expr(s) or_return)
				}

				r, _ := take_token(s) // )

				append(&suffix_ops, Op{Call(slice.clone(args[:], s.alloc)), tokenizer.span_combine(l.span, r.span)})
			case: break loop2
			}
		}

		add_op :: proc(s: ^ParserState, expr: ^ast.Expr, v: Op) -> ^ast.Expr {
			switch op in v.op {
			case Pos: // noop
					return expr
			case ast.UnaryOp:
				next := new(ast.UnaryOpExpr, s.alloc)
				next^ = {
					val  = expr,
					op   = op,
					span = tokenizer.span_combine(expr.span, v.span),
				}
				ast.init(next)
				return next
			case Call:
				next := new(ast.CallExpr, s.alloc)
				next^ = {
					f    = expr,
					args = op,
					span = tokenizer.span_combine(expr.span, v.span),
				}
				ast.init(next)
				return next
			case Index:
				next := new(ast.BinOpExpr, s.alloc)
				next^ = {
					lhs  = expr,
					rhs  = op,
					op   = .INDEX,
					span = tokenizer.span_combine(expr.span, v.span),
				}
				ast.init(next)
				return next
			}

			unreachable()
		}

		slice.reverse(suffix_ops[:])
		for len(prefix_ops) > 0 && len(suffix_ops) > 0 {
			pp := unop_prec(prefix_ops[len(prefix_ops) - 1])
			sp := unop_prec(suffix_ops[len(suffix_ops) - 1])

			val: Op
			if pp > sp {
				val = pop(&prefix_ops)
			} else {
				val = pop(&suffix_ops)
			}

			expr = add_op(s, expr, val)
		}

		#reverse for v in prefix_ops {
			expr = add_op(s, expr, v)
		}

		#reverse for v in suffix_ops {
			expr = add_op(s, expr, v)
		}

		return expr, true
	}

	parse_op :: proc(s: ^ParserState) -> (op: Op, success: bool) {
		should_take_token := true
		defer if success && should_take_token {
			discard_token(s)
		}
		#partial switch t := peek_token(s) or_return; t.kind {
		case .OR: return .OR, true
		case .AND: return .AND, true
		case .EQ: return .EQ, true
		case .NEQ: return .NEQ, true
		case .GT: return .GT, true
		case .LT: return .LT, true
		case .GE: return .GE, true
		case .LE: return .LE, true
		case .SHIFT_L: return .SHIFT_L, true
		case .SHIFT_R: return .SHIFT_R, true
		case .SUB: return .SUB, true
		case .ADD: return .ADD, true
		case .MUL: return .MUL, true
		case .DIV: return .DIV, true
		case .MOD: return .MOD, true
		case .ASSIGN: return .ASSIGN, true
		case .ASSIGN_OR: return .ASSIGN_OR, true
		case .ASSIGN_AND: return .ASSIGN_AND, true
		case .ASSIGN_EQ: return .ASSIGN_EQ, true
		case .ASSIGN_NEQ: return .ASSIGN_NEQ, true
		case .ASSIGN_LT: return .ASSIGN_LT, true
		case .ASSIGN_LE: return .ASSIGN_LE, true
		case .ASSIGN_GT: return .ASSIGN_GT, true
		case .ASSIGN_GE: return .ASSIGN_GE, true
		case .ASSIGN_SHIFT_L: return .ASSIGN_SHIFT_L, true
		case .ASSIGN_SHIFT_R: return .ASSIGN_SHIFT_R, true
		case .ASSIGN_ADD: return .ASSIGN_ADD, true
		case .ASSIGN_SUB: return .ASSIGN_SUB, true
		case .ASSIGN_MOD: return .ASSIGN_MOD, true
		case .ASSIGN_MUL: return .ASSIGN_MUL, true
		case .ASSIGN_DIV: return .ASSIGN_DIV, true
		case .CONDITIONAL:
			discard_token(s) // ?
			// ternary
			cond := parse_expr(s) or_return
			take_token(s, .COLON) or_return

			should_take_token = false
			return cond, true
		case: return {}, false
		}
	}

	Precedence :: enum {
		FIRST,
		// v Bound tightly (first) v
		MUL = 0,
		ADD,
		SHIFT,
		REL,
		EQ,
		AND,
		OR,
		COND,
		ASSIGN,
		// ^ Bound loosely (last) ^
		LAST,
	}
	right_associativity := bit_set[Precedence]{.ASSIGN, .COND}
	get_precedence :: proc(op: Op) -> Precedence {
		ensure(op != nil)
		ensure(op != .INDEX)

		switch op in op {
		case ast.BinOp: switch op {
				case .MUL, .DIV, .MOD: return .MUL
				case .ADD, .SUB: return .ADD
				case .SHIFT_L, .SHIFT_R: return .SHIFT
				case .LT, .LE, .GT, .GE: return .REL
				case .EQ, .NEQ: return .EQ
				case .AND: return .AND
				case .OR: return .OR
				case .ASSIGN,
					 .ASSIGN_MUL,
					 .ASSIGN_DIV,
					 .ASSIGN_MOD,
					 .ASSIGN_ADD,
					 .ASSIGN_SUB,
					 .ASSIGN_SHIFT_L,
					 .ASSIGN_SHIFT_R,
					 .ASSIGN_LT,
					 .ASSIGN_LE,
					 .ASSIGN_GT,
					 .ASSIGN_GE,
					 .ASSIGN_EQ,
					 .ASSIGN_NEQ,
					 .ASSIGN_AND,
					 .ASSIGN_OR:
					return .ASSIGN
				case .INDEX: unreachable()
				}
		case ^ast.Expr: return .COND
		}

		unreachable()
	}

	collapse_operator :: proc(s: ^ParserState, lhs, rhs: ^ast.Expr, op: Op, reverse: bool) -> ^ast.Expr {
		lhs := lhs
		rhs := rhs
		if reverse {
			lhs, rhs = rhs, lhs
		}
		switch op in op {
		case TernaryCondition:
			res := new(ast.ConditionalExpr, s.alloc)
			res^ = {
				cond     = lhs,
				then_val = op,
				else_val = rhs,
				span     = tokenizer.span_combine(lhs.span, rhs.span),
			}
			ast.init(res)

			return res
		case ast.BinOp:
			res := new(ast.BinOpExpr, s.alloc)
			res^ = {
				lhs  = lhs,
				rhs  = rhs,
				op   = op,
				span = tokenizer.span_combine(lhs.span, rhs.span),
			}
			ast.init(res)

			return res
		case: panic("nil op")
		}
	}

	atoms := make([dynamic]^ast.Expr, s.scratch_alloc)
	defer delete(atoms)

	ops := make([dynamic]Op, s.scratch_alloc)
	defer delete(ops)

	append(&atoms, parse_atom(s) or_return)
	for {
		append(&ops, parse_op(s) or_break)
		append(&atoms, parse_atom(s) or_return)
	}

	ensure(len(atoms) == len(ops) + 1)

	for prec in Precedence.FIRST ..< Precedence.LAST {
		if len(ops) == 0 {
			break
		}

		if prec in right_associativity {
			slice.reverse(ops[:])
			slice.reverse(atoms[:])
		}

		for i := 0; i < len(ops); i += 1 {
			if get_precedence(ops[i]) > prec {
				continue
			}

			// collapse this operator
			atoms[i + 1] = collapse_operator(s, atoms[i], atoms[i + 1], ops[i], reverse = prec in right_associativity)
			atoms[i] = nil
			ops[i] = nil
		}

		// scrub all nils
		written := 0
		for a in atoms {
			if a != nil {
				atoms[written] = a
				written += 1
			}
		}
		resize(&atoms, written)
		written = 0
		for op in ops {
			if op != nil {
				ops[written] = op
				written += 1
			}
		}
		resize(&ops, written)

		if prec in right_associativity {
			slice.reverse(ops[:])
			slice.reverse(atoms[:])
		}
	}

	ensure(len(atoms) == 1)
	ensure(len(ops) == 0)

	return atoms[0], true
}
