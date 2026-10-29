#+private file
#+feature dynamic-literals
package passes

import "core:log"
import "core:slice"
import "core:strings"
import "core:terminal/ansi"
import "core:testing"

import "src:ir"
import irprint "src:ir/print"

do_test_interference :: proc(t: ^testing.T, func: ir.FuncDef, want: [][2]ir.Local) {
	{
		sb: strings.Builder
		irprint.wprint(strings.to_stream(&sb), func)
		log.debugf("====== IR ======\n%s", strings.to_string(sb))
		strings.builder_destroy(&sb)
	}

	wantm: map[[2]ir.Local]struct{}
	defer delete(wantm)

	for val in want {
		testing.expectf(t, val.x != val.y, "bad interference expected: %d <-> %d", val.x, val.y)
		wantm[{min(val.x, val.y), max(val.x, val.y)}] = {}
	}

	g := compute(func, NEED_INTERFERENCE)
	defer destroy_block_graph(g)

	inter := g.interference

	log.debugf("computed interference:")
	{
		keys: [dynamic][2]ir.Local
		defer delete(keys)

		for key in inter {
			append(&keys, key)
		}

		slice.sort_by(keys[:], proc(lhs, rhs: [2]ir.Local) -> bool {
			if lhs.x != rhs.x {
				return lhs.x < rhs.x
			}
			return lhs.y < rhs.y
		})

		for key in keys {
			log.debugf("%%%d <-> %%%d", key.x, key.y)
		}
	}

	log.debugf("diff:")
	for key in wantm {
		if key not_in inter {
			PREFIX :: ansi.CSI + ansi.FG_BRIGHT_WHITE + ";" + ansi.BG_RED + ansi.SGR
			SUFFIX :: ansi.CSI + ansi.RESET + ansi.SGR

			log.errorf("%%%d <-> %%%d %s(missing)%s", key.x, key.y, PREFIX, SUFFIX)
		}
	}

	for key in inter {
		if key not_in wantm {
			PREFIX :: ansi.CSI + ansi.FG_BRIGHT_WHITE + ";" + ansi.BG_GREEN + ansi.SGR
			SUFFIX :: ansi.CSI + ansi.RESET + ansi.SGR

			log.errorf("%%%d <-> %%%d %s(extra)%s", key.x, key.y, PREFIX, SUFFIX)
		}
	}
}

// TODO: add test with unused local and unused argument

