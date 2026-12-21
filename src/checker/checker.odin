package checker

import "core:container/topological_sort"

import "src:ast"
import "src:parser"

Error :: union {
	^ast.BadExpr,
	^ast.BadDef,
	^ast.BadStmt,
	NoEntrypoint,
	BadName,
	VectorTooLarge,
	NoDeclarations,
	WantLValue,
	ASTTooDeep,
	ReusedNode,
	DuplicateCaseValue,
	DuplicateName,
	UnknownName,
	LabelUsedAsData,
	DataUsedAsLabel,
}

NoEntrypoint :: struct {}
BadName :: distinct ^ast.NameExpr
VectorTooLarge :: union {
	^ast.VarDef,
	^ast.AutoDecl,
	^ast.StringExpr,
}
NoDeclarations :: distinct ^ast.AutoDeclStmt
WantLValue :: union {
	^ast.BinOpExpr,
	^ast.UnaryOpExpr,
}
ASTTooDeep :: distinct ^ast.Node
ReusedNode :: distinct ^ast.Node
DuplicateCaseValue :: distinct ^ast.Case
DuplicateName :: distinct ^ast.Node
UnknownName :: distinct ^ast.NameExpr
LabelUsedAsData :: distinct ^ast.NameExpr
DataUsedAsLabel :: distinct ^ast.GotoStmt

MAX_VECTOR_SIZE :: 1024 * 1024
MAX_AST_DEPTH :: 4096

check :: proc(file: []^ast.Def) -> []Error {
	problems: [dynamic]Error

	found_entrypoint := false

	for def in file {
		if f, ok := def.concrete_def.(^ast.FuncDef); ok && f.name.name == "main" {
			found_entrypoint = true
		}

		compute_state(def, &problems)
	}

	if !found_entrypoint {
		append(&problems, NoEntrypoint{})
	}

	for def in file {
		shallow_check(def, &problems)
	}

	name_check(file, &problems)

	if len(problems) == 0 {
		delete(problems)
		return nil
	}

	return problems[:]
}

@(private)
requires_lvalue_binary := bit_set[ast.BinOp] {
	.ASSIGN,
	.ASSIGN_MUL,
	.ASSIGN_DIV,
	.ASSIGN_MOD,
	.ASSIGN_ADD,
	.ASSIGN_SUB,
	.ASSIGN_SHIFT_L,
	.ASSIGN_SHIFT_R,
	.ASSIGN_LT,
	.ASSIGN_LE,
	.ASSIGN_GT,
	.ASSIGN_GE,
	.ASSIGN_EQ,
	.ASSIGN_NEQ,
	.ASSIGN_AND,
	.ASSIGN_OR,
}

@(private)
requires_lvalue_unary := bit_set[ast.UnaryOp]{.PRE_INC, .PRE_DEC, .POST_INC, .POST_DEC, .REF}

@(private)
compute_state :: proc(node: ^ast.Node, dst: ^[dynamic]Error) {
	Data :: struct {
		dst: ^[dynamic]Error,
	}

	data := Data {
		dst = dst,
	}

	f :: proc(data: ^Data, node: ^ast.Node) {
		#partial switch n in node.concrete_node {
		case ^ast.NameExpr:
			n.state |= {.LVALUE}
			if !parser.is_valid_ident(n.name) {
				append(data.dst, BadName(n))
			}
		case ^ast.ConditionalExpr: n.state |= n.then_val.state & n.else_val.state & {.LVALUE}
		case ^ast.BinOpExpr: if n.op == .INDEX {
					n.state |= {.LVALUE}
				}
		case ^ast.UnaryOpExpr:
			@(static, rodata)
			LVAL_OPS := bit_set[ast.UnaryOp]{.DEREF, .PRE_INC, .PRE_DEC}

			if n.op in LVAL_OPS {
				n.state |= {.LVALUE}
			}
		}
	}
	ast.traverse(node, &data, nil, f)
}

