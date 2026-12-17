package ast

import "core:fmt"
import "core:io"
import "core:strings"

print :: proc(w: io.Writer, node: ^Node, indent: int = 0) {
	write_indent :: proc(w: io.Writer, indent: int) {
		for _ in 0 ..< indent {
			fmt.wprintf(w, "\t")
		}
	}

	if node == nil {
		fmt.wprint(w, "<nil pointer>")
		return
	}

	switch c in node.concrete_node {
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
		fmt.wprintf(w, "%s(", c.name.name)

		if len(c.args) > 0 {
			fmt.wprintf(w, c.args[0].name)
		}
		if len(c.args) > 1 {
			for arg in c.args[1:] {
				fmt.wprint(w, ", %s", arg.name)
			}
		}

		fmt.wprintf(w, ") ")
		print(w, c.body)

	case ^BadExpr: fmt.wprintf(w, "<bad expr>")
	case ^NameExpr: fmt.wprint(w, c.name)
	case ^IntExpr: fmt.wprint(w, c.value)
	case ^StringExpr:
		fmt.wprint(w, `"`)
		for char in c.data {
			switch char {
			case '"': fmt.wprint(w, "*\"")
			case 0: fmt.wprint(w, "*0")
			case '\t': fmt.wprint(w, "*t")
			case '\n': fmt.wprint(w, "*n")
			case '*': fmt.wprint(w, "**")
			case ' ' ..= '~': fmt.wprintf(w, "%c", char)
			case: fmt.wprintf(w, "*{%d}", char)
			}
		}
		fmt.wprint(w, `"`)
	case ^CallExpr:
		print(w, c.f, indent)
		fmt.wprint(w, "(")
		if len(c.args) > 0 {
			print(w, c.args[0], indent)
		}
		if len(c.args) > 1 {
			for arg in c.args[1:] {
				fmt.wprint(w, ", ")
				print(w, arg, indent)
			}
		}
		fmt.wprint(w, ")")
	case ^ConditionalExpr:
		fmt.wprint(w, "( ")
		print(w, c.cond, indent)
		fmt.wprint(w, " ? ")
		print(w, c.then_val, indent)
		fmt.wprint(w, " : ")
		print(w, c.else_val, indent)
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
		print(w, c.lhs, indent)
		if c.op == .INDEX {
			fmt.wprint(w, "[")
			print(w, c.rhs, indent)
			fmt.wprint(w, "])")
		} else {
			fmt.wprintf(w, " %s ", OP_STRING[c.op])
			print(w, c.rhs, indent)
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
			print(w, c.val, indent)
			fmt.wprintf(w, "%s)", OP_STRING[c.op])
		} else {
			fmt.wprintf(w, "(%s", OP_STRING[c.op])
			print(w, c.val, indent)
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
			print(w, stmt, indent + 1)
		}
		write_indent(w, indent)
		fmt.wprint(w, "}\n")
	case ^IfStmt:
		fmt.wprint(w, "if (")
		print(w, c.cond, indent + 1)
		fmt.wprint(w, ") ")
		print(w, c.then_stmt, indent)
		if (c.else_stmt != nil) {
			write_indent(w, indent)
			fmt.wprint(w, "else ")
			print(w, c.else_stmt, indent)
		}

	case ^WhileStmt:
		fmt.wprint(w, "while (")
		print(w, c.cond, indent + 1)
		fmt.wprint(w, ") ")
		print(w, c.body, indent)

	case ^GotoStmt: fmt.wprintf(w, "goto %s;\n", c.label.name)
	case ^ReturnStmt:
		if c.val == nil {
			fmt.wprint(w, "return;\n")
			return
		}
		fmt.wprint(w, "return ")
		print(w, c.val, indent)
		fmt.wprint(w, ";\n")
	case ^ImplicitStmt:
		print(w, c.val, indent)
		fmt.wprint(w, ";\n")
	case ^LabelStmt: fmt.wprintf(w, "%s:\n", c.label.name)
	case ^AutoDeclStmt:
		fmt.wprint(w, "auto ")
		if len(c.decls) > 0 {
			print(w, c.decls[0], indent)
		}
		if len(c.decls) > 1 {
			for decl in c.decls[1:] {
				fmt.wprint(w, ", ")
				print(w, decl, indent)
			}
		}
		fmt.wprint(w, ";\n")
	case ^AutoDecl:
		fmt.wprint(w, c.name.name)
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
		print(w, c.val, indent)
		if len(c.cases) == 0 {
			fmt.wprint(w, " {}\n")
			return
		}
		fmt.wprint(w, " {\n")
		for cs in c.cases {
			write_indent(w, indent)
			print(w, &cs.node, indent)
		}
		write_indent(w, indent)
		fmt.wprint(w, "}\n")
	case ^Case:
		fmt.wprintf(w, "case %d: ")
		print(w, c.body, indent)
	}
}

