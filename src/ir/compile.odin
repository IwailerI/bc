#+private
package ir

import "core:slice"
import "core:strings"
import "src:ir"

import "src:ast"

Name :: struct {
	id:   Global,
	kind: NameKind,
}

NameKind :: enum {
	INVALID,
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
	s: State
	s.string_table = string_table_make(&s.counter)

	defer {
		delete(s.name_map)
		string_table_destroy(s.string_table)
	}

	register_definitions(&s, file)

	for def in file {
		f := def.concrete_def.(^ast.FuncDef) or_continue
		compile_func(&s, f)
	}

	return TranslationUnit {
		data = s.data[:],
		external = s.external[:],
		funcs = s.funcs[:],
		main_func = s.name_map["main"].id,
	}
}

register_definitions :: proc(s: ^State, file: []^ast.Def) {
	// Allocate global IDs for functions and data.
	for d in file {
		switch node in d.concrete_def {
		case ^ast.BadDef:
		case ^ast.VarDef:
			id := new_id(s)
			s.name_map[node.name.name] = {
				id   = Global(id),
				kind = .DATA,
			}
		case ^ast.FuncDef:
			id := new_id(s)
			s.name_map[node.name.name] = {
				id   = Global(id),
				kind = .FUNC,
			}
		}
	}

	{ 	// Allocate all IDs for external definitions and strings.

		for d in file {
			ast.traverse(d, s, pre_func, nil)
		}

		pre_func :: proc(s: ^State, node: ^ast.Node) -> ast.FlowControl {
			#partial switch node in node.concrete_node {
			case ^ast.ExternDeclStmt:
				for decl in node.decls {
					if decl.name in s.name_map {
						continue
					}

					id := new_id(s)

					s.name_map[decl.name] = {
						id   = Global(id),
						kind = .DATA,
					}
					append(&s.external, ExternalDef{id = Global(id), name = strings.clone(decl.name)})
				}

				return .SKIP_CHILDREN
			case ^ast.StringExpr:
				string_table_get(&s.string_table, transmute(string)node.data)
				return .SKIP_CHILDREN
			}

			return .RECURSE
		}
	}

	{ 	// Register all string definitions.
		D :: struct {
			s: string,
			g: Global,
		}
		stab_data := make([]D, len(s.string_table.data))
		defer delete(stab_data)
		n := 0

		for str, id in s.string_table.data {
			stab_data[n] = {str, id}
			n += 1
		}

		slice.sort_by(stab_data, proc(l, r: D) -> bool {
			if l.s != r.s {
				return l.s < r.s
			} else {
				return l.g < r.g
			}
		})

		reserve(&s.data, len(s.string_table.data))
		for d in stab_data {
			str := d.s
			id := d.g
			ensure(len(str) % 8 == 0)
			data: [dynamic]DataElem
			reserve(&data, len(str) / 8)
			for elem in slice.reinterpret([]u64le, transmute([]byte)(str)) {
				append(&data, ir.Word(elem))
			}
			append(&s.data, DataDef{id = id, data = data[:], size = len(data)})
		}
	}

	// Register all variable and function definitions
	for d in file {
		switch node in d.concrete_def {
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
				append(&s.data, DataDef{id = Global(id), data = data[:], size = 1})
				continue
			}

			vec_id := Global(new_id(s))
			append(
				&s.data,
				DataDef{id = vec_id, data = data[:], size = max(uint(len(data[:])), uint(node.size.value))},
				DataDef{id = id, data = slice.clone([]DataElem{vec_id}), size = 1},
			)
		case ^ast.FuncDef: register_func(s, node)
		case ^ast.BadDef: panic("bad def")
		case nil: panic("nil def")
		}
	}
}

register_func :: proc(s: ^State, func: ^ast.FuncDef) {
	if name := func.name.name; name not_in s.name_map {
		s.name_map[name] = {
			id   = Global(new_id(s)),
			kind = .FUNC,
		}
	}

	ast.traverse(func, s, pre_func, nil)
	pre_func :: proc(s: ^State, node: ^ast.Node) -> ast.FlowControl {
		data, ok := node.concrete_node.(^ast.ExternDeclStmt)
		if !ok {
			return .RECURSE
		}

		for decl in data.decls {
			if name := decl.name; name not_in s.name_map {
				s.name_map[name] = {
					id   = Global(new_id(s)),
					kind = .EXTERNAL,
				}
			}

		}

		return .SKIP_CHILDREN
	}

}

