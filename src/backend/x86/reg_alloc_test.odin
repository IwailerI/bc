#+test
#+private file
package x86

import "core:log"
import "core:rexcode/isa/x86"
import "core:slice"
import "core:testing"

import "src:ir"
import "src:ir/passes"

do_test_reg_alloc :: proc(t: ^testing.T, func: ir.FuncDef) {
	g := passes.compute(func, passes.NEED_INTERFERENCE | passes.NEED_LOCALS)
	defer passes.destroy_block_graph(g)

	res := func_reg_alloc(g.interference, g.locals, func.args)
	defer delete(res)

	log.debugf("register allocation: %#w", res)

	max_slot: StackSlot = -1
	slots_used: map[StackSlot]struct{}
	defer delete(slots_used)

	for local, slot in res {
		if slot == nil {
			log.error("local %w was allocated a nil slot", local)
			continue
		}

		if reg, ok := slot.(x86.GPR64); ok && !slice.contains(REG_ALLOC_SEQ[:], reg) {
			log.errorf("invalid register %w allocated for local %w", reg, local)
		}

		if sslot, ok := slot.(StackSlot); ok {
			if sslot < 0 {
				log.errorf("bad stack slot %w allocated for local %w", sslot, local)
			}

			max_slot = max(max_slot, sslot)
			slots_used[sslot] = {}
		}
	}

	for ss in StackSlot(0) ..= max_slot {
		if ss not_in slots_used {
			log.errorf("stack slot %w is unused", ss)
		}
	}

	for inter in g.interference {
		s1, ok1 := res[inter.x]
		s2, ok2 := res[inter.y]

		if !ok1 {
			log.errorf("no slot allocated for %w", inter.x)
		}

		if !ok2 {
			log.errorf("no slot allocated for %w", inter.y)
		}

		if ok1 && ok2 && s1 == s2 {
			log.errorf("same slot allocated for %w", inter)
		}
	}
}

@(test)
test_reg_alloc_regular_file :: proc(t: ^testing.T) {
	// external $3 = "putchar"
	//
	// func $2(%5, %6): ; printnt(n, b)
	//     stack %5[1] ; arg n
	//     stack %6[1] ; arg b
	//     stack %7[1] ; local a
	//
	// @14:
	//     %8 = LOAD %5
	//     %9 = LOAD %6
	//     %10 = %8 DIV %9
	//     %7 STORE %10
	//
	//     cond %10 nz=@12 z=@27
	//
	// @12:
	//     %11 = LOAD $2
	//     %12 = LOAD %7
	//     %13 = LOAD %6
	//     _ = CALL %11(%12, %13)
	//
	// @27:
	//     %14 = LOAD $3
	//     %15 = LOAD %5
	//     %16 = LOAD %6
	//     %17 = %15 MOD %16
	//     %18 = %17 ADD 48
	//     _ = CALL %14(%18)
	//     ret
	func := ir.FuncDef {
		id     = 2,
		args   = {5, 6},
		locals = {{id = 7, size = 1}},
		blocks = {
			{
				label = 14,
				data = {
					ir.Load{dst = 8, addr = ir.Local(5)},
					ir.Load{dst = 9, addr = ir.Local(6)},
					ir.Instr2{dst = 10, op = .DIV, lhs = ir.Local(8), rhs = ir.Local(9)},
					ir.Store{addr = ir.Local(7), val = ir.Local(10)},
				},
				action = ir.ActionCond{cond = ir.Local(10), non_zero_block = 12, zero_block = 27},
			},
			{
				label = 12,
				data = {
					ir.Load{dst = 11, addr = ir.Global(2)},
					ir.Load{dst = 12, addr = ir.Local(7)},
					ir.Load{dst = 13, addr = ir.Local(6)},
					ir.Call{f = ir.Local(11), args = {ir.Local(12), ir.Local(13)}},
				},
				action = ir.ActionJump(27),
			},
			{
				label = 27,
				data = {
					ir.Load{dst = 14, addr = ir.Global(3)},
					ir.Load{dst = 15, addr = ir.Local(5)},
					ir.Load{dst = 16, addr = ir.Local(6)},
					ir.Instr2{dst = 17, op = .MOD, lhs = ir.Local(15), rhs = ir.Local(16)},
					ir.Instr2{dst = 18, op = .ADD, lhs = ir.Local(17), rhs = ir.Word('0')},
					ir.Call{f = ir.Local(14), args = {ir.Local(18)}},
				},
				action = ir.ActionReturn(nil),
			},
		},
	}

	do_test_reg_alloc(t, func)
}

@(test)
test_reg_alloc_a_lot_of_vars :: proc(t: ^testing.T) {
	func := ir.FuncDef {
		id     = 2,
		args   = {1},
		locals = {
			{id = 2, size = 1},
			{id = 3, size = 1},
			{id = 4, size = 1},
			{id = 5, size = 1},
			{id = 6, size = 1},
			{id = 7, size = 1},
			{id = 8, size = 1},
			{id = 9, size = 1},
		},
		blocks = {
			{
				label  = 100,
				data   = {
					ir.Instr1{dst = 10, op = .COPY, val = ir.Word(123)},
					ir.Instr1{dst = 11, op = .COPY, val = ir.Word(123)},
					ir.Instr1{dst = 12, op = .COPY, val = ir.Word(123)},
					ir.Instr1{dst = 13, op = .COPY, val = ir.Word(123)},
					ir.Instr1{dst = 14, op = .COPY, val = ir.Word(123)},
					ir.Instr1{dst = 15, op = .COPY, val = ir.Word(123)},
					ir.Instr1{dst = 16, op = .COPY, val = ir.Word(123)},

					// use all of them
					ir.Call {
						f = ir.Local(1),
						args = {
							ir.Local(2),
							ir.Local(3),
							ir.Local(4),
							ir.Local(5),
							ir.Local(6),
							ir.Local(7),
							ir.Local(8),
							ir.Local(9),
							ir.Local(10),
							ir.Local(11),
							ir.Local(12),
							ir.Local(13),
							ir.Local(14),
							ir.Local(15),
							ir.Local(16),
						},
					},
				},
				action = ir.ActionReturn(nil),
			},
		},
	}

	do_test_reg_alloc(t, func)
}
