package qbe

import "core:fmt"
import "core:io"

import "../../ast"

compile :: proc(w: io.Writer, file: []^ast.Def) {
	s := CompilerState {
		w            = w,
		global_names = make(map[string]struct{}),
	}

	defer delete(s.global_names)

	s.st = string_table_make(&s.counter)
	defer string_table_destroy(&s.st)

	for def in file {
		switch def in def.concrete_def {
		case ^ast.FuncDef: s.global_names[def.name.name] = {}
		case ^ast.VarDef: s.global_names[def.name.name] = {}
		case ^ast.BadDef: panic("bad def")
		case: panic("invalid def")
		}
	}

	for def in file {
		switch def in def.concrete_def {
		case ^ast.FuncDef: compile_func(&s, def)
		case ^ast.VarDef: compile_var_def(&s, def)
		case ^ast.BadDef: panic("bad def")
		case: panic("invalid def")
		}
	}

	for _, b in s.st.data {
		for &r in b {
			compile_string_record(&s, &r)
		}
	}
}

@(private)
CompilerState :: struct {
	w:            io.Writer,
	st:           StringTable,
	counter:      int,
	global_names: map[string]struct{},
}

@(private)
alloc_id :: proc(s: ^CompilerState) -> int {
	s.counter += 1
	return s.counter
}

@(private)
zero_block :: proc(s: ^CompilerState, base_prefix: string, base_id: int, size: int) {
	if size <= 0 {
		return
	}

	i := alloc_id(s)
	addr := alloc_id(s)
	start := alloc_id(s)
	end := alloc_id(s)

	fmt.wprintfln(s.w, "\t; zero out block %s%d[:%d*8]", base_prefix, base_id, size)
	fmt.wprintfln(s.w, "\t%%i_%d =l copy %d", i, size)
	fmt.wprintfln(s.w, "\t%%addr_%d =l copy %s%d", addr, base_prefix, base_id)
	fmt.wprintfln(s.w, "@start_%d", start)
	fmt.wprintfln(s.w, "\tstorel 0, %%addr_%d", addr)
	fmt.wprintfln(s.w, "\t%%addr_%d =l add %%addr_%d, 8", addr, addr)
	fmt.wprintfln(s.w, "\t%%i_%d =l sub %%i_%d, 1", i, i)
	fmt.wprintfln(s.w, "\tjnz %%i_%d, @start_%d, @end_%d", i, start, end)
	fmt.wprintfln(s.w, "@end_%d", end)
}

@(private)
compile_func :: proc(s: ^CompilerState, func: ^ast.FuncDef) {
	fmt.wprintf(s.w, "function l $%s (", func.name.name)
	for arg in func.args {
		fmt.wprintf(s.w, "l %s, ", arg.name)
	}
	fmt.wprintfln(s.w, ") {{\n@start")

	// allocate all variables
	pre_func :: proc(s: ^CompilerState, node: ^ast.Node) -> ast.FlowControl {
		#partial switch node in node.concrete_node {
		case ^ast.AutoDecl:
			if node.size == nil || node.size.value == 0 {
				// single slot
				fmt.wprintfln(s.w, "\t%%user_data_%s =l alloc8 8", node.name.name)
				fmt.wprintfln(s.w, "\tstorel 0, %%user_data_%s", node.name.name)
			} else {
				// vector
				vec := alloc_id(s)
				fmt.wprintfln(s.w, "\t%%vec_data_%d =l alloc8 %d", vec, node.size.value * 8)
				zero_block(s, "%vec_data_", vec, int(node.size.value))

				fmt.wprintfln(s.w, "\t%%user_data_%s =l alloc8 8", node.name.name)
				fmt.wprintfln(s.w, "\tstorel %%vec_data_%d, %%user_data_%s", vec, node.name.name)
			}
			return .SKIP_CHILDREN
		case ^ast.ExternDeclStmt:
			for decl in node.decls {
				fmt.wprintfln(s.w, "\t%%user_data_%s =l alloc8 8", decl.name)
				fmt.wprintfln(s.w, "\tstorel $%s, %%user_data_%s ; external", decl.name, decl.name)
			}
			return .SKIP_CHILDREN
		case: return .RECURSE
		}
	}
	ast.traverse(func, s, pre_func, nil)

	compile_stmt(s, func.body)
	fmt.wprintfln(s.w, "\n@end\n\tret\n}")
}

