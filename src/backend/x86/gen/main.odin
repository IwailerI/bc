package gen

import "core:fmt"
import "core:io"
import "core:mem"
import "core:os"
import "core:rexcode/isa/x86"
import "core:slice"
import "core:strings"

import "src:ir"

main :: proc() {
	fmt.println(`// Generated file. DO NOT EDIT.
		package x86

		import "core:rexcode/isa/x86"
		import "src:ir"
	`)

	pairs := []struct {
		name: string,
		data: CaseTable,
	} {
		{"add", ADD},
		{"sub", SUB},
		{"mul", MUL},
		{"div", DIV},
		{"mod", MOD},
		{"shift_l", SHIFT_L},
		{"shift_r", SHIFT_R},
		{"lt", LT},
		{"le", LE},
		{"gt", GT},
		{"ge", GE},
		{"eq", EQ},
		{"neq", NEQ},
		{"and", AND},
		{"or", OR},
	}

	for pair in pairs {
		emit_table_bin_op(os.to_writer(os.stdout), pair.name, pair.data)
	}
}

emit_table_bin_op :: proc(w: io.Writer, op_name: string, t: []Case) {

	fmt.wprintfln(w, "emit_op_%s :: proc(s: ^FuncCompilerState, lhs, rhs: ir.Operand, dst: ir.Local){{", op_name)
	defer fmt.wprintln(w, "}")

	fmt.wprint(
		w,
		`
			T :: enum u8 {
				GPR,
				STACK,
				IMM,
				GLOBAL,
			}
			S :: bit_field u8 {
				lhs: T | 2,
				rhs: T | 2,
				dst: T | 1,
			}

			lhs_t, rhs_t, dst_t: T

			switch lhs in lhs {
			case ir.Local:
				_, is_stack := s.locals[lhs].(StackSlot)
				lhs_t = .STACK if is_stack else .GPR
			case ir.Word: lhs_t = .IMM
			case ir.Global: lhs_t = .GLOBAL
			}

			switch rhs in rhs {
			case ir.Local:
				_, is_stack := s.locals[rhs].(StackSlot)
				rhs_t = .STACK if is_stack else .GPR
			case ir.Word: rhs_t = .IMM
			case ir.Global: rhs_t = .GLOBAL
			}

			switch dst in s.locals[dst] {
			case StackSlot: dst_t = .STACK
			case x86.GPR64: dst_t = .GPR
			}

			switch (S{lhs = lhs_t, rhs = rhs_t, dst = dst_t}) {
		`,
	)
	defer fmt.wprintln(w, "case: unreachable()\n}")

	sb: strings.Builder
	defer strings.builder_destroy(&sb)

	for lhs in OperandType {
		for rhs in OperandType {
			for dst in DstType {
				fmt.wprintfln(w, "case S{{lhs = .%s, rhs = .%s, dst = .%s}:", lhs, rhs, dst)
				fmt.wprintln(w, "switch {")
				defer fmt.wprintln(w, "}")

				write_operand :: proc(w: io.Writer, o: Operand) {
					switch o {
					case .LHS, .LHS32: fmt.wprint(w, "lhs")
					case .RHS, .RHS32: fmt.wprint(w, "rhs")
					case .DST: fmt.wprint(w, "dst")
					case .RAX, .RCX, .RDX: panic("impossible")
					case:
						c := o.(Const)
						fmt.wprintf(w, "ir.Word(%d)", c)
					}
				}

				outer: for c in t {
					types_match :=
						((c.lhs_is == {} || lhs in c.lhs_is) &&
							(c.rhs_is == {} || rhs in c.rhs_is) &&
							(c.dst_is == {} || dst in c.dst_is) &&
							lhs not_in c.lhs_is_not &&
							rhs not_in c.rhs_is_not &&
							dst not_in c.dst_is_not)

					if !types_match {
						continue
					}

					strings.builder_reset(&sb)
					for constr in c.constr {

						possible, cond := is_possible(constr, lhs, rhs, dst)
						if !possible {
							continue outer
						}

						strings.write_string(&sb, cond)
					}

					cond := strings.trim_left(strings.to_string(sb), " &")

					fmt.wprintfln(w, "case %s:", cond)

					for instr in c.instr {
						compile_instr(w, dst, lhs, rhs, instr)
					}

					if cond == "" {
						break outer
					}
				}
			}
		}
	}

}

