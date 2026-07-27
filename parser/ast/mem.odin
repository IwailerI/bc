package ast

import "base:intrinsics"

init_expr :: proc(expr: ^$T) where intrinsics.type_is_subtype_of(T, Expr) {
	expr.concrete_node = expr
	expr.concrete_expr = expr
}

init_stmt :: proc(stmt: ^$T) where intrinsics.type_is_subtype_of(T, Stmt) {
	stmt.concrete_node = stmt
	stmt.concrete_stmt = stmt
}

init_def :: proc(def: ^$T) where intrinsics.type_is_subtype_of(T, Def) {
	def.concrete_node = def
	def.concrete_def = def
}

init_node :: proc(node: ^$T) where intrinsics.type_is_subtype_of(T, Node),
	!intrinsics.type_is_subtype_of(T, Stmt),
	!intrinsics.type_is_subtype_of(T, Expr),
	!intrinsics.type_is_subtype_of(T, Def) {
	node.concrete_node = node
	node.concrete_node = node
}

init_ival :: proc(val: IVal) {
	switch val in val {
	case ^IntExpr: init(val)
	case ^NameExpr: init(val)
	}
}

init :: proc {
	init_def,
	init_expr,
	init_stmt,
	init_ival,
	init_node,
}

destroy_node :: proc(node: ^Node) {
	if node == nil {
		return
	}

	defer free(node)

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
	case ^GotoStmt: destroy(v.label)
	case ^ReturnStmt: destroy(v.val)
	case ^ImplicitStmt: destroy(v.val)
	case ^LabelStmt: destroy(v.label)
	case ^AutoDeclStmt: for d in v.decls {
				destroy(d)
			}
	case ^ExternDeclStmt: for d in v.decls {
				destroy(d)
			}
	case ^Case:
		destroy(v.val)
		destroy(v.body)

	case ^WhileStmt:
		destroy(v.cond)
		destroy(v.body)

	case ^AutoDecl:
		destroy(v.name)
		destroy(v.size)

	case ^BadExpr, ^BadStmt, ^BadDef, ^IntExpr:
	}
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