FuncState :: struct {
	using state:     ^State,
	func:            ^ast.FuncDef,
	local_names:     map[string]Local,
	labels:          map[string]Label,
	args:            [dynamic]Local,
	locals:          [dynamic]StackAlloc,
	blocks:          [dynamic]Block,
	cur_block:       [dynamic]Instr,
	post_init_block: [dynamic]Instr,
}

UNDEFINED_LABEL: Label : -1

push :: proc {
	push_instr,
	push_jump,
	push_label,
}

push_instr :: proc(s: ^FuncState, instr: Instr) {
	append(&s.cur_block, instr)
}

push_jump :: proc(s: ^FuncState, a: BlockAction) {
	data: []Instr

	if len(s.cur_block) > 0 {
		data = slice.clone(s.cur_block[:])
		resize(&s.cur_block, 0)
	}

	append(&s.blocks, Block{label = Label(new_id(s)), data = data, action = a})
}

push_label :: proc(s: ^FuncState, id: Label = UNDEFINED_LABEL) -> Label {
	id := id

	if id == UNDEFINED_LABEL {
		id = Label(new_id(s))
	}

	if len(s.cur_block) > 0 {
		data := slice.clone(s.cur_block[:])
		resize(&s.cur_block, 0)

		append(&s.blocks, Block{data = data, label = Label(new_id(s))})
	}

	append(&s.blocks, Block{label = id})

	return id
}

destroy_func_state :: proc(s: ^FuncState) -> FuncDef {
	gid := s.name_map[s.func.name.name]
	ensure(gid.kind == .FUNC)

	if len(s.cur_block) > 0 {
		append(&s.blocks, Block{label = Label(new_id(s)), data = s.cur_block[:]})
	} else {
		delete(s.cur_block)
	}

	id := gid.id
	def := FuncDef {
		id     = id,
		args   = s.args[:],
		locals = s.locals[:],
		blocks = s.blocks[:],
	}

	delete(s.local_names)
	delete(s.labels)
	delete(s.post_init_block)

	state := s.state

	s^ = {
		state = state,
	}

	return def
}

compile_func :: proc(s: ^State, func: ^ast.FuncDef) {
	s := FuncState {
		state = s,
		func  = func,
	}

	// Register args
	reserve(&s.args, len(func.args))
	for arg in func.args {
		// temporary with the VALUE of the argument
		arg_id := Local(new_id(s))

		// temporary with the ADDRESS of an alloc, where arg_id will be written
		alloc_id := Local(new_id(s))

		s.local_names[arg.name] = alloc_id

		append(&s.args, arg_id)
		append(&s.locals, StackAlloc{id = alloc_id, size = 1})
		push(&s, Store{addr = alloc_id, val = arg_id})
	}

	// Register locals and labels
	{
		ast.traverse(func.body, &s, pre_func, nil)
		pre_func :: proc(s: ^FuncState, node: ^ast.Node) -> ast.FlowControl {

			#partial switch data in node.concrete_node {
			case ^ast.AutoDecl:
				if data.name.name in s.local_names {
					return .SKIP_CHILDREN
				}

				if data.size == nil {
					id := Local(new_id(s))
					s.local_names[data.name.name] = id
					append(&s.locals, StackAlloc{id = id, size = 1})
					return .SKIP_CHILDREN
				}

				size := uint(data.size.value)
				if u64(size) != data.size.value {
					panic("size overflow")
				}

				data_pointer := Local(new_id(s))
				append(&s.locals, StackAlloc{id = data_pointer, size = size})

				pointer_var := Local(new_id(s))
				append(&s.locals, StackAlloc{id = pointer_var, size = 1})

				s.local_names[data.name.name] = pointer_var

				append(&s.post_init_block, Store{addr = pointer_var, val = data_pointer})

				return .SKIP_CHILDREN
			case ^ast.LabelStmt:
				if data.label.name in s.labels {
					return .SKIP_CHILDREN
				}
				s.labels[data.label.name] = Label(new_id(s))
				return .SKIP_CHILDREN
			}

			return .RECURSE
		}
	}

	append(&s.cur_block, ..s.post_init_block[:])

	compile_stmt(&s, func.body)
	push(&s, ActionReturn(nil))

	f := destroy_func_state(&s)
	cleanup_func(&f)
	append(&s.funcs, f)
}

