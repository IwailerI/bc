package ast

FlowControl :: enum {
	RECURSE,
	SKIP_CHILDREN,
}

traverse :: proc(
	node: ^Node,
	data: $T,
	pre_func: proc(data: T, node: ^Node) -> FlowControl,
	post_func: proc(data: T, node: ^Node),
) {
	defer if post_func != nil {
		post_func(data, node)
	}

	if pre_func != nil && pre_func(data, node) == .SKIP_CHILDREN {
		return
	}

	switch n in node.concrete_node {
	case ^VarDef:
		traverse(n.name, data, pre_func, post_func)
		if n.size != nil {
			traverse(n.name, data, pre_func, post_func)
		}
		for val in n.vals {
			switch v in val {
			case ^IntExpr: traverse(v, data, pre_func, post_func)
			case ^NameExpr: traverse(v, data, pre_func, post_func)
			}
		}
	case ^FuncDef:
		traverse(n.name, data, pre_func, post_func)
		for arg in n.args {
			traverse(arg, data, pre_func, post_func)
		}
		traverse(n.body, data, pre_func, post_func)
	case ^CallExpr:
		traverse(n.f, data, pre_func, post_func)
		for arg in n.args {
			traverse(arg, data, pre_func, post_func)
		}
	case ^ConditionalExpr:
		traverse(n.cond, data, pre_func, post_func)
		traverse(n.then_val, data, pre_func, post_func)
		traverse(n.else_val, data, pre_func, post_func)
	case ^BinOpExpr:
		traverse(n.lhs, data, pre_func, post_func)
		traverse(n.rhs, data, pre_func, post_func)
	case ^UnaryOpExpr: traverse(n.val, data, pre_func, post_func)
	case ^CompoundStmt: for stmt in n.body {
				traverse(stmt, data, pre_func, post_func)
			}
	case ^IfStmt:
		traverse(n.cond, data, pre_func, post_func)
		traverse(n.then_stmt, data, pre_func, post_func)
		if n.else_stmt != nil {
			traverse(n.else_stmt, data, pre_func, post_func)
		}
	case ^WhileStmt:
		traverse(n.cond, data, pre_func, post_func)
		traverse(n.body, data, pre_func, post_func)
	case ^SwitchStmt:
		traverse(n.val, data, pre_func, post_func)
		for c in n.cases {
			traverse(c, data, pre_func, post_func)
		}
	case ^GotoStmt: traverse(n.label, data, pre_func, post_func)
	case ^ReturnStmt: if n.val != nil {
				traverse(n.val, data, pre_func, post_func)
			}
	case ^ImplicitStmt: traverse(n.val, data, pre_func, post_func)
	case ^LabelStmt: traverse(n.label, data, pre_func, post_func)
	case ^AutoDeclStmt: for decl in n.decls {
				traverse(decl, data, pre_func, post_func)
			}
	case ^ExternDeclStmt: for decl in n.decls {
				traverse(decl, data, pre_func, post_func)
			}
	case ^AutoDecl:
		traverse(n.name, data, pre_func, post_func)
		if n.size != nil {
			traverse(n.size, data, pre_func, post_func)
		}
	case ^Case:
		traverse(n.val, data, pre_func, post_func)
		traverse(n.body, data, pre_func, post_func)
	case ^BadExpr, ^BadDef, ^NameExpr, ^IntExpr, ^StringExpr, ^BadStmt:
	}

}
