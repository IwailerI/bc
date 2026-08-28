package ast

import "core:slice"

eq :: proc {
	eq_node,
	eq_expr,
	eq_any_node,
}

eq_node :: proc(lhs: ^Node, rhs: ^Node) -> bool {
	if lhs == nil || rhs == nil {
		return (lhs == nil) == (rhs == nil)
	}
	return eq_any_node(lhs.concrete_node, rhs.concrete_node)
}

eq_expr :: proc(lhs: ^Expr, rhs: ^Expr) -> bool {
	if lhs == nil || rhs == nil {
		return (lhs == nil) == (rhs == nil)
	}
	return eq_any_node(lhs.concrete_node, rhs.concrete_node)
}

eq_any_node :: proc(lhs: AnyNode, rhs: AnyNode) -> bool {
	if lhs == rhs { return true }
	switch lhs in lhs {
	case nil: return rhs == nil
	case ^BadDef:
		_, ok := rhs.(^BadDef)
		return ok
	case ^VarDef:
		rhs := rhs.(^VarDef) or_return
		if len(lhs.vals) != len(rhs.vals) || !eq(lhs.name, rhs.name) || !eq(lhs.size, rhs.size) {
			return false
		}
		for lval, i in lhs.vals {
			rval := rhs.vals[i]
			if !eq(ival_to_node(lval), ival_to_node(rval)) {
				return false
			}
		}

		return true
	case ^FuncDef:
		rhs := rhs.(^FuncDef) or_return
		if len(lhs.args) != len(rhs.args) || !eq(lhs.name, rhs.name) {
			return false
		}
		for larg, i in lhs.args {
			rarg := rhs.args[i]
			if !eq(larg, rarg) {
				return false
			}
		}
		return eq(lhs.body, rhs.body)
	case ^BadExpr:
		_, ok := rhs.(^BadExpr)
		return ok
	case ^NameExpr:
		rhs := rhs.(^NameExpr) or_return
		return lhs.name == rhs.name
	case ^IntExpr:
		rhs := rhs.(^IntExpr) or_return
		return lhs.value == rhs.value
	case ^StringExpr:
		rhs := rhs.(^StringExpr) or_return
		return slice.equal(lhs.data, rhs.data)
	case ^CallExpr:
		rhs := rhs.(^CallExpr) or_return
		if len(lhs.args) != len(rhs.args) || !eq(lhs.f, rhs.f) {
			return false
		}
		for larg, i in lhs.args {
			rarg := rhs.args[i]
			if !eq(larg, rarg) {
				return false
			}
		}
		return true
	case ^ConditionalExpr:
		rhs := rhs.(^ConditionalExpr) or_return
		return eq(lhs.cond, rhs.cond) && eq(lhs.then_val, rhs.then_val) && eq(lhs.else_val, rhs.else_val)
	case ^BinOpExpr:
		rhs := rhs.(^BinOpExpr) or_return
		return lhs.op == rhs.op && eq(lhs.lhs, rhs.lhs) && eq(lhs.rhs, rhs.rhs)
	case ^UnaryOpExpr:
		rhs := rhs.(^UnaryOpExpr) or_return
		return lhs.op == rhs.op && lhs.val == rhs.val
	case ^BadStmt:
		_, ok := rhs.(^BadStmt)
		return ok
	case ^CompoundStmt:
		rhs := rhs.(^CompoundStmt) or_return
		if len(lhs.body) != len(rhs.body) {
			return false
		}
		for lstmt, i in lhs.body {
			rstmt := rhs.body[i]
			if !eq(lstmt, rstmt) {
				return false
			}
		}
		return true
	case ^IfStmt:
		rhs := rhs.(^IfStmt) or_return
		return eq(lhs.cond, rhs.cond) && eq(lhs.then_stmt, rhs.then_stmt) && eq(lhs.else_stmt, rhs.else_stmt)
	case ^WhileStmt:
		rhs := rhs.(^WhileStmt) or_return
		return eq(lhs.cond, rhs.cond) && eq(lhs.body, rhs.body)
	case ^SwitchStmt:
		rhs := rhs.(^SwitchStmt) or_return
		if len(lhs.cases) != len(rhs.cases) || !eq(lhs.val, rhs.val) {
			return false
		}
		for lcase, i in lhs.cases {
			rcase := rhs.cases[i]
			if !eq(lcase, rcase) {
				return false
			}
		}
		return false
	case ^GotoStmt:
		rhs := rhs.(^GotoStmt) or_return
		return eq(lhs.label, rhs.label)
	case ^ReturnStmt:
		rhs := rhs.(^ReturnStmt) or_return
		return eq(lhs.val, rhs.val)
	case ^ImplicitStmt:
		rhs := rhs.(^ImplicitStmt) or_return
		return eq(lhs.val, rhs.val)
	case ^LabelStmt:
		rhs := rhs.(^LabelStmt) or_return
		return eq(lhs.label, rhs.label)
	case ^AutoDeclStmt:
		rhs := rhs.(^AutoDeclStmt) or_return
		if len(lhs.decls) != len(rhs.decls) { return false }
		for ldecl, i in lhs.decls {
			rdecl := rhs.decls[i]
			if !eq(ldecl, rdecl) {
				return false
			}
		}
		return true
	case ^ExternDeclStmt:
		rhs := rhs.(^ExternDeclStmt) or_return
		if len(lhs.decls) != len(rhs.decls) {
			return false
		}
		for ldecl, i in lhs.decls {
			rdecl := rhs.decls[i]
			if !eq(ldecl, rdecl) {
				return false
			}
		}
		return true
	case ^AutoDecl:
		rhs := rhs.(^AutoDecl) or_return
		return eq(lhs.size, rhs.size) && eq(lhs.name, rhs.name)
	case ^Case:
		rhs := rhs.(^Case) or_return
		return eq(lhs.val, rhs.val) && eq(lhs.body, rhs.body)
	case: unreachable()
	}
}

@(private)
ival_to_node :: proc(ival: IVal) -> AnyNode {
	switch ival in ival {
	case ^IntExpr: return ival
	case ^NameExpr: return ival
	case nil: return nil
	case: unreachable()
	}
}