compile_stmt :: proc(s: ^FuncState, stmt: ^ast.Stmt) {
	switch data in stmt.concrete_stmt {
	case ^ast.BadStmt: panic("bad stmt")
	case ^ast.CompoundStmt: for stmt in data.body {
				compile_stmt(s, stmt)
			}
	case ^ast.IfStmt:
		cond := compile_rvalue(s, data.cond)
		if data.else_stmt == nil {
			body := Label(new_id(s))
			after := Label(new_id(s))
			push(s, ActionCond{cond = cond, zero_block = after, non_zero_block = body})
			push(s, body)
			compile_stmt(s, data.then_stmt)
			push(s, after)
		} else {
			then_label := Label(new_id(s))
			else_label := Label(new_id(s))
			after_label := Label(new_id(s))

			push(s, ActionCond{cond = cond, zero_block = else_label, non_zero_block = then_label})
			push(s, then_label)
			compile_stmt(s, data.then_stmt)
			push(s, ActionJump(after_label))
			push(s, else_label)
			compile_stmt(s, data.else_stmt)
			push(s, after_label)
		}
	case ^ast.WhileStmt:
		start := push_label(s)
		end := Label(new_id(s))
		cond := compile_lvalue(s, data.cond)

		body := Label(new_id(s))
		push(s, ActionCond{cond = cond, zero_block = end, non_zero_block = body})
		push(s, body)
		compile_stmt(s, data.body)
		push(s, ActionJump(start))
		push(s, end)
	case ^ast.SwitchStmt:
		val := compile_rvalue(s, data.val)

		labels := make([]Label, len(data.cases))
		defer delete(labels)

		for &label in labels {
			label = Label(new_id(s))
		}
		end := Label(new_id(s))

		for c, idx in data.cases {
			cond := Local(new_id(s))

			push(s, Instr2{dst = cond, lhs = val, rhs = Word(c.val.value), op = .EQ})
			push(s, ActionCond{cond = cond, non_zero_block = labels[idx]})
		}
		push(s, ActionJump(end))

		for c, idx in data.cases {
			push(s, labels[idx])
			compile_stmt(s, c.body)
		}
		push(s, end)

	case ^ast.GotoStmt:
		l := s.labels[data.label.name]
		push(s, ActionJump(l))
	case ^ast.ReturnStmt: if data.val == nil {
				push(s, ActionReturn(nil))
			} else {
				val := compile_rvalue(s, data.val)
				push(s, ActionReturn(val))
			}
	case ^ast.ImplicitStmt: compile_rvalue(s, data.val)
	case ^ast.LabelStmt:
		l := s.labels[data.label.name]
		push(s, l)
	case ^ast.AutoDeclStmt, ^ast.ExternDeclStmt:
	// no op
	}}

@(rodata)
AST_BIN_OP_TO_OP := #partial [ast.BinOp]BinOp {
	// Normal
	.MUL            = .MUL,
	.DIV            = .DIV,
	.MOD            = .MOD,
	.ADD            = .ADD,
	.SUB            = .SUB,
	.SHIFT_L        = .SHIFT_L,
	.SHIFT_R        = .SHIFT_R,
	.LT             = .LT,
	.LE             = .LE,
	.GT             = .GT,
	.GE             = .GE,
	.EQ             = .EQ,
	.NEQ            = .NEQ,
	.AND            = .AND,
	.OR             = .OR,
	// Assignment
	.ASSIGN_MUL     = .MUL,
	.ASSIGN_DIV     = .DIV,
	.ASSIGN_MOD     = .MOD,
	.ASSIGN_ADD     = .ADD,
	.ASSIGN_SUB     = .SUB,
	.ASSIGN_SHIFT_L = .SHIFT_L,
	.ASSIGN_SHIFT_R = .SHIFT_R,
	.ASSIGN_LT      = .LT,
	.ASSIGN_LE      = .LE,
	.ASSIGN_GT      = .GT,
	.ASSIGN_GE      = .GE,
	.ASSIGN_EQ      = .EQ,
	.ASSIGN_NEQ     = .NEQ,
	.ASSIGN_AND     = .AND,
	.ASSIGN_OR      = .OR,
}

