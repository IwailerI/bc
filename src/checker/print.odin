package checker

import "core:fmt"
import "core:io"
import "core:reflect"
import "src:ast"

print :: proc(w: io.Writer, err: Error) {
	switch err in err {
	case ^ast.BadExpr: io.write_string(w, "checker: bad expression\n")
	case ^ast.BadDef: io.write_string(w, "checker: bad definition\n")
	case ^ast.BadStmt: io.write_string(w, "checker: bad statement\n")
	case NoEntrypoint: io.write_string(w, "checker: missing entrypoin (function main)\n")
	case BadName: fmt.wprintfln(w, "checker: invalid name: %q", err.name)
	case VectorTooLarge:
		type, name: string
		switch node in err {
		case ^ast.VarDef:
			type = "global variable"
			name = node.name.name
		case ^ast.AutoDecl:
			type = "local variable"
			name = node.name.name
		case ^ast.StringExpr:
			fmt.wprintfln(w, "checker: string literal %q... is too long", node.data[:10])
			return
		}

		fmt.wprintfln(w, "checker: %s %q is too big", type, name)

	case NoDeclarations: io.write_string(w, "checker: auto decl with zero declaration\n")
	case WantLValue:
		op: string
		switch node in err {
		case ^ast.BinOpExpr: op, _ = reflect.enum_name_from_value(node.op)
		case ^ast.UnaryOpExpr: op, _ = reflect.enum_name_from_value(node.op)
		}

		fmt.wprintfln(w, "checker: operation %s requires an lvalue\n", op)
	case ASTTooDeep: io.write_string(w, "checker: ast is too deep\n")
	case ReusedNode: io.write_string(w, "checker: cycle in ast tree\n")
	case DuplicateCaseValue: fmt.wprintfln(w, "checker: duplicate case %d", err.val.value)
	case DuplicateName: fmt.wprintfln(w, "checker: duplicate name at (%d:%d) TODO better error)", err.span)
	case UnknownName: fmt.wprintfln(w, "checker: undefined name %q", err.name)
	case InitCycle:
		name: string
		switch node in err.concrete_def {
		case ^ast.BadDef: name = "<invalid>"
		case ^ast.VarDef: name = node.name.name
		case ^ast.FuncDef: name = node.name.name
		}
		fmt.wprintfln(w, "checker: init cycle in %q", name)
	case LabelUsedAsData: fmt.wprintfln(w, "checker: label %q used as data", err.name)
	case DataUsedAsLabel: fmt.wprintfln(w, "checker: data %q used as label", err.label.name)
	}
}