print_to_string :: proc(node: ^Node, indent: int = 0) -> string {
	sb := strings.Builder{}
	print(strings.to_stream(&sb), node, indent)
	return strings.to_string(sb)
}

print_scheme :: proc(w: io.Writer, node: ^Node) {
	if node == nil {
		fmt.wprint(w, "nil")
		return
	}

	switch c in node.concrete_node {
	case nil: fmt.wprint(w, "nil")
	case ^BadDef: fmt.wprintf(w, "BadDef")
	case ^VarDef:
		print_ival :: proc(w: io.Writer, ival: IVal) {
			switch v in ival {
			case ^IntExpr: print_scheme(w, v)
			case ^NameExpr: print_scheme(w, v)
			}
		}

		fmt.wprintf(w, "VarDef(name=")
		print_scheme(w, c.name)
		fmt.wprintf(w, ", size=")
		print_scheme(w, c.size)

		for val in c.vals {
			fmt.wprintf(w, ", val=")
			print_ival(w, val)
		}

		fmt.wprint(w, ")")

	case ^FuncDef:
		fmt.wprintf(w, "FuncDef(name=")
		print_scheme(w, c.name)

		for arg in c.args {
			fmt.wprintf(w, ", arg=")
			print_scheme(w, arg)
		}

		fmt.wprintf(w, ", body=")
		print_scheme(w, c.body)
		fmt.wprintf(w, ")")

	case ^BadExpr: fmt.wprintf(w, "BadExpr")
	case ^NameExpr: fmt.wprintf(w, "NameExpr(%q)", c.name)
	case ^IntExpr: fmt.wprintf(w, "IntExpr(%d)", c.value)
	case ^StringExpr: fmt.wprintf(w, "StringExpr(%q)", c.data)
	case ^CallExpr:
		fmt.wprintf(w, "CallExpr(f=")
		print_scheme(w, c.f)
		for arg in c.args {
			fmt.wprintf(w, ", arg=")
			print_scheme(w, arg)
		}
		fmt.wprintf(w, ")")
	case ^ConditionalExpr:
		fmt.wprintf(w, "ConditionalExpr(cond=")
		print_scheme(w, c.cond)
		fmt.wprintf(w, ", then_val=")
		print_scheme(w, c.then_val)
		fmt.wprintf(w, ", else_val=")
		print_scheme(w, c.else_val)
		fmt.wprintf(w, ")")

	case ^BinOpExpr:
		fmt.wprintf(w, "BinOpExpr(op=%v, lhs=", c.op)
		print_scheme(w, c.lhs)
		fmt.wprintf(w, ", rhs=")
		print_scheme(w, c.rhs)
		fmt.wprintf(w, ")")
	case ^UnaryOpExpr:
		fmt.wprintf(w, "UnaryOpExpr(op=%v, val=", c.op)
		print_scheme(w, c.val)
		fmt.wprintf(w, ")")

	case ^BadStmt: fmt.wprintf(w, "BadStmt")
	case ^CompoundStmt:
		fmt.wprintf(w, "CompoundStmt([")
		if len(c.body) > 0 {
			print_scheme(w, c.body[0])
			for val in c.body[1:] {
				fmt.wprintf(w, ", ")
				print_scheme(w, val)
			}
		}
		fmt.wprintf(w, "])")
	case ^IfStmt:
		fmt.wprint(w, "IfStmt(cond=")
		print_scheme(w, c.cond)
		fmt.wprint(w, ", then_stmt=")
		print_scheme(w, c.then_stmt)
		if c.else_stmt != nil {
			fmt.wprint(w, ", else_stmt=")
			print_scheme(w, c.else_stmt)
		}
		fmt.wprint(w, ")")

	case ^WhileStmt:
		fmt.wprint(w, "WhileStmt(cond=")
		print_scheme(w, c.cond)
		fmt.wprint(w, ", body=")
		print_scheme(w, c.body)
		fmt.wprint(w, ")")

	case ^GotoStmt:
		fmt.wprintf(w, "GotoStmt(")
		print_scheme(w, c.label)
		fmt.wprintf(w, ")")
	case ^ReturnStmt:
		if c.val == nil {
			fmt.wprintf(w, "ReturnStmt")
			return
		}
		fmt.wprintf(w, "ReturnStmt(")
		print_scheme(w, c.val)
		fmt.wprintf(w, ")")
	case ^ImplicitStmt:
		fmt.wprintf(w, "ImplicitStmt(")
		print_scheme(w, c.val)
		fmt.wprintf(w, ")")
	case ^LabelStmt:
		fmt.wprintf(w, "LabelStmt(")
		print_scheme(w, c.label)
		fmt.wprintf(w, ")")
	case ^AutoDeclStmt:
		fmt.wprintf(w, "AutoDeclStmt([")
		if len(c.decls) > 0 {
			print_scheme(w, c.decls[0])
			for val in c.decls[1:] {
				fmt.wprintf(w, ", ")
				print_scheme(w, val)
			}
		}
		fmt.wprintf(w, "])")
	case ^AutoDecl:
		fmt.wprintf(w, "AutoDecl(name=")
		print_scheme(w, c.name)
		if c.size != nil {
			fmt.wprintf(w, ", size=")
			print_scheme(w, c.size)
		}
		fmt.wprintf(w, ")")
	case ^ExternDeclStmt:
		fmt.wprintf(w, "ExternDeclStmt([")
		if len(c.decls) > 0 {
			print_scheme(w, c.decls[0])
			for val in c.decls[1:] {
				fmt.wprintf(w, ", ")
				print_scheme(w, val)
			}
		}
		fmt.wprintf(w, "])")
	case ^SwitchStmt:
		fmt.wprintf(w, "SwitchStmt(val=")
		print_scheme(w, c.val)
		for val in c.cases {
			fmt.wprintf(w, ", case=")
			print_scheme(w, val)
		}
		fmt.wprintf(w, ")")
	case ^Case:
		fmt.wprintf(w, "Case(val=")
		print_scheme(w, c.val)
		fmt.wprintf(w, ", body=")
		print_scheme(w, c.body)
		fmt.wprintf(w, ")")
	}
}