@(private)
compile_stmt :: proc(s: ^CompilerState, stmt: ^ast.Stmt) {
	switch stmt in stmt.concrete_stmt {
	case nil: panic("nil stmt")
	case ^ast.BadStmt: panic("bad stmt")
	case ^ast.CompoundStmt: for child in stmt.body {
				compile_stmt(s, child)
			}
	case ^ast.IfStmt:
		cond := compile_rvalue(s, stmt.cond)
		then_block := alloc_id(s)
		else_block := alloc_id(s)

		fmt.wprintfln(s.w, "\tjnz %%tmp_%d, @then_%d, @else_%d", cond, then_block, else_block)
		fmt.wprintfln(s.w, "@then_%d", then_block)
		compile_stmt(s, stmt.then_stmt)
		fmt.wprintfln(s.w, "@else_%d", else_block)
		if stmt.else_stmt != nil {
			compile_stmt(s, stmt.else_stmt)
		}

	case ^ast.WhileStmt:
		cond_block := alloc_id(s)
		body_block := alloc_id(s)
		end_block := alloc_id(s)

		fmt.wprintfln(s.w, "@while_cond_%d", cond_block)
		cond_tmp := compile_rvalue(s, stmt.cond)
		fmt.wprintfln(s.w, "\tjnz %%tmp_%d, @while_body_%d, @while_end_%d", cond_tmp, body_block, end_block)

		fmt.wprintfln(s.w, "@while_body_%d", body_block)
		compile_stmt(s, stmt.body)
		fmt.wprintfln(s.w, "\tjmp @while_cond_%d", cond_block)

		fmt.wprintfln(s.w, "@while_end_%d", end_block)

	case ^ast.GotoStmt: fmt.wprintfln(s.w, "\tjmp @user_label_%s", stmt.label.name)
	case ^ast.ReturnStmt: if stmt.val != nil {
				val_tmp := compile_rvalue(s, stmt.val)
				fmt.wprintfln(s.w, "\tret %%tmp_%d", val_tmp)
			} else {
				fmt.wprintfln(s.w, "\tret")
			}

	case ^ast.ImplicitStmt: compile_rvalue(s, stmt.val)
	case ^ast.LabelStmt: fmt.wprintfln(s.w, "@user_label_%s", stmt.label.name)
	case ^ast.SwitchStmt:
		if len(stmt.cases) == 0 {
			return
		}

		// currently a chain of if-else if statements
		val := compile_rvalue(s, stmt.val)
		id := alloc_id(s)

		for c, i in stmt.cases {
			fmt.wprintfln(s.w, "@case_%d_eval_%d", i, id)
			t := alloc_id(s)
			fmt.wprintfln(s.w, "\t%%eq_%d =l eq %%tmp_%d, %d", t, val, c.val.value)
			fmt.wprintfln(s.w, "\tjnz %%eq_%d, @case_%d_exec_%d, @case_%d_eval_%d", i, id, i + 1, id)
		}
		fmt.wprintfln(s.w, "@case_%d_eval_%d ; no matching case", len(stmt.cases), id)
		fmt.wprintfln(s.w, "\tjmp @case_%d_exec_%d", len(stmt.cases), id)
		for c, i in stmt.cases {
			fmt.wprintfln(s.w, "@case_%d_exec_%d", i, id)
			compile_stmt(s, c.body)
		}
		fmt.wprintfln(s.w, "@case_%d_exec_%d ; switch end", len(stmt.cases), id)
	case ^ast.AutoDeclStmt, ^ast.ExternDeclStmt: // no-op, already compiled
	}
}

