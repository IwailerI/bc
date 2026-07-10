package ast

import "../tokenizer"
import "base:intrinsics"
import "core:strings"

make_expr :: proc($T: typeid) -> ^T where intrinsics.type_is_subtype_of(T, Expr) {
	res := new(T)
	res.concrete_expr = res
	res.concrete_node = res
	return res

}

make_stmt :: proc($T: typeid) -> ^T where intrinsics.type_is_subtype_of(T, Stmt) {
	res := new(T)
	res.concrete_stmt = res
	res.concrete_node = res
	return res
}

make_def :: proc($T: typeid) -> ^T where intrinsics.type_is_subtype_of(T, Def) {
	res := new(T)
	res.concrete_def = res
	res.concrete_node = res
	return res
}

make_name_expr :: proc(name: string, span: tokenizer.Span) -> ^NameExpr {
	res := make(NameExpr)
	res.name = strings.clone(name)
	res.span = span
	return res
}

make_int_expr :: proc(value: u64, span: tokenizer.Span) -> ^IntExpr {
	res := make(IntExpr)
	res.value = value
	res.span = span
	return res
}

make_func_def :: proc(name: ^NameExpr, args: []^NameExpr, body: ^Stmt) -> ^FuncDef {
	res := make(FuncDef)
	res.name = name
	res.args = args
	res.body = body
	return res
}

make :: proc {
	make_expr,
	make_stmt,
	make_def,
	make_name_expr,
	make_int_expr,
	make_func_def,
}

destroy_node :: proc(node: ^Node) {
	if node == nil {
		return
	}

	switch v in node.concrete_node {
	case ^NameExpr: delete(v.name)
	case ^StringExpr: delete(v.data)
	case ^ParensExpr: destroy(v.inner)
	case ^CallExpr:
		destroy(v.f)
		for arg in v.args {
			destroy(arg)
		}
	case ^ConditionalExpr:
		destroy(v.cond)
		destroy(v.then_val)
		destroy(v.else_val)
	case ^UnaryOpExpr: destroy(v.val)
	case ^BinOpExpr:
		destroy(v.lhs)
		destroy(v.rhs)
	case ^VarDef:
		destroy(v.name)
		destroy(v.size)
		for val in v.vals {
			destroy(val)
		}
	case ^FuncDef:
		destroy(v.name)
		for val in v.args {
			destroy(val)
		}
		destroy(v.body)
	case ^CompoundStmt: for child in v.body {
				destroy(child)
			}
	case ^IfStmt:
		destroy(v.cond)
		destroy(v.then_stmt)
		destroy(v.else_stmt)
	case ^SwitchStmt:
		destroy(v.val)
		for c in v.cases {
			destroy(c)
		}
	case ^GotoStmt: delete(v.label)
	case ^ReturnStmt: destroy(v.val)
	case ^ImplicitStmt: destroy(v.val)
	case ^LabelStmt: delete(v.label)
	case ^AutoDeclStmt: for d in v.decls {
				destroy(d)
			}
	case ^ExternDeclStmt: for d in v.decls {
				destroy(d)
			}
	case ^Case:
		destroy(v.val)
		destroy(v.body)

	case ^BadExpr, ^IntExpr:
	}

	free(node)
}

destroy_ival :: proc(ival: IVal) {
	switch v in ival {
	case ^IntExpr: destroy(v)
	case ^NameExpr: destroy(v)
	}
}

destroy :: proc {
	destroy_node,
	destroy_ival,
}
