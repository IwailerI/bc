package checker

import "core:fmt"
import "core:io"
import "core:reflect"

import "src:ast"
import "src:source"
import "src:tokenizer"

print :: proc(w: io.Writer, err: Error, src: ^source.Source = nil) {
	INVALID_SPAN := tokenizer.Span{-1, -1}
	bad_span := INVALID_SPAN

	switch err in err {
	case ^ast.BadExpr:
		bad_span = err.span
		io.write_string(w, "checker: bad expression\n")
	case ^ast.BadDef:
		bad_span = err.span
		io.write_string(w, "checker: bad definition\n")
	case ^ast.BadStmt:
		bad_span = err.span
		io.write_string(w, "checker: bad statement\n")
	case NoEntrypoint: io.write_string(w, "checker: missing entrypoin (function main)\n")
	case BadName:
		bad_span = err.span
		fmt.wprintfln(w, "checker: invalid name: %q", err.name)
	case VectorTooLarge:
		type, name: string
		switch node in err {
		case ^ast.VarDef:
			bad_span = node.span
			type = "global variable"
			name = node.name.name
		case ^ast.AutoDecl:
			bad_span = node.span
			type = "local variable"
			name = node.name.name
		case ^ast.StringExpr:
			bad_span = node.span
			fmt.wprintfln(w, "checker: string literal %q... is too long", node.data[:10])
			break
		}

		fmt.wprintfln(w, "checker: %s %q is too big", type, name)

	case NoDeclarations:
		bad_span = err.span
		io.write_string(w, "checker: auto decl with zero declaration\n")
	case WantLValue:
		op: string
		switch node in err {
		case ^ast.BinOpExpr:
			op, _ = reflect.enum_name_from_value(node.op)
			bad_span = node.span
		case ^ast.UnaryOpExpr:
			op, _ = reflect.enum_name_from_value(node.op)
			bad_span = node.span
		}

		fmt.wprintfln(w, "checker: operation %s requires an lvalue\n", op)
	case ASTTooDeep:
		io.write_string(w, "checker: ast is too deep\n")
		bad_span = err.span
	case ReusedNode:
		fmt.wprintfln(w, "checker: cycle in ast tree (%s)", ast.node_type_string(cast(^ast.Node)err))
		bad_span = err.span
	case DuplicateCaseValue:
		fmt.wprintfln(w, "checker: duplicate case %d", err.val.value)
		bad_span = err.span
	case DuplicateName:
		fmt.wprintfln(w, "checker: duplicate name")
		bad_span = err.span
	case UnknownName:
		fmt.wprintfln(w, "checker: undefined name %q", err.name)
		bad_span = err.span
	case LabelUsedAsData:
		fmt.wprintfln(w, "checker: label %q used as data", err.name)
		bad_span = err.span
	case DataUsedAsLabel:
		fmt.wprintfln(w, "checker: data %q used as label", err.label.name)
		bad_span = err.span
	}

	if bad_span != INVALID_SPAN && src != nil {
		source.wprint_segment(w, src^, bad_span)
	}
}
