package x86

import "core:log"
import "core:testing"

import "src:ir"
import "src:ir/passes"

@(test)
test_reg_alloc :: proc(t: ^testing.T) {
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

	g := passes.compute(func, passes.NEED_INTERFERENCE)
	defer passes.destroy_block_graph(g)

	res := reg_alloc(g.interference)
	log.errorf("%#v", res)

}