@(private)
compile_rvalue :: proc(s: ^CompilerState, expr: ^ast.Expr) -> int {
	id := alloc_id(s)
	switch expr in expr.concrete_expr {
	case nil: panic("nil expr")
	case ^ast.BadExpr: panic("bad expr")
	case ^ast.NameExpr: if expr.name in s.global_names {
				fmt.wprintfln(s.w, "\t%%tmp_%d =l loadl $%s", id, expr.name)
			} else {
				fmt.wprintfln(s.w, "\t%%tmp_%d =l loadl %%user_data_%s", id, expr.name)
			}
	case ^ast.IntExpr: fmt.wprintfln(s.w, "\t%%tmp_%d =l copy %d", id, expr.value)
	case ^ast.StringExpr:
		string_id := string_table_get(&s.st, expr.data)
		fmt.wprintfln(s.w, "\t%%tmp_%d =l copy $string_%d", id, string_id)
	case ^ast.ConditionalExpr:
		cond := compile_rvalue(s, expr.cond)

		true_branch := alloc_id(s)
		false_branch := alloc_id(s)
		end_branch := alloc_id(s)

		fmt.wprintfln(
			s.w,
			"\tjnz %%tmp_%d, @conditional_true_%d, @conditional_false_%d",
			cond,
			true_branch,
			false_branch,
		)

		fmt.wprintfln(s.w, "@conditional_true_%d", true_branch)
		true_val := compile_rvalue(s, expr.then_val)
		fmt.wprintfln(s.w, "\t%%tmp_%d =l copy %%tmp_%d", id, true_val)
		fmt.wprintfln(s.w, "\tjmp @conditional_end_%d", end_branch)

		fmt.wprintfln(s.w, "@conditional_false_%d", false_branch)
		false_val := compile_rvalue(s, expr.else_val)
		fmt.wprintfln(s.w, "\t%%tmp_%d =l copy %%tmp_%d", id, false_val)
		fmt.wprintfln(s.w, "\tjmp @conditional_end_%d", end_branch)

		fmt.wprintfln(s.w, "@conditional_end_%d", end_branch)

	case ^ast.CallExpr:
		f := compile_rvalue(s, expr.f)
		args := make([dynamic]int, len(expr.args))
		for arg, i in expr.args {
			args[i] = compile_rvalue(s, arg)
		}

		fmt.wprintf(s.w, "\t%%tmp_%d =l call %%tmp_%d (", id, f)
		for arg in args {
			fmt.wprintf(s.w, "l %%tmp_%d, ", arg)
		}
		fmt.wprintfln(s.w, ")")

	case ^ast.UnaryOpExpr: switch expr.op {
			case .NEG:
				val := compile_rvalue(s, expr.val)
				fmt.wprintfln(s.w, "\t%%tmp_%d =l neg %%tmp_%d", id, val)
			case .NOT:
				val := compile_rvalue(s, expr.val)
				fmt.wprintfln(s.w, "\t%%tmp_%d =l eq %%tmp_%d, 0", id, val)
			case .DEREF:
				val := compile_rvalue(s, expr.val)
				fmt.wprintfln(s.w, "\t%%tmp_%d =l loadl %%tmp_%d", id, val)
			case .REF:
				lval := compile_lvalue(s, expr.val)
				fmt.wprintfln(s.w, "\t%%tmp_%d =l copy %%lvalue_%d", id, lval)
			case .PRE_INC:
				lval := compile_lvalue(s, expr.val)
				fmt.wprintfln(s.w, "\t%%tmp_%d =l loadl %%lvalue_%d", id, lval)
				fmt.wprintfln(s.w, "\t%%tmp_%d =l add %%tmp_%d, 1", id, id)
				fmt.wprintfln(s.w, "\tstorel %%tmp_%d, %%lvalue_%d", id, lval)
			case .PRE_DEC:
				lval := compile_lvalue(s, expr.val)
				fmt.wprintfln(s.w, "\t%%tmp_%d =l loadl %%lvalue_%d", id, lval)
				fmt.wprintfln(s.w, "\t%%tmp_%d =l sub %%tmp_%d, 1", id, id)
				fmt.wprintfln(s.w, "\tstorel %%tmp_%d, %%lvalue_%d", id, lval)
			case .POST_INC:
				lval := compile_lvalue(s, expr.val)
				t := alloc_id(s)
				fmt.wprintfln(s.w, "\t%%tmp_%d =l loadl %%lvalue_%d", id, lval)
				fmt.wprintfln(s.w, "\t%%tmp_%d =l add %%tmp_%d, 1", t, id)
				fmt.wprintfln(s.w, "\tstorel %%tmp_%d, %%lvalue_%d", t, lval)
			case .POST_DEC:
				lval := compile_lvalue(s, expr.val)
				t := alloc_id(s)
				fmt.wprintfln(s.w, "\t%%tmp_%d =l loadl %%lvalue_%d", id, lval)
				fmt.wprintfln(s.w, "\t%%tmp_%d =l sub %%tmp_%d, 1", t, id)
				fmt.wprintfln(s.w, "\tstorel %%tmp_%d, %%lvalue_%d", t, lval)
			case: panic("bad op")
			}
	case ^ast.BinOpExpr:
		compile_bin_op :: proc(s: ^CompilerState, expr: ^ast.BinOpExpr, op: string, id: int) {
			lhs := compile_rvalue(s, expr.lhs)
			rhs := compile_rvalue(s, expr.rhs)
			fmt.wprintfln(s.w, "\t%%tmp_%d =l %s %%tmp_%d, %%tmp_%d", id, op, lhs, rhs)
		}
		switch expr.op {
		case .INDEX,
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
		     .ASSIGN_OR:
			lval := compile_lvalue(s, expr)
			fmt.wprintfln(s.w, "\t%%tmp_%d =l loadl %%lvalue_%d", id, lval)
		case .MUL: compile_bin_op(s, expr, "mul", id)
		case .DIV: compile_bin_op(s, expr, "div", id)
		case .MOD: compile_bin_op(s, expr, "rem", id)
		case .ADD: compile_bin_op(s, expr, "add", id)
		case .SUB: compile_bin_op(s, expr, "sub", id)
		case .SHIFT_L: compile_bin_op(s, expr, "shl", id)
		case .SHIFT_R: compile_bin_op(s, expr, "shr", id)
		case .LT: compile_bin_op(s, expr, "slt", id)
		case .LE: compile_bin_op(s, expr, "sle", id)
		case .GT: compile_bin_op(s, expr, "sgt", id)
		case .GE: compile_bin_op(s, expr, "sge", id)
		case .EQ: compile_bin_op(s, expr, "eq", id)
		case .NEQ: compile_bin_op(s, expr, "ne", id)
		case .AND: compile_bin_op(s, expr, "and", id)
		case .OR: compile_bin_op(s, expr, "or", id)
		case: panic("bad bin op")
		}
	}

	return id
}