is_possible :: proc(c: Constraint, lhs, rhs: OperandType, dst: DstType) -> (ok: bool, cond: string) {
	do_eq :: proc(
		o: Operand,
		val: OperandType,
		valname: string,
		lhs, rhs: OperandType,
		dst: DstType,
	) -> (
		ok: bool,
		cond: string,
	) {
		dst_wide: OperandType
		switch dst {
		case .GPR: dst_wide = .GPR
		case .STACK: dst_wide = .STACK
		}

		switch o {
		case .LHS: return lhs == val, fmt.aprintf("&& operand_eq(s, %s, lhs)", valname)
		case .RHS: return rhs == val, fmt.aprintf("&& operand_eq(s, %s, rhs)", valname)
		case .DST: return dst_wide == val, fmt.aprintf("&& operand_eq(s, %s, dst)", valname)
		case .RCX, .RDX, .RAX: panic("cannot eq TMP registers")
		case .LHS32: return lhs == val && val == .IMM && lhs == .IMM, fmt.aprintf("&& operand_eq(s, lhs, %s)", valname)
		case .RHS32: return lhs == val && val == .IMM && rhs == .IMM, fmt.aprintf("&& operand_eq(s, rhs, %s)", valname)
		case: return val == .IMM, fmt.aprintf("&& operand_eq(s, %s, ir.Word(%d))", valname, o.(Const))
		}
	}

	do_neq :: proc(
		o: Operand,
		val: OperandType,
		valname: string,
		lhs, rhs: OperandType,
		dst: DstType,
	) -> (
		cond: string,
	) {
		switch o {
		case .LHS: return fmt.aprintf("&& %s != lhs", valname)
		case .RHS: return fmt.aprintf("&& %s != rhs", valname)
		case .DST: return fmt.aprintf("&& %s != dst", valname)
		case .RCX, .RDX, .RAX: panic("cannot eq TMP registers")
		case .LHS32: return fmt.aprintf("&& lhs != %s", valname)
		case .RHS32: return fmt.aprintf("&& rhs != %s", valname)
		case:
			_, ok := o.(Const)
			return fmt.aprintf("&& %s != ir.Word(%d)", valname, o.(Const))
		}
	}

	switch nc in c {
	case NConstraint: switch val in nc {
			case LhsEq: return do_eq(Operand(val), lhs, "lhs", lhs, rhs, dst)
			case RhsEq: return do_eq(Operand(val), rhs, "rhs", lhs, rhs, dst)
			case LhsRange: return lhs == .IMM, fmt.aprintf(`&& in_range(lhs, %d, %d)`, val.min, val.max)
			case RhsRange: return rhs == .IMM, fmt.aprintf(`&& in_range(rhs, %d, %d)`, val.min, val.max)
			case: unreachable()
			}
	case Not: switch val in nc {
			case LhsEq: return true, do_neq(Operand(val), lhs, "lhs", lhs, rhs, dst)
			case RhsEq: return true, do_neq(Operand(val), rhs, "rhs", lhs, rhs, dst)
			case LhsRange: return true, fmt.aprintf(`&& !in_range(lhs, %d, %d)`, val.min, val.max)
			case RhsRange: return true, fmt.aprintf(`&& !in_range(rhs, %d, %d)`, val.min, val.max)
			case: unreachable()
			}
	case: unreachable()
	}
}