print_schema_to_string :: proc(node: ^Node) -> string {
	sb: strings.Builder
	w := strings.to_stream(&sb)
	print_scheme(w, node)
	return strings.to_string(sb)
}

node_type_string :: proc(n: ^Node) -> string {
	if n == nil {
		return "nil"
	}

	switch _ in n.concrete_node {
	case ^BadDef: return "bad definition"
	case ^VarDef: return "variable defnition"
	case ^FuncDef: return "function definition"
	case ^BadExpr: return "bad expression"
	case ^NameExpr: return "name expression"
	case ^IntExpr: return "integer expression"
	case ^StringExpr: return "string expression"
	case ^CallExpr: return "call expression"
	case ^ConditionalExpr: return "conditional expression"
	case ^BinOpExpr: return "binary expression"
	case ^UnaryOpExpr: return "unary expression"
	case ^BadStmt: return "bad statement"
	case ^CompoundStmt: return "compound statement"
	case ^IfStmt: return "if statement"
	case ^WhileStmt: return "while statement"
	case ^SwitchStmt: return "switch statement"
	case ^GotoStmt: return "goto statement"
	case ^ReturnStmt: return "return statement"
	case ^ImplicitStmt: return "implicit statement"
	case ^LabelStmt: return "label statement"
	case ^AutoDeclStmt: return "automatic declaration statement"
	case ^ExternDeclStmt: return "external declaration statement"
	case ^AutoDecl: return "automatic declaration"
	case ^Case: return "switch case"
	case: return "invalid ast node"
	}
}