// returns local containing bit pattern of the value
compile_rvalue :: proc(s: ^FuncState, expr: ^ast.Expr) -> Local {
	switch data in expr.concrete_expr {
	case ^ast.BadExpr: panic("bad expr")
	case ^ast.NameExpr:
		id := Local(new_id(s))
		if local, ok := s.local_names[data.name]; ok {
			push(s, Load{addr = local, dst = id})
		} else if global, ok := s.name_map[data.name]; ok {
			push(s, Load{addr = global.id, dst = id})
		} else {
			panic("unknown name")
		}
		return id
	case ^ast.IntExpr:
		id := Local(new_id(s))
		push(s, Instr1{op = .COPY, dst = id, val = data.value})
		return id
	case ^ast.StringExpr:
		id := Local(new_id(s))
		sid := string_table_get(&s.string_table, string(data.data))
		push(s, Instr1{op = .COPY, dst = id, val = sid})
		return id
	case ^ast.CallExpr:
		f := compile_rvalue(s, data.f)

		args := make([dynamic]Operand, 0, len(data.args))
		for arg in data.args {
			arg_id := compile_rvalue(s, arg)
			append(&args, arg_id)
		}

		id := Local(new_id(s))
		push(s, Call{dst = id, f = f, args = args[:]})
		return id

	case ^ast.ConditionalExpr:
		cond := compile_rvalue(s, data.cond)
		true_branch := Label(new_id(s))
		false_branch := Label(new_id(s))
		end := Label(new_id(s))
		phi_val := Local(new_id(s))

		push(s, ActionCond{cond = cond, zero_block = false_branch, non_zero_block = true_branch})

		push(s, true_branch)
		true_val := compile_rvalue(s, data.then_val)
		push(s, PhiWrite{dst = phi_val, val = true_val})
		push(s, ActionJump(end))

		push(s, false_branch)
		false_val := compile_rvalue(s, data.else_val)
		push(s, PhiWrite{dst = phi_val, val = false_val})

		push(s, end)

		return phi_val

	case ^ast.BinOpExpr: switch data.op {
			case .INDEX: // Index is a lie.
					return compile_rvalue(
						s,
						ast.init(
							&ast.UnaryOpExpr {
								op = .DEREF,
								val = ast.init(
									&ast.BinOpExpr {
										op = .ADD,
										lhs = data.lhs,
										rhs = ast.init(
											&ast.BinOpExpr {
												op = .MUL,
												lhs = data.rhs,
												rhs = ast.init(&ast.IntExpr{value = 8}),
											},
										),
									},
								),
							},
						),
					)

			case .ASSIGN:
				addr := compile_lvalue(s, data.lhs)
				val := compile_rvalue(s, data.rhs)
				push_instr(s, Store{addr = addr, val = val})
				return val

			case .ASSIGN_MUL,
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
			     .ASSIGN_OR:
				addr := compile_lvalue(s, data.lhs)
				lval := Local(new_id(s))
				push(s, Load{dst = lval, addr = addr})
				rval := compile_rvalue(s, data.rhs)
				res := Local(new_id(s))
				push(s, Instr2{dst = res, op = AST_BIN_OP_TO_OP[data.op], lhs = lval, rhs = rval})
				push(s, Store{addr = addr, val = res})
				return res

			case .MUL, .DIV, .MOD, .ADD, .SUB, .SHIFT_L, .SHIFT_R, .LT, .LE, .GT, .GE, .EQ, .NEQ, .AND, .OR:
				lhs := compile_rvalue(s, data.lhs)
				rhs := compile_rvalue(s, data.rhs)
				res := Local(new_id(s))
				push(s, Instr2{dst = res, op = AST_BIN_OP_TO_OP[data.op], lhs = lhs, rhs = rhs})
				return res
			}
	case ^ast.UnaryOpExpr: switch data.op {
			case .NOT: // Not is a lie.
					return compile_rvalue(
						s,
						ast.init(
							&ast.BinOpExpr{op = .EQ, lhs = data.val, rhs = ast.init_expr(&ast.IntExpr{value = 0})},
						),
					)

			case .NEG:
				val := compile_rvalue(s, data.val)
				id := Local(new_id(s))
				push(s, Instr1{dst = id, op = .NEG, val = val})
				return id
			case .PRE_INC:
				return compile_rvalue(
						s,
						ast.init(
							&ast.BinOpExpr {
								op = .ASSIGN_ADD,
								lhs = data.val,
								rhs = ast.init_expr(&ast.IntExpr{value = 1}),
							},
						),
					)
			case .PRE_DEC:
				return compile_rvalue(
						s,
						ast.init(
							&ast.BinOpExpr {
								op = .ASSIGN_SUB,
								lhs = data.val,
								rhs = ast.init_expr(&ast.IntExpr{value = 1}),
							},
						),
					)
			case .POST_INC:
				addr := compile_lvalue(s, data.val)
				initial := Local(new_id(s))
				push(s, Load{dst = initial, addr = addr})
				after := Local(new_id(s))
				push(s, Instr2{dst = after, op = .ADD, lhs = initial, rhs = Word(1)})
				push(s, Store{addr = addr, val = after})
				return initial
			case .POST_DEC:
				addr := compile_lvalue(s, data.val)
				initial := Local(new_id(s))
				push(s, Load{dst = initial, addr = addr})
				after := Local(new_id(s))
				push(s, Instr2{dst = after, op = .SUB, lhs = initial, rhs = Word(1)})
				push(s, Store{addr = addr, val = after})
				return initial
			case .DEREF:
				addr := compile_rvalue(s, data.val)
				id := Local(new_id(s))
				push(s, Load{dst = id, addr = addr})
				return id
			case .REF: return compile_lvalue(s, data.val)
			}
	}

	panic("bad rvalue")
}

