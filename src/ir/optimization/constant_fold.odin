package optimization

import "src:ir"

// constant folds all that is foldable
// inlines all COPY operations
// removes all unused instructions
constant_fold :: proc(def: ^ir.FuncDef) -> (replaced: bool) {
	uses: map[ir.Local]int
	replace_with: map[ir.Local]ir.Operand
	pinned: map[ir.Local]struct{}

	defer delete(uses)
	defer delete(replace_with)
	defer delete(pinned)

	// first pass: compute uses, replace_with, pinned
	for &block in def.blocks {
		for &instr in block.data {
			dst: ir.Local
			is_const := false
			val: ir.Operand

			switch i in instr {
			case ir.Call:
				pinned[i.f.(ir.Local) or_else 0] = {}
				uses[i.f.(ir.Local) or_else 0] += 1
				for arg in i.args {
					uses[arg.(ir.Local) or_continue] += 1
				}
			case ir.Store:
				uses[i.addr.(ir.Local) or_else 0] += 1
				uses[i.val.(ir.Local) or_else 0] += 1
			case ir.Load:
				uses[i.addr.(ir.Local) or_else 0] += 1
				pinned[i.dst] = {}
			case ir.PhiWrite: uses[i.val.(ir.Local) or_else 0] += 1
			case ir.Instr2:
				dst = i.dst
				uses[i.lhs.(ir.Local) or_else 0] += 1
				uses[i.rhs.(ir.Local) or_else 0] += 1

				lhs_val, lhs_known := i.lhs.(ir.Word)
				rhs_val, rhs_known := i.rhs.(ir.Word)

				switch {
				case i.op == .DIV || i.op == .MOD:
					can_overflow := (!lhs_known || i64(lhs_val) == min(i64)) && (!rhs_known || i64(rhs_val) == -1)
					div_zero := !rhs_known || rhs_val == 0

					switch {
					case can_overflow || div_zero: pinned[i.dst] = {}
					case i.lhs == ir.Word(0):
						is_const = true
						val = ir.Word(0)
					case i.op == .DIV && i.rhs == ir.Word(1):
						is_const = true
						val = i.lhs
					case i.op == .MOD && i.rhs == ir.Word(1):
						is_const = true
						val = ir.Word(0)
					}

				case lhs_known && rhs_known:
					is_const = true
					switch i.op {
					case .ADD: val = ir.Word(i64(lhs_val) + i64(rhs_val))
					case .SUB: val = ir.Word(i64(lhs_val) - i64(rhs_val))
					case .MUL: val = ir.Word(i64(lhs_val) * i64(rhs_val))
					case .DIV: val = ir.Word(i64(lhs_val) / i64(rhs_val))
					case .MOD: val = ir.Word(i64(lhs_val) % i64(rhs_val))
					case .SHIFT_L: val = ir.Word(lhs_val << (rhs_val & 0x3f))
					case .SHIFT_R: val = ir.Word(lhs_val >> (rhs_val & 0x3f))
					case .LT: val = ir.Word(i64(lhs_val) < i64(rhs_val))
					case .LE: val = ir.Word(i64(lhs_val) <= i64(rhs_val))
					case .GT: val = ir.Word(i64(lhs_val) > i64(rhs_val))
					case .GE: val = ir.Word(i64(lhs_val) >= i64(rhs_val))
					case .EQ: val = ir.Word(i64(lhs_val) == i64(rhs_val))
					case .NEQ: val = ir.Word(i64(lhs_val) != i64(rhs_val))
					case .AND: val = ir.Word(lhs_val & rhs_val)
					case .OR: val = ir.Word(lhs_val | rhs_val)
					}
				case (i.op == .MUL && i.lhs == ir.Word(0)) ||
				     (i.op == .MUL && i.rhs == ir.Word(0)) ||
				     (i.op == .SHIFT_L && rhs_known && (rhs_val & 0x3f) == 0) ||
				     (i.op == .SHIFT_R && rhs_known && (rhs_val & 0x3f) == 0) ||
				     (i.op == .AND && i.lhs == ir.Word(0)) ||
				     (i.op == .AND && i.rhs == ir.Word(0)) ||
				     (i.op == .NEQ && i.lhs == i.rhs) ||
				     (i.op == .LT && i.lhs == i.rhs) ||
				     (i.op == .GT && i.lhs == i.rhs):
					val = ir.Word(0)
					is_const = true
				case (i.op == .ADD && i.lhs == ir.Word(0)) ||
				     (i.op == .MUL && i.lhs == ir.Word(1)) ||
				     (i.op == .OR && i.lhs == ir.Word(0)) ||
				     (i.op == .AND && i.lhs == ir.Word(max(u64))):
					val = i.rhs
					is_const = true
				case (i.op == .ADD && i.rhs == ir.Word(0)) ||
				     (i.op == .MUL && i.rhs == ir.Word(1)) ||
				     (i.op == .OR && i.rhs == ir.Word(0)) ||
				     (i.op == .AND && i.rhs == ir.Word(max(u64))):
					val = i.lhs
					is_const = true
				case i.op == .OR && (i.lhs == ir.Word(max(u64)) || i.rhs == ir.Word(max(u64))):
					val = ir.Word(max(u64))
					is_const = true
				case (i.op == .EQ && i.lhs == i.rhs) ||
				     (i.op == .LE && i.lhs == i.rhs) ||
				     (i.op == .GE && i.lhs == i.rhs):
					val = ir.Word(1)
					is_const = true
				}

			case ir.Instr1:
				dst = i.dst
				uses[i.val.(ir.Local) or_else 0] += 1

				val, is_const = i.val.(ir.Word)

				switch {
				case i.op == .COPY:
					val = i.val
					is_const = true
				case is_const && i.op == .NEG: val = u64(-i64(i.val.(ir.Word)))
				}
			case nil:
			case: panic("invalid instrction")
			}

			if is_const && dst != 0 && dst in pinned {
				replaced = true
				replace_with[dst] = val
				instr = nil
			}
		}

		switch a in block.action {
		case ir.ActionJump:
		case ir.ActionReturn: uses[ir.Operand(a).(ir.Local) or_else 0] += 1
		case ir.ActionCond: uses[a.cond.(ir.Local) or_else 0] += 1
		}
	}

	replace_op :: proc(r: map[ir.Local]ir.Operand, op: ir.Operand, replaced: ^bool) -> ir.Operand {
		local, ok := op.(ir.Local)
		if !ok {
			return op
		}

		replacement, found := r[local]
		if !found {
			return op
		}

		if replacement != op {
			replaced^ = true
		}

		return replacement
	}

	// Second pass: apply changes
	for &block in def.blocks {
		for &instr in block.data {
			dst: ir.Local
			switch &i in instr {
			case ir.Instr2:
				dst = i.dst
				i.lhs = replace_op(replace_with, i.lhs, &replaced)
				i.rhs = replace_op(replace_with, i.rhs, &replaced)
			case ir.Instr1:
				dst = i.dst
				i.val = replace_op(replace_with, i.val, &replaced)
			case ir.Load: i.addr = replace_op(replace_with, i.addr, &replaced)
			case ir.Store:
				i.addr = replace_op(replace_with, i.addr, &replaced)
				i.val = replace_op(replace_with, i.val, &replaced)
			case ir.Call:
				i.f = replace_op(replace_with, i.f, &replaced)
				for &arg in i.args {
					arg = replace_op(replace_with, arg, &replaced)
				}
				if i.dst != 0 && uses[i.dst] == 0 {
					i.dst = 0
					replaced = true
				}
			case ir.PhiWrite: i.val = replace_op(replace_with, i.val, &replaced)
			}

			if dst != 0 && uses[dst] == 0 && dst not_in pinned {
				// no need to free memory here: function calls are never eliminated and no other instruction has heap data
				instr = nil
				replaced = true
			}
		}

		n := 0
		for val in block.data {
			if val != nil {
				block.data[n] = val
				n += 1
			}
		}

		block.data = block.data[:n]
	}

	return replaced
}
