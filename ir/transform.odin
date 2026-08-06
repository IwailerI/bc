#+private
package ir

import "../ast"
import "core:slice"
import "core:strings"

Name :: struct {
	id:   Global,
	kind: NameKind,
}

NameKind :: enum {
	EXTERNAL,
	DATA,
	FUNC,
}

State :: struct {
	counter:      int,
	name_map:     map[string]Name,
	data:         [dynamic]DataDef,
	external:     [dynamic]ExternalDef,
	funcs:        [dynamic]FuncDef,
	string_table: StringTable,
}

new_id :: proc(s: ^State) -> int {
	s.counter += 1
	return s.counter
}

from_ast :: proc(file: []^ast.Def) -> TranslationUnit {
}

transform_definitions :: proc(s: ^State, file: []^ast.Def) {
	{ 	// Allocate all IDs and register external definitions.

		for d in file {
			ast.traverse(d, s, pre_func, nil)
		}

		pre_func :: proc(s: ^State, node: ^ast.Node) -> ast.FlowControl {
			#partial switch node in node.concrete_node {
			case ^ast.VarDef:
				id := new_id(s)
				s.name_map[node.name.name] = {
					id   = id,
					kind = .DATA,
				}
				return .SKIP_CHILDREN
			case ^ast.ExternDeclStmt:
				for decl in node.decls {
					if decl.name in s.name_map {
						continue
					}

					id := new_id(s)
					s.name_map[decl.name] = {
						id   = id,
						kind = .DATA,
					}
					append(&s.external, ExternalDef{id = id, name = strings.clone(decl.name)})
				}

				return .SKIP_CHILDREN
			case ^ast.FuncDef:
				id := new_id(s)
				s.name_map[node.name.name] = {
					id   = id,
					kind = .DATA,
				}
				return .RECURSE
			case ^ast.StringExpr:
				string_table_get(&s.string_table, node.data)
				return .SKIP_CHILDREN
			}

			return .RECURSE
		}
	}

	// Register all string definitions.
	for _, b in s.string_table.data {
		reserve(&s.data, len(b))
		for r in b {
			data: [dynamic]DataElem
			reserve(&data, len(r.data) + 1)
			for elem in r.data {
				append(&data, elem)
			}
			append(&data, ~u64(0))
			append(&s.data, DataDef{id = Global(r.id), data = data[:]})
		}
	}

	// Register all variable and function definitions
	for d in file {
		switch nodoe in d.concrete_def {
		case ^ast.VarDef:
			id := s.name_map[node.name.name].id
			data: [dynamic]DataElem

			reserve(&data, len(node.vals))
			for val in node.vals {
				switch val in val {
				case ^ast.IntExpr: append(&data, val.value)
				case ^ast.NameExpr: append(&data, s.name_map[val.name].id)
				}
			}

			if node.size == nil {
				append(&s.data, DataDef{id = Global(id), data = data[:]})
				continue
			}

			vec_id := Global(new_id(s))
			append(&s.data, DataDef{id = vec_id, data = data[:]}, DataDef{id = id, data = slice.clone({vec_id})})
		case ^ast.FuncDef: transform_func(s, node)
		}
	}
}

FuncState :: struct {
	using state: State,
	local_names: map[string]FuncLocalState,
}

FuncLocalState :: struct {
	id:    Local,
	flags: bit_set[FuncLocalFlags],
}

FuncLocalFlags :: enum {
	NEED_STACK_ALLOC,
}

transform_func :: proc(s: ^State, func: ^ast.FuncDef) {
	s := FuncState{}

	// TODO: register args

	// Register locals
	{
		ast.traverse(func.body, &fs, pre_func, nil)
		pre_func :: proc(s: ^FuncState, node: ^ast.Node) -> ast.FlowControl {
			name, ok := node.concrete_node.(^ast.NameExpr)
			if !ok {
				return .RECURSE
			}

			if name.name in s.local_names {
				return .SKIP_CHILDREN
			}

			s.local_names[name.name] = {
				id = Local(new_id(s)),
			}

			return .SKIP_CHILDREN
		}
	}

	// TODO: Check for unary & (all children locals need to be stack-allocated)

	// TODO: compile rest of func
}