@(test)
test_interference_realistic :: proc(t: ^testing.T) {
	// 	printn(n,b) {
	// 		extrn putchar;
	// 		auto a;
	//
	// 		if(a=n/b) /* assignment, not test for equality */
	// 			printn(a, b); /* recursive */
	// 		putchar(n%b + '0');
	// 	}

	// func $1(%3, %5):
	//    stack %4[1]
	//    stack %6[1]
	//    stack %7[1]
	// @14:
	//    %4 STORE %3
	//    %6 STORE %5
	//    %8 = COPY %7
	//    %9 = LOAD %4
	//    %10 = LOAD %6
	//    %11 = %9 DIV %10
	//    %8 STORE %11
	//    cond %11 nz=@12 z=@13
	// @12:
	// @19:
	//    %15 = COPY $1
	//    %16 = LOAD %7
	//    %17 = LOAD %6
	//    %18 = CALL %15(%16, %17)
	// @13:
	// @27:
	//    %20 = COPY $2
	//    %21 = LOAD %4
	//    %22 = LOAD %6
	//    %23 = %21 MOD %22
	//    %24 = COPY 48
	//    %25 = %23 ADD %24
	//    %26 = CALL %20(%25)
	//    ret

	func := ir.FuncDef {
		id     = 1,
		args   = {3, 5},
		locals = {{id = 4, size = 1}, {id = 6, size = 1}, {id = 7, size = 1}},
		blocks = {
			{
				label = 14,
				data = {
					ir.Store{addr = ir.Local(4), val = ir.Local(3)},
					ir.Store{addr = ir.Local(6), val = ir.Local(5)},
					ir.Instr1{dst = 8, val = ir.Local(7), op = .COPY},
					ir.Load{addr = ir.Local(4), dst = 9},
					ir.Load{addr = ir.Local(6), dst = 10},
					ir.Instr2{dst = 11, lhs = ir.Local(9), rhs = ir.Local(10), op = .DIV},
					ir.Store{addr = ir.Local(8), val = ir.Local(11)},
				},
				action = ir.ActionCond{cond = ir.Local(11), non_zero_block = 12, zero_block = 13},
			},
			{label = 12, action = ir.ActionJump(19)},
			{
				label = 19,
				data = {
					ir.Instr1{dst = 15, val = ir.Global(1), op = .COPY},
					ir.Load{addr = ir.Local(7), dst = 16},
					ir.Load{addr = ir.Local(6), dst = 17},
					ir.Call{dst = 18, f = ir.Local(15), args = {ir.Local(16), ir.Local(17)}},
				},
				action = ir.ActionJump(13),
			},
			{label = 13, action = ir.ActionJump(27)},
			{
				label = 27,
				data = {
					ir.Instr1{dst = 20, val = ir.Global(2), op = .COPY},
					ir.Load{addr = ir.Local(4), dst = 21},
					ir.Load{addr = ir.Local(6), dst = 22},
					ir.Instr2{dst = 23, lhs = ir.Local(21), rhs = ir.Local(22), op = .MOD},
					ir.Instr1{dst = 24, val = ir.Word('0'), op = .COPY},
					ir.Instr2{dst = 25, lhs = ir.Local(23), rhs = ir.Local(24), op = .ADD},
					ir.Call{dst = 26, f = ir.Local(20), args = {ir.Local(25)}},
				},
				action = ir.ActionReturn(nil),
			},
		},
	}

	do_test_interference(
		t,
		func = func,
		want = {
			{3, 4},
			{3, 5},
			{3, 6},
			{3, 7},
			{4, 10},
			{4, 11},
			{4, 15},
			{4, 16},
			{4, 17},
			{4, 18},
			{4, 20},
			{4, 5},
			{4, 6},
			{4, 7},
			{4, 8},
			{4, 9},
			{5, 6},
			{5, 7},
			{6, 10},
			{6, 11},
			{6, 15},
			{6, 16},
			{6, 17},
			{6, 18},
			{6, 20},
			{6, 21},
			{6, 7},
			{6, 8},
			{6, 9},
			{7, 10},
			{7, 11},
			{7, 15},
			{7, 8},
			{7, 9},
			{8, 10},
			{8, 11},
			{8, 9},
			{9, 10},
			{15, 16},
			{15, 17},
			{16, 17},
			{20, 21},
			{20, 22},
			{20, 23},
			{20, 24},
			{20, 25},
			{21, 22},
			{23, 24},
		},
	)
}

@(test)
test_interference_branch :: proc(t: ^testing.T) {
	do_test_interference(
		t,

		//  return (x < 0) ? -x : x
		func = ir.FuncDef {
			id = 1000,
			args = {1},
			blocks = {
				{
					label = 100,
					data = {ir.Instr2{dst = 2, op = .LT, lhs = ir.Local(1), rhs = ir.Word(0)}},
					action = ir.ActionCond{cond = ir.Local(2), zero_block = 200, non_zero_block = 300},
				},
				{label = 200, action = ir.ActionReturn(ir.Local(1))},
				{
					label = 300,
					data = {ir.Instr1{dst = ir.Local(3), op = .NEG, val = ir.Local(1)}},
					action = ir.ActionReturn(ir.Local(3)),
				},
			},
		},
		want = {{1, 2}},
	)
}

@(test)
test_interference_abs :: proc(t: ^testing.T) {
	do_test_interference(
		t,
		func = ir.FuncDef {
			id = 1000,
			args = {2},
			locals = {{id = 3, size = 1}},
			blocks = {
				{
					label = 10,
					data = {
						ir.Store{addr = ir.Local(3), val = ir.Local(2)},
						ir.Load{dst = 4, addr = ir.Local(3)},
						ir.Instr1{dst = 5, op = .COPY, val = ir.Word(0)},
						ir.Instr2{dst = 6, lhs = ir.Local(4), op = .LT, rhs = ir.Local(5)},
					},
					action = ir.ActionCond{cond = ir.Local(6), non_zero_block = 20, zero_block = 30},
				},
				{
					label = 20,
					data = {
						ir.Load{dst = 10, addr = ir.Local(3)},
						ir.Instr1{dst = ir.Local(11), op = .NEG, val = ir.Local(10)},
					},
					action = ir.ActionReturn(ir.Local(11)),
				},
				{label = 30, data = {ir.Load{dst = 13, addr = ir.Local(3)}}, action = ir.ActionReturn(ir.Local(13))},
			},
		},
		want = {{2, 3}, {4, 5}, {3, 5}, {3, 4}, {3, 6}},
	)
}