@(private)
compile_lvalue :: proc(s: ^CompilerState, expr: ^ast.Expr) -> int {
	compile_assign_op :: proc(s: ^CompilerState, id: int, expr: ^ast.BinOpExpr, op: string) {
		target := compile_lvalue(s, expr.lhs)
		target_val := alloc_id(s)
		fmt.wprintfln(s.w, "\t%%tmp_%d =l loadl %%lvalue_%d", target_val, target)
		arg_val := compile_rvalue(s, expr.rhs)
		res := alloc_id(s)
		fmt.wprintfln(s.w, "\t%%tmp_%d =l %s %%tmp_%d, %%tmp_%d", res, op, target_val, res)
		fmt.wprintfln(s.w, "\tstorel %%tmp_%d, %%lvalue_%d", res, target)
		fmt.wprintfln(s.w, "\t%%lvalue_%d = copy %%lvalue_%d", id, target)
	}

	id := alloc_id(s)
	#partial switch expr in expr.concrete_expr {
	case ^ast.NameExpr: if expr.name in s.global_names {
				fmt.wprintfln(s.w, "\t%%lvalue_%d =l copy $%s", id, expr.name)
			} else {
				fmt.wprintfln(s.w, "\t%%lvalue_%d =l copy %%user_data_%s", id, expr.name)
			}
	case ^ast.ConditionalExpr:
		cond := compile_rvalue(s, expr.cond)

		true_branch := alloc_id(s)
		false_branch := alloc_id(s)
		end_branch := alloc_id(s)

		fmt.wprintfln(
			s.w,
			"\tjnz %%tmp_%d, @conditional_true_%d, @conditional_false_%d",
			cond,
			true_branch,
			false_branch,
		)

		fmt.wprintfln(s.w, "@conditional_true_%d", true_branch)
		true_val := compile_lvalue(s, expr.then_val)
		fmt.wprintfln(s.w, "\t%%lvalue_%d =l copy %%lvalue_%d", id, true_val)
		fmt.wprintfln(s.w, "\tjmp @conditional_end_%d", end_branch)

		fmt.wprintfln(s.w, "@conditional_false_%d", false_branch)
		false_val := compile_lvalue(s, expr.else_val)
		fmt.wprintfln(s.w, "\t%%lvalue_%d =l copy %%lvalue_%d", id, false_val)
		fmt.wprintfln(s.w, "\tjmp @conditional_end_%d", end_branch)

		fmt.wprintfln(s.w, "@conditional_end_%d", end_branch)
	case ^ast.BinOpExpr: #partial switch expr.op {
			case .INDEX:
				base := compile_rvalue(s, expr.lhs)
				index := compile_rvalue(s, expr.rhs)
				fmt.wprintfln(s.w, "\t%%lvalue_%d = add %%tmp_%d, %%tmp_%d", id, base, index)
			case .ASSIGN:
				target := compile_lvalue(s, expr.lhs)
				val := compile_rvalue(s, expr.rhs)
				fmt.wprintfln(s.w, "\tstorel %%tmp_%d, %%lvalue_%d", val, target)
				fmt.wprintfln(s.w, "\t%%lvalue_%d = copy %%lvalue_%d", id, target)
			case .ASSIGN_MUL: compile_assign_op(s, id, expr, "mul")
			case .ASSIGN_DIV: compile_assign_op(s, id, expr, "div")
			case .ASSIGN_MOD: compile_assign_op(s, id, expr, "rem")
			case .ASSIGN_ADD: compile_assign_op(s, id, expr, "add")
			case .ASSIGN_SUB: compile_assign_op(s, id, expr, "sub")
			case .ASSIGN_SHIFT_L: compile_assign_op(s, id, expr, "shl")
			case .ASSIGN_SHIFT_R: compile_assign_op(s, id, expr, "shr")
			case .ASSIGN_LT: compile_assign_op(s, id, expr, "slt")
			case .ASSIGN_LE: compile_assign_op(s, id, expr, "sle")
			case .ASSIGN_GT: compile_assign_op(s, id, expr, "sgt")
			case .ASSIGN_GE: compile_assign_op(s, id, expr, "sge")
			case .ASSIGN_EQ: compile_assign_op(s, id, expr, "eq")
			case .ASSIGN_NEQ: compile_assign_op(s, id, expr, "ne")
			case .ASSIGN_AND: compile_assign_op(s, id, expr, "and")
			case .ASSIGN_OR: compile_assign_op(s, id, expr, "or")
			case: panic("not an lvalue")
			}
	case ^ast.UnaryOpExpr:
		if expr.op != .DEREF {
			panic("not an lvalue")
		}

		val := compile_rvalue(s, expr.val)
		fmt.wprintfln(s.w, "\t%%lavlue_%d =l copy %%tmp_%d", id, val)

	case: panic("not an lvalue")
	}

	return id
}

