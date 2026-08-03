package ast

strip_node :: proc(node: ^Node) {
	switch node in node.concrete_node {
	// Definitions
	case ^BadDef: node.def = {}
	case ^VarDef: node.def = {}
	case ^FuncDef: node.def = {}
	// Expressions
	case ^BadExpr: node.expr = {}
	case ^NameExpr: node.expr = {}
	case ^IntExpr: node.expr = {}
	case ^StringExpr: node.expr = {}
	case ^CallExpr: node.expr = {}
	case ^ConditionalExpr: node.expr = {}
	case ^BinOpExpr: node.expr = {}
	case ^UnaryOpExpr: node.expr = {}
	// Statements
	case ^BadStmt: node.stmt = {}
	case ^CompoundStmt: node.stmt = {}
	case ^IfStmt: node.stmt = {}
	case ^WhileStmt: node.stmt = {}
	case ^SwitchStmt: node.stmt = {}
	case ^GotoStmt: node.stmt = {}
	case ^ReturnStmt: node.stmt = {}
	case ^ImplicitStmt: node.stmt = {}
	case ^LabelStmt: node.stmt = {}
	case ^AutoDeclStmt: node.stmt = {}
	case ^ExternDeclStmt: node.stmt = {}
	case ^AutoDecl, ^Case:
	}

	node^ = {}
}