@(test)
test_interference_abs2 :: proc(t: ^testing.T) {
	// func $1(%2):
	// 	stack %3[1]
	// @10:
	// 	%3 STORE %2
	// 	%4 = LOAD %3
	// 	%5 = COPY 0
	// 	%6 = %4 LT %5
	// 	cond %6 nz=@7 z=@8
	// @7:
	// @13:
	// 	%11 = LOAD %3
	// 	%12 = NEG %11
	// 	ret %12
	// @14:
	// 	jmp @9
	// @8:
	// @16:
	// 	%15 = LOAD %3
	// 	ret %15
	// @9:
	// @17:
	// 	ret

	func := ir.FuncDef {
		id     = 1,
		args   = {2},
		locals = {{id = 3, size = 1}},
		blocks = {
			{
				label = 10,
				data = {
					ir.Store{addr = ir.Local(3), val = ir.Local(2)},
					ir.Load{dst = 4, addr = ir.Local(3)},
					ir.Instr1{dst = 5, op = .COPY, val = ir.Word(0)},
					ir.Instr2{dst = 6, lhs = ir.Local(4), op = .LT, rhs = ir.Local(5)},
				},
				action = ir.ActionCond{cond = ir.Local(6), non_zero_block = 7, zero_block = 8},
			},
			{label = 7},
			{
				label = 13,
				data = {ir.Load{dst = 11, addr = ir.Local(3)}, ir.Instr1{dst = 12, op = .NEG, val = ir.Local(11)}},
				action = ir.ActionReturn(ir.Local(12)),
			},
			{label = 14, action = ir.ActionJump(9)},
			{label = 8},
			{label = 16, data = {ir.Load{dst = 15, addr = ir.Local(3)}}, action = ir.ActionReturn(ir.Local(15))},
			{label = 9},
			{label = 17, action = ir.ActionReturn(nil)},
		},
	}

	ir.cleanup_func(&func)

	do_test_interference(t, func = func, want = {{2, 3}, {4, 5}, {3, 5}, {3, 4}, {3, 6}})
}

@(test)
test_interference_phi :: proc(t: ^testing.T) {
	func := ir.FuncDef {
		id     = 1,
		args   = {2, 3, 4},
		blocks = {
			{label = 10, action = ir.ActionCond{cond = ir.Local(2), non_zero_block = 20, zero_block = 30}},
			{
				label  = 20,
				data   = { 	//
					ir.Instr1{dst = 999, op = .COPY, val = ir.Word(123123)},
					ir.Instr1{dst = 6, op = .COPY, val = ir.Local(3)},
					ir.Instr1{dst = 998, op = .COPY, val = ir.Local(999)},
					ir.PhiWrite{dst = 8, val = ir.Local(6)},
				},
				action = ir.ActionJump(40),
			},
			{
				label  = 30,
				data   = { 	//
					ir.Instr1{dst = 888, op = .COPY, val = ir.Word(123123)},
					ir.Instr1{dst = 7, op = .COPY, val = ir.Local(4)},
					ir.Instr1{dst = 887, op = .COPY, val = ir.Local(888)},
					ir.PhiWrite{dst = 8, val = ir.Local(7)},
				},
				action = ir.ActionJump(40),
			},
			{label = 40, action = ir.ActionReturn(ir.Local(8))},
		},
	}
	ir.cleanup_func(&func)

	do_test_interference(
		t,
		func = func,
		want = { 	//
			{2, 3},
			{3, 4},
			{2, 4},
			{3, 999},
			{4, 888},
			{6, 999},
			{6, 999},
			{6, 998},
			{8, 998},
			{7, 888},
			{7, 887},
			{8, 887},
		},
	)
}