@(private)
compile_var_def :: proc(s: ^CompilerState, def: ^ast.VarDef) {
	if def.size == nil {
		// we are defining a vector
		// basically data :: [N]u64
		fmt.wprintf(s.w, "data $user_data_%s = {{ l", def.name.name)
		for val in def.vals {
			switch val in val {
			case ^ast.IntExpr: fmt.wprintf(s.w, " %d", val.value)
			case ^ast.NameExpr: fmt.wprintf(s.w, " $%s", val.name)
			}
		}
		fmt.wprintfln(s.w, "}")
	} else {
		// we are defining an anonymous vector and pointer to it
		// basically data :: ^[N]u64

		id := alloc_id(s)

		fmt.wprintf(s.w, "data $unnamed_data_%d = { l", id)
		for val in def.vals {
			switch val in val {
			case ^ast.IntExpr: fmt.wprintf(s.w, " %d", val.value)
			case ^ast.NameExpr: fmt.wprintf(s.w, " $%s", val.name)
			}
		}

		if u64(len(def.vals)) < def.size.value {
			if len(def.vals) > 0 {
				fmt.wprintf(s.w, ",")
			}
			fmt.wprintf(s.w, " z %d", (def.size.value - u64(len(def.vals))) * 8)
		}

		fmt.wprintfln(s.w, "}")

		fmt.wprintfln(s.w, "}")
		fmt.wprintfln(s.w, "data $user_data_%s = { l $unnamed_data_%d }", def.name.name, id)
	}
}

compile_string_record :: proc(s: ^CompilerState, rec: ^StringTableRecord) {
	fmt.wprintf(s.w, "data $string_%s = { l")
	for val in rec.data {
		fmt.wprintf(s.w, " %d", val)
	}
	fmt.wprintfln(s.w, " -1}")
}
