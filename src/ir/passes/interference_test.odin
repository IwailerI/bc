#+private file
#+feature dynamic-literals
package passes

import "core:log"
import "core:testing"
import "src:ir"
@(test)
test_interference :: proc(t: ^testing.T) {
	want_inter := map[[2]ir.Local]struct{} {
		{5, 6} = {},
		{5, 7} = {},
		{5, 8} = {},
		{5, 9} = {},
		{5, 10} = {},
		{5, 11} = {},
		{5, 12} = {},
		{5, 13} = {},
		{5, 14} = {},
		{6, 7} = {},
		{6, 8} = {},
		{6, 9} = {},
		{6, 10} = {},
		{6, 11} = {},
		{6, 12} = {},
		{6, 13} = {},
		{6, 14} = {},
		{6, 15} = {},
		{7, 8} = {},
		{7, 9} = {},
		{7, 10} = {},
		{7, 11} = {},
		{8, 9} = {},
		{11, 12} = {},
		{11, 13} = {},
		{12, 13} = {},
		{14, 15} = {},
		{14, 16} = {},
		{14, 17} = {},
		{14, 18} = {},
		{15, 16} = {},
	}
	defer delete(want_inter)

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
		locals = {{id = 5, size = 1}, {id = 6, size = 1}, {id = 7, size = 1}},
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

	g := compute(func, NEED_INTERFERENCE)
	defer destroy_block_graph(g)

	inter := g.interference

	log.debugf("computed interference:")
	for key in inter {
		log.debugf("%%%d <-> %%%d", key.x, key.y)
	}

	log.debugf("diff:")
	for key in want_inter {
		if key not_in inter {
			log.errorf("%%%d <-> %%%d (missing)", key.x, key.y)
		}
	}

	for key in inter {
		if key not_in want_inter {
			log.errorf("%%%d <-> %%%d (extra)", key.x, key.y)
		}
	}
}