@(private)
shallow_check :: proc(node: ^ast.Node, dst: ^[dynamic]Error) {
	Data :: struct {
		dst:   ^[dynamic]Error,
		level: uint,
		seen:  map[^ast.Node]struct{},
	}

	data := Data {
		dst = dst,
	}
	defer delete(data.seen)

	pre_func :: proc(data: ^Data, node: ^ast.Node) -> ast.FlowControl {
		data.level += 1
		if data.level >= MAX_AST_DEPTH {
			append(data.dst, ASTTooDeep(node))
			return .SKIP_CHILDREN
		}

		if node in data.seen {
			append(data.dst, ReusedNode(node))
			return .SKIP_CHILDREN
		}
		data.seen[node] = {}

		switch n in node.concrete_node {
		case ^ast.BadDef: append(data.dst, n)
		case ^ast.FuncDef:
		case ^ast.VarDef: if n.size != nil && n.size.value > MAX_VECTOR_SIZE || len(n.vals) > MAX_VECTOR_SIZE {
					append(data.dst, VectorTooLarge(n))
				}

		case ^ast.BadStmt: append(data.dst, n)
		case ^ast.CompoundStmt:
		case ^ast.IfStmt:
		case ^ast.WhileStmt:
		case ^ast.SwitchStmt:
			values: map[u64]struct{}
			defer delete(values)

			for c in n.cases {
				if c.val.value in values {
					append(data.dst, DuplicateCaseValue(c))
				}
				values[c.val.value] = {}
			}

		case ^ast.Case:
		case ^ast.GotoStmt:
		case ^ast.ReturnStmt:
		case ^ast.ImplicitStmt:
		case ^ast.LabelStmt:
		case ^ast.AutoDeclStmt:
		case ^ast.AutoDecl: if n.size != nil && n.size.value > MAX_VECTOR_SIZE {
					append(data.dst, VectorTooLarge(n))
				}
		case ^ast.ExternDeclStmt:
		case ^ast.BadExpr: append(data.dst, n)
		case ^ast.NameExpr:
			n.state |= {.LVALUE}
			if !parser.is_valid_ident(n.name) {
				append(data.dst, BadName(n))
			}
		case ^ast.IntExpr:
		case ^ast.StringExpr: if len(n.data) > MAX_VECTOR_SIZE {
					append(data.dst, VectorTooLarge(n))
					n.data = n.data[:MAX_VECTOR_SIZE]
				}
		case ^ast.CallExpr:
		case ^ast.ConditionalExpr:
		case ^ast.BinOpExpr: if n.op in requires_lvalue_binary && .LVALUE not_in n.lhs.state {
					append(data.dst, WantLValue(n))
				}
		case ^ast.UnaryOpExpr: if n.op in requires_lvalue_unary && .LVALUE not_in n.val.state {
					append(data.dst, WantLValue(n))
				}
		}

		return .RECURSE
	}

	post_func :: proc(data: ^Data, node: ^ast.Node) {
		ensure(data.level > 0)
		data.level -= 1
	}

	ast.traverse(node, &data, pre_func, post_func)
}