// TODO: tests rvalue vs lvalue hard

// returns local containing address of the value
compile_lvalue :: proc(s: ^FuncState, expr: ^ast.Expr) -> Local {
	#partial switch data in expr.concrete_expr {
	case ^ast.NameExpr:
		id := Local(new_id(s))
		if local, ok := s.local_names[data.name]; ok {
			push(s, Instr1{op = .COPY, dst = id, val = local})
		} else if global, ok := s.name_map[data.name]; ok {
			// After all, why not?
			// Why shouldn't I allow writing to func or external address?
			push(s, Instr1{op = .COPY, dst = id, val = global.id})
		} else {
			panic("unknown name")
		}
		return id
	case ^ast.ConditionalExpr:
		cond := compile_rvalue(s, data.cond)
		true_branch := Label(new_id(s))
		false_branch := Label(new_id(s))
		end := Label(new_id(s))
		phi_val := Local(new_id(s))

		push(s, ActionCond{cond = cond, zero_block = false_branch, non_zero_block = true_branch})

		push(s, true_branch)
		true_val := compile_lvalue(s, data.then_val)
		push(s, PhiWrite{dst = phi_val, val = true_val})
		push(s, ActionJump(end))

		push(s, false_branch)
		false_val := compile_lvalue(s, data.else_val)
		push(s, PhiWrite{dst = phi_val, val = false_val})

		push(s, end)

		return phi_val

	case ^ast.BinOpExpr: #partial switch data.op {
			case .INDEX: // Index is a lie.
					return compile_lvalue(
						s,
						ast.init(
							&ast.UnaryOpExpr {
								op = .DEREF,
								val = ast.init(
									&ast.BinOpExpr {
										op = .ADD,
										lhs = data.lhs,
										rhs = ast.init(
											&ast.BinOpExpr {
												op = .MUL,
												lhs = data.rhs,
												rhs = ast.init(&ast.IntExpr{value = 8}),
											},
										),
									},
								),
							},
						),
					)
			case .ASSIGN:
				addr := compile_lvalue(s, data.lhs)
				tmp := compile_rvalue(s, data.rhs)
				push(s, Store{addr = addr, val = tmp})
				return addr
			case .ASSIGN_MUL,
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
			     .ASSIGN_OR:
				addr := compile_lvalue(s, data.lhs)
				lval := Local(new_id(s))
				push(s, Load{addr = addr, dst = lval})
				rval := compile_rvalue(s, data.rhs)
				res := Local(new_id(s))
				push(s, Instr2{dst = res, op = AST_BIN_OP_TO_OP[data.op], lhs = lval, rhs = rval})
				push(s, Store{addr = addr, val = res})
				return addr

			}
	case ^ast.UnaryOpExpr: #partial switch data.op {
			case .PRE_INC:
				return compile_lvalue(
						s,
						ast.init(
							&ast.BinOpExpr {
								op = .ASSIGN_ADD,
								lhs = data.val,
								rhs = ast.init_expr(&ast.IntExpr{value = 1}),
							},
						),
					)

			case .PRE_DEC:
				return compile_lvalue(
						s,
						ast.init(
							&ast.BinOpExpr {
								op = .ASSIGN_SUB,
								lhs = data.val,
								rhs = ast.init_expr(&ast.IntExpr{value = 1}),
							},
						),
					)

			case .DEREF: return compile_rvalue(s, data.val)
			}

	}
	return compile_rvalue(s, expr)
}
