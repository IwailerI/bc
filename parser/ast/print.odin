package ast

import "core:fmt"
import "core:io"
import "core:strings"

print :: proc(w: io.Writer, node: AnyNode, indent: int = 0) {
	write_indent :: proc(w: io.Writer, indent: int) {
		for _ in 0 ..< indent {
			fmt.wprintf(w, "\t")
		}
	}

	switch c in node {
	case nil: fmt.wprint(w, "<nil pointer>")
	case ^BadDef: fmt.wprintf(w, "<bad def>\n")
	case ^VarDef:
		print_ival :: proc(w: io.Writer, ival: IVal) {
			switch v in ival {
			case ^IntExpr: print(w, v)
			case ^NameExpr: print(w, v)
			}
		}

		fmt.wprint(w, c.name.name)
		if c.size != nil {
			fmt.wprintf(w, "[%d]", c.size.value)
		}

		if len(c.vals) > 0 {
			fmt.wprint(w, " ")
			print_ival(w, c.vals[0])
		}

		if len(c.vals) > 1 {
			for val in c.vals[1:] {
				fmt.wprint(w, ", ")
				print_ival(w, val)
			}
		}

		fmt.wprint(w, ";\n")

	case ^FuncDef:
		fmt.wprintf(w, "%s(")

		if len(c.args) > 0 {
			fmt.wprintf(w, c.args[0].name)
		}
		if len(c.args) > 1 {
			for arg in c.args[1:] {
				fmt.wprint(w, ", %s", arg.name)
			}
		}

		fmt.wprintf(w, ") ")
		print(w, c.body.concrete_node)

	case ^BadExpr: fmt.wprintf(w, "<bad expr>")
	case ^NameExpr: fmt.wprint(w, c.name)
	case ^IntExpr: fmt.wprint(w, c.value)
	case ^StringExpr:
		fmt.wprint(w, `"`)
		for char in c.data {
			switch char {
			case '"': fmt.wprint(w, "*\"")
			case 0: fmt.wprint(w, "*0")
			case ~u64(0): fmt.wprint(w, "*e")
			case '\t': fmt.wprint(w, "*t")
			case '\n': fmt.wprint(w, "*n")
			case '*': fmt.wprint(w, "**")
			case ' ' ..= '~': fmt.wprintf(w, "%c", char)
			case: fmt.wprintf(w, "*{%d}", char)
			}
		}
		fmt.wprint(w, `"`)
	case ^CallExpr:
		print(w, c.f.concrete_node, indent)
		fmt.wprint(w, "(")
		if len(c.args) > 0 {
			print(w, c.args[0].concrete_node, indent)
		}
		if len(c.args) > 1 {
			for arg in c.args[1:] {
				fmt.wprint(w, ", ")
				print(w, arg.concrete_node, indent)
			}
		}
		fmt.wprint(w, ")")
	case ^ConditionalExpr:
		fmt.wprint(w, "( ")
		print(w, c.cond.concrete_node, indent)
		fmt.wprint(w, " ? ")
		print(w, c.then_val.concrete_node, indent)
		fmt.wprint(w, " : ")
		print(w, c.else_val.concrete_node, indent)
		fmt.wprint(w, " )")

	case ^BinOpExpr:
		OP_STRING := [BinOp]string {
			.INDEX          = "<index>",
			.MUL            = "*",
			.DIV            = "/",
			.MOD            = "%",
			.ADD            = "+",
			.SUB            = "-",
			.SHIFT_L        = "<<",
			.SHIFT_R        = ">>",
			.LT             = "<",
			.LE             = "<=",
			.GT             = ">",
			.GE             = ">=",
			.EQ             = "==",
			.NEQ            = "!=",
			.AND            = "&",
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

		fmt.wprint(w, "(")
		print(w, c.lhs.concrete_node, indent)
		if c.op == .INDEX {
			fmt.wprint(w, "[")
			print(w, c.rhs.concrete_node, indent)
			fmt.wprint(w, "]")
		} else {
			fmt.wprintf(w, " %s ", OP_STRING[c.op])
			print(w, c.rhs.concrete_node, indent)
			fmt.wprint(w, ")")
		}
	case ^UnaryOpExpr:
		OP_STRING := [UnaryOp]string {
			.NEG      = "-",
			.NOT      = "!",
			.PRE_INC  = "++",
			.PRE_DEC  = "--",
			.POST_INC = "++",
			.POST_DEC = "--",
			.DEREF    = "*",
			.REF      = "&",
		}
		IS_SUFFIX := bit_set[UnaryOp]{.POST_INC, .POST_DEC}

		if c.op in IS_SUFFIX {
			fmt.wprint(w, "(")
			print(w, c.val.concrete_node, indent)
			fmt.wprintf(w, "%s)", OP_STRING[c.op])
		} else {
			fmt.wprintf(w, "(%s", OP_STRING[c.op])
			print(w, c.val.concrete_node, indent)
			fmt.wprint(w, ")")
		}

	case ^BadStmt: fmt.wprint(w, "<bad stmt>\n")
	case ^CompoundStmt:
		if len(c.body) == 0 {
			fmt.wprint(w, "{}\n")
			return
		}

		fmt.wprint(w, "{\n")
		for stmt in c.body {
			write_indent(w, indent + 1)
			print(w, stmt.concrete_node, indent + 1)
		}
		write_indent(w, indent)
		fmt.wprint(w, "}\n")
	case ^IfStmt:
		fmt.wprint(w, "if (")
		print(w, c.cond.concrete_node, indent + 1)
		fmt.wprint(w, ") ")
		print(w, c.then_stmt.concrete_node, indent)
		if (c.else_stmt != nil) {
			write_indent(w, indent)
			fmt.wprint(w, "else ")
			print(w, c.else_stmt.concrete_node, indent)
		}

	case ^WhileStmt:
		fmt.wprint(w, "while (")
		print(w, c.cond.concrete_node, indent + 1)
		fmt.wprint(w, ") ")
		print(w, c.body.concrete_node, indent)

	case ^GotoStmt: fmt.wprintf(w, "goto %s;\n", c.label.name)
	case ^ReturnStmt:
		if c.val == nil {
			fmt.wprint(w, "return;\n")
			return
		}
		fmt.wprint(w, "return ")
		print(w, c.val.concrete_node, indent)
		fmt.wprint(w, ";\n")
	case ^ImplicitStmt:
		print(w, c.val.concrete_node, indent)
		fmt.wprint(w, ";\n")
	case ^LabelStmt: fmt.wprintf(w, "%s:\n", c.label.name)
	case ^AutoDeclStmt:
		fmt.wprint(w, "auto ")
		if len(c.decls) > 0 {
			print(w, c.decls[0].concrete_node, indent)
		}
		if len(c.decls) > 1 {
			for decl in c.decls[1:] {
				fmt.wprint(w, ", ")
				print(w, decl.concrete_node, indent)
			}
		}
		fmt.wprint(w, ";\n")
	case ^AutoDecl:
		fmt.wprint(w, c.name)
		if c.size != nil {
			fmt.wprintf(w, "[%d]", c.size.value)
		}
	case ^ExternDeclStmt:
		fmt.wprint(w, "extrn ")
		if len(c.decls) > 0 {
			fmt.wprint(w, c.decls[0].name)
		}
		if len(c.decls) > 1 {
			for decl in c.decls[1:] {
				fmt.wprintf(w, ", %s", decl.name)
			}
		}
		fmt.wprint(w, ";\n")
	case ^SwitchStmt:
		fmt.wprint(w, "switch ")
		print(w, c.val.concrete_node, indent)
		if len(c.cases) == 0 {
			fmt.wprint(w, " {}\n")
			return
		}
		fmt.wprint(w, " {\n")
		for cs in c.cases {
			write_indent(w, indent)
			print(w, cs.node.concrete_node, indent)
		}
		write_indent(w, indent)
		fmt.wprint(w, "}\n")
	case ^Case:
		fmt.wprintf(w, "case %d: ")
		print(w, c.body.concrete_node, indent)
	}
}

print_to_string :: proc(node: AnyNode, indent: int = 0) -> string {
	sb := strings.Builder{}
	print(strings.to_stream(&sb), node, indent)
	return strings.to_string(sb)
}