@(private)
name_check :: proc(defs: []^ast.Def, dst: ^[dynamic]Error) {
	// TODO: loops are allowed
	s: topological_sort.Sorter(^ast.Def)

	topological_sort.init(&s)
	defer topological_sort.destroy(&s)

	name_map := make(map[string]^ast.Def)
	defer delete(name_map)

	for def in defs {
		name: string
		switch d in def.concrete_def {
		case ^ast.BadDef: continue
		case ^ast.VarDef: name = d.name.name
		case ^ast.FuncDef: name = d.name.name
		}
		if name in name_map {
			append(dst, DuplicateName(def))
			continue
		}
		name_map[name] = def
		topological_sort.add_key(&s, def)
	}

	for def in defs {
		switch d in def.concrete_def {
		case ^ast.BadDef: continue
		case ^ast.VarDef: for val in d.vals {
					name_expr := (val.(^ast.NameExpr) or_continue)
					ref, ok := name_map[name_expr.name]
					if !ok {
						append(dst, UnknownName(name_expr))
					}
					topological_sort.add_dependency(&s, def, ref)
				}
		case ^ast.FuncDef:
			Data :: struct {
				s:        ^topological_sort.Sorter(^ast.Def),
				name_map: map[string]^ast.Def,
				dst:      ^[dynamic]Error,
				def:      ^ast.Def,
			}
			data := Data {
				s        = &s,
				name_map = name_map,
				dst      = dst,
				def      = def,
			}

			on_global_name :: proc(data: ^Data, expr: ^ast.NameExpr) {
				target, ok := data.name_map[expr.name]
				if !ok {
					append(data.dst, UnknownName(expr))
					return
				}

				if target == data.def {
					// recursion
					return
				}

				topological_sort.add_dependency(data.s, data.def, target)
			}

			check_local_names(d, &data, on_global_name, dst)
		}
	}

	sorted, cycled := topological_sort.sort(&s)
	delete(sorted)
	delete(cycled)
	// TODO: loops are allowed
	// if len(cycled) > 0 {
	// 	for c in cycled {
	// 		append(dst, InitCycle(c))
	// 	}
	// }
}

// calls on_global_name for each name in def which is non-local
// reports duplicate local names
@(private)
check_local_names :: proc(
	def: ^ast.FuncDef,
	data: $T,
	on_global_name: proc(data: T, name: ^ast.NameExpr),
	dst: ^[dynamic]Error,
) {
	IdentifierType :: enum {
		LABEL,
		DATA,
	}

	Data :: struct {
		data:        T,
		local_names: map[string]IdentifierType,
		f:           proc(data: T, name: ^ast.NameExpr),
		dst:         ^[dynamic]Error,
	}

	data := Data {
		data        = data,
		local_names = make(map[string]IdentifierType),
		f           = on_global_name,
		dst         = dst,
	}

	defer delete(data.local_names)

	// Collect all local names
	{

		for arg in def.args {
			if arg.name in data.local_names {
				append(dst, DuplicateName(arg))
			}
			data.local_names[arg.name] = .DATA
		}

		pre_func :: proc(data: ^Data, node: ^ast.Node) -> ast.FlowControl {
			#partial switch n in node.concrete_node {
			case ^ast.ExternDeclStmt:
				for name in n.decls {
					if name.name in data.local_names {
						append(data.dst, DuplicateName(name))
					}
					data.local_names[name.name] = .DATA
				}
				return .SKIP_CHILDREN
			case ^ast.AutoDecl:
				if n.name.name in data.local_names {
					append(data.dst, DuplicateName(n))
				}
				data.local_names[n.name.name] = .DATA
				return .SKIP_CHILDREN
			case ^ast.LabelStmt:
				if n.label.name in data.local_names {
					append(data.dst, DuplicateName(n))
				}
				data.local_names[n.label.name] = .LABEL
			}

			return .RECURSE
		}

		ast.traverse(def.body, &data, pre_func, nil)
	}

	// Iterate all names
	{
		pre_func :: proc(data: ^Data, node: ^ast.Node) -> ast.FlowControl {
			#partial switch n in node.concrete_node {
			case ^ast.ExternDeclStmt, ^ast.AutoDeclStmt, ^ast.LabelStmt: return .SKIP_CHILDREN
			case ^ast.GotoStmt:
				val, ok := data.local_names[n.label.name]
				if !ok {
					append(data.dst, UnknownName(n.label))
					return .SKIP_CHILDREN
				}
				if val == .DATA {
					append(data.dst, DataUsedAsLabel(n))
				}
				return .SKIP_CHILDREN

			case ^ast.NameExpr:
				val, ok := data.local_names[n.name]
				if !ok {
					data.f(data.data, n)
					return .SKIP_CHILDREN
				}
				if val == .LABEL {
					append(data.dst, LabelUsedAsData(n))
				}
				return .SKIP_CHILDREN

			}

			return .RECURSE
		}

		ast.traverse(def.body, &data, pre_func, nil)
	}
}