compile_instr :: proc(w: io.Writer, dst: DstType, lhs, rhs: OperandType, i: Instr) {
	a: mem.Dynamic_Arena
	mem.dynamic_arena_init(&a)
	defer mem.dynamic_arena_destroy(&a)

	context.temp_allocator = mem.dynamic_arena_allocator(&a)

	{
		context.allocator = context.temp_allocator
		lhs_type: string
		rhs_type: string
		dst_type: string

		lhs_global: bool
		rhs_global: bool

		lhs_ref: string
		rhs_ref: string
		dst_ref: string

		switch lhs {
		case .IMM:
			lhs_type = "imm64"
			lhs_ref = "i64(lhs.(ir.Word))"
		case .GLOBAL:
			lhs_type = "global"
			lhs_ref = "s.globals[lhs.(ir.Global)]"
			lhs_global = true
		case .STACK:
			lhs_type = "m64"
			lhs_ref = "stack_slot_mem(s.locals[lhs.(ir.Local)].(StackSlot))"
		case .GPR:
			lhs_type = "r64"
			lhs_ref = "s.locals[lhs.(ir.Local)].(x86.GPR64)"
		}

		switch rhs {
		case .IMM:
			rhs_type = "imm64"
			rhs_ref = "i64(rhs.(ir.Word))"
		case .GLOBAL:
			rhs_type = "global"
			rhs_ref = "s.globals[rhs.(ir.Global)]"
			rhs_global = true
		case .STACK:
			rhs_type = "m64"
			rhs_ref = "stack_slot_mem(s.locals[rhs.(ir.Local)].(StackSlot))"
		case .GPR:
			rhs_type = "r64"
			rhs_ref = "s.locals[rhs.(ir.Local)].(x86.GPR64)"
		}

		switch dst {
		case .GPR:
			dst_type = "r64"
			dst_ref = "s.locals[dst].(x86.GPR64)"
		case .STACK:
			dst_type = "m64"
			dst_ref = "x86.mem64(x86.mem_base_disp(x86.RSP, -i32(s.locals[dst].(StackSlot) * 8)))"
		}

		has_globals := false

		param_types: [dynamic]string = make([dynamic]string, 0, len(i.ops))
		arguments: [dynamic]string = make([dynamic]string, 0, len(i.ops))

		for operand in i.ops {
			s: string
			switch operand {
			case .LHS:
				s = lhs_type
				has_globals |= lhs_global
				append(&arguments, lhs_ref)
			case .LHS32:
				s = "imm32"
				append(&arguments, fmt.aprintf("i32(%s)", lhs_ref))
			case .RHS:
				has_globals |= rhs_global
				s = rhs_type
				append(&arguments, rhs_ref)
			case .RHS32:
				s = "imm32"
				append(&arguments, fmt.aprintf("i32(%s)", rhs_ref))
			case .DST:
				s = dst_type
				append(&arguments, dst_ref)
			case .RAX:
				s = "r64"
				append(&arguments, ".RAX")
			case .RDX:
				s = "r64"
				append(&arguments, ".RDX")
			case .RCX:
				s = "r64"
				append(&arguments, ".RCX")
			case .AL:
				s = "r8"
				append(&arguments, ".AL")
			case:
				s = "imm64"
				append(&arguments, fmt.aprint(i64(operand.(ir.Word))))
			}
			append(&param_types, s)
		}

		params := strings.join(param_types[:], "_")
		args := strings.join(arguments[:], ", ")

		prefix := "x86."
		if has_globals {
			prefix = ""
		}

		if len(args) == 0 {
			fmt.wprintfln(w, "\t%semit_%s(&s.instr_buf)", prefix, x86.mnemonic_to_string(i.m, true))
		} else {
			fmt.wprintfln(
				w,
				"\t%semit_%s_%s(&s.instr_buf, %s)",
				prefix,
				x86.mnemonic_to_string(i.m, true),
				params,
				args,
			)
		}
	}
}

instr_eq :: proc(lhs, rhs: Instr) -> bool {
	return lhs.m == rhs.m && slice.equal(lhs.ops, rhs.ops)
}
