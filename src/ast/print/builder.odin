#+private
package astprint

import "core:fmt"
import "core:strings"
import "src:ast"

PrintableToken :: union {
	Token,
	Error,
	Keyword,
	Punct,
	Operator,
	Whitespace,
	Ident,
}

Keyword :: distinct string
Punct :: distinct string
Operator :: distinct string
Error :: distinct string
Whitespace :: distinct string
Ident :: distinct string

push_tokens :: proc(dst: ^[dynamic]Token, ts: ..PrintableToken) {
	for token in ts {
		switch token in token {
		case Token: append(dst, Token{kind = token.kind, data = strings.clone(token.data)})
		case Error: append(dst, Token{kind = .ERROR, data = strings.clone(string(token))})
		case Keyword: append(dst, Token{kind = .KEYWORD, data = strings.clone(string(token))})
		case Punct: append(dst, Token{kind = .PUNCT, data = strings.clone(string(token))})
		case Operator: append(dst, Token{kind = .OPERATOR, data = strings.clone(string(token))})
		case Whitespace: append(dst, Token{kind = .NONE, data = strings.clone(string(token))})
		case Ident: append(dst, Token{kind = .NAME, data = strings.clone(string(token))})
		case nil:
		}
	}
}

emit_node :: proc(dst: ^[dynamic]Token, n: ^ast.Node, depth: int) {
	WS :: Whitespace
	NL :: WS("\n")
	SPACE :: WS(" ")

	indent :: proc(n: int) -> Whitespace {
		@(static, rodata)
		SPACES: [128]byte = ' '
		return Whitespace(transmute(string)SPACES[:clamp(n * 2, 0, len(SPACES))])
	}

	switch c in n.concrete_node {
	case nil: push_tokens(dst, Error("nil"))
	case ^ast.BadDef: push_tokens(dst, Error("bad_def"), NL)
	case ^ast.BadExpr: push_tokens(dst, Error("bad_expr"))
	case ^ast.BadStmt: push_tokens(dst, Error("bad_stmt"), NL)
	case ^ast.VarDef:
		push_tokens(dst, Keyword("var"), SPACE)
		emit_node(dst, c.name, depth + 1)

		if c.size != nil {
			push_tokens(dst, SPACE, Punct("["))
			emit_node(dst, c.size, depth + 1)
			push_tokens(dst, Punct("]"))
		}

		if len(c.vals) > 0 {
			push_tokens(dst, SPACE, Punct("="), SPACE)
			emit_ival(dst, c.vals[0], depth + 1)

			for v in c.vals[1:] {
				push_tokens(dst, Punct(","), SPACE)
				emit_ival(dst, v, depth + 1)
			}
		}

		push_tokens(dst, NL)
	case ^ast.FuncDef:
		push_tokens(dst, Keyword("func"), SPACE)
		emit_node(dst, c.name, depth + 1)
		push_tokens(dst, Punct("("))

		for arg, idx in c.args {
			if idx > 0 { push_tokens(dst, Punct(","), SPACE) }
			emit_node(dst, arg, depth + 1)
		}
		push_tokens(dst, Punct("):"), NL, indent(depth + 1))
		emit_node(dst, c.body, depth + 1)

	case ^ast.NameExpr: push_tokens(dst, Ident(c.name))
	case ^ast.IntExpr:
		buf: [32]byte
		push_tokens(dst, Token{data = fmt.bprint(buf[:], c.value), kind = .INT_LIT})
	case ^ast.StringExpr: push_tokens(dst, Token{data = fmt.aprintf("%q", c.data), kind = .STRING_LIT})
	case ^ast.CallExpr:
		push_tokens(dst, Keyword("call"), SPACE)
		emit_node(dst, c.f, depth + 1)

		if len(c.args) == 0 {
			push_tokens(dst, Punct("()"))
			return
		}

		push_tokens(dst, Punct("("), NL)
		for arg in c.args {
			push_tokens(dst, indent(depth + 1))
			emit_node(dst, arg, depth + 1)
			push_tokens(dst, Punct(","), NL)
		}
		push_tokens(dst, indent(depth), Punct(")"))
	case ^ast.ConditionalExpr:
		push_tokens(dst, Punct("("), SPACE)
		emit_node(dst, c.cond, depth + 1)
		push_tokens(dst, NL, indent(depth), Punct("?"), SPACE)
		emit_node(dst, c.then_val, depth + 1)
		push_tokens(dst, NL, indent(depth), Punct(":"), SPACE)
		emit_node(dst, c.else_val, depth + 1)
		push_tokens(dst, SPACE, Punct(")"))
	case ^ast.BinOpExpr:
		@(static, rodata)
		BINOP_STRING := [ast.BinOp]string {
			.INDEX          = "[]",
			.MUL            = "bin*",
			.DIV            = "/",
			.MOD            = "%",
			.ADD            = "bin+",
			.SUB            = "bin-",
			.SHIFT_L        = "<<",
			.SHIFT_R        = ">>",
			.LT             = "<",
			.LE             = "<=",
			.GT             = ">",
			.GE             = ">=",
			.EQ             = "==",
			.NEQ            = "!=",
			.AND            = "bin&",
			.OR             = "|",
			.ASSIGN         = "=",
			.ASSIGN_MUL     = "=*",
			.ASSIGN_DIV     = "=/",
			.ASSIGN_MOD     = "=%",
			.ASSIGN_ADD     = "=+",
			.ASSIGN_SUB     = "=-",
			.ASSIGN_SHIFT_L = "=<<",
			.ASSIGN_SHIFT_R = "=>>",
			.ASSIGN_LT      = "=<",
			.ASSIGN_LE      = "=<=",
			.ASSIGN_GT      = "=>",
			.ASSIGN_GE      = "=>=",
			.ASSIGN_EQ      = "===",
			.ASSIGN_NEQ     = "=!=",
			.ASSIGN_AND     = "=&",
			.ASSIGN_OR      = "=|",
		}
		push_tokens(dst, Punct("("), SPACE)
		emit_node(dst, c.lhs, depth + 1)
		push_tokens(dst, NL, indent(depth), Operator(BINOP_STRING[c.op]), SPACE)
		emit_node(dst, c.rhs, depth + 1)
		push_tokens(dst, SPACE, Punct(")"))
	case ^ast.UnaryOpExpr:
		@(static, rodata)
		UNOP_STRING := [ast.UnaryOp]string {
			.NEG      = "unary-",
			.NOT      = "!",
			.PRE_INC  = "prefx++",
			.PRE_DEC  = "prefix--",
			.POST_INC = "suffix++",
			.POST_DEC = "suffix--",
			.DEREF    = "unary*",
			.REF      = "unary&",
		}

		IS_SUFFIX :: bit_set[ast.UnaryOp]{.POST_INC, .POST_DEC}

		if c.op in IS_SUFFIX {
			push_tokens(dst, Punct("("), SPACE)
			emit_node(dst, c.val, depth + 1)
			push_tokens(dst, SPACE, Operator(UNOP_STRING[c.op]), SPACE, Punct(")"))
		} else {
			push_tokens(dst, Punct("("), SPACE, Operator(UNOP_STRING[c.op]), SPACE)
			emit_node(dst, c.val, depth + 1)
			push_tokens(dst, SPACE, Punct(")"))
		}
	case ^ast.CompoundStmt:
		if len(c.body) == 0 {
			push_tokens(dst, Punct("{}"), NL)
			return
		}
		push_tokens(dst, Punct("{"), NL)
		for stmt in c.body {
			push_tokens(dst, indent(depth + 1))
			emit_node(dst, stmt, depth + 1)
		}
		push_tokens(dst, indent(depth), Punct("}"), NL)
	case ^ast.IfStmt:
		push_tokens(dst, Keyword("if"), SPACE)
		emit_node(dst, c.cond, depth + 1)
		push_tokens(dst, Punct(":"), NL, indent(depth + 1))
		emit_node(dst, c.then_stmt, depth + 1)
		if c.else_stmt != nil {
			push_tokens(dst, indent(depth), Keyword("else"), Punct(":"), NL)
			emit_node(dst, c.else_stmt, depth + 1)
		}
	case ^ast.WhileStmt:
		push_tokens(dst, Keyword("while"), SPACE)
		emit_node(dst, c.cond, depth + 1)
		push_tokens(dst, Punct(":"), NL, indent(depth + 1))
		emit_node(dst, c.body, depth + 1)
	case ^ast.SwitchStmt:
		push_tokens(dst, Keyword("switch"), SPACE)
		emit_node(dst, c.val, depth + 1)

		if len(c.cases) == 0 {
			push_tokens(dst, SPACE, Punct("{}"), NL)
			return
		}

		push_tokens(dst, SPACE, Punct("{"), NL)
		for cs in c.cases {
			push_tokens(dst, indent(depth), Keyword("case"), SPACE)
			emit_node(dst, cs.val, depth + 1)
			push_tokens(dst, Punct(":"), NL, indent(depth + 1))
			emit_node(dst, cs.body, depth + 1)
		}
		push_tokens(dst, indent(depth), Punct("}"), NL)
	case ^ast.GotoStmt:
		push_tokens(dst, Keyword("goto"), SPACE)
		emit_node(dst, c.label, depth + 1)
		push_tokens(dst, NL)
	case ^ast.ReturnStmt:
		push_tokens(dst, Keyword("return"), SPACE)
		if c.val != nil {
			emit_node(dst, c.val, depth + 1)
		}
		push_tokens(dst, NL)
	case ^ast.ImplicitStmt:
		// push_tokens(dst, Keyword("implicit"), SPACE)
		emit_node(dst, c.val, depth)
		push_tokens(dst, NL)
	case ^ast.LabelStmt:
		push_tokens(dst, Keyword("label"), SPACE)
		emit_node(dst, c.label, depth + 1)
		push_tokens(dst, NL)
	case ^ast.ExternDeclStmt:
		push_tokens(dst, Keyword("extern"))
		for n, idx in c.decls {
			if idx > 0 { push_tokens(dst, Punct(",")) }
			push_tokens(dst, SPACE)
			emit_node(dst, n, depth + 1)
		}
		push_tokens(dst, NL)
	case ^ast.AutoDeclStmt:
		push_tokens(dst, Keyword("auto"))
		if len(c.decls) == 0 {
			push_tokens(dst, SPACE, Error("nodecls"), NL)
			return
		}
		for decl, idx in c.decls {
			if idx > 0 { push_tokens(dst, Punct(",")) }
			push_tokens(dst, SPACE)
			emit_node(dst, decl, depth + 1)
		}
		push_tokens(dst, NL)
	case ^ast.AutoDecl:
		emit_node(dst, c.name, depth + 1)
		if c.size != nil {
			push_tokens(dst, Punct("["))
			emit_node(dst, c.size, depth + 1)
			push_tokens(dst, Punct("]"))
		}
	case ^ast.Case:
		push_tokens(dst, Error("rogue"), Keyword("case"), SPACE)
		emit_node(dst, c.val, depth + 1)
		push_tokens(dst, Punct(":"), NL)
		emit_node(dst, c.body, depth + 1)
	}
}

emit_ival :: proc(dst: ^[dynamic]Token, v: ast.IVal, depth: int) {
	switch node in v {
	case ^ast.IntExpr: emit_node(dst, node, depth)
	case ^ast.NameExpr: emit_node(dst, node, depth)
	case: emit_node(dst, ast.init(&ast.BadExpr{}), depth)
	}
}
