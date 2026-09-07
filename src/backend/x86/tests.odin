#+feature dynamic-literals
#+private file
package x86

import "core:fmt"
import "core:io"
import "core:log"
import "core:strings"
import "core:testing"
import "src:ir"

@(test)
test_condense :: proc(t: ^testing.T) {
	src_blocks := []ir.Block {
		{label = 1, action = ir.ActionCond{non_zero_block = 2, zero_block = 3}},
		{label = 2, action = ir.ActionJump(3)},
		{label = 3, action = ir.ActionReturn(nil)},
	}

	blocks: map[ir.Label]^BlockData
	defer {
		for _, b in blocks {
			free(b)
		}
		delete(blocks)
	}

	for block in src_blocks {
		blocks[block.label] = new_clone(BlockData{block = block})
	}
	compute_pred(blocks)

	defer {
		for _, block in blocks {
			delete(block.pred)
		}
	}

	components, component_of := condense_block_graph(blocks)
	defer {
		for comp in components {
			delete(comp)
		}
		delete(components)
		delete(component_of)
	}

	testing.expect_value(t, len(components), 3)
	testing.expect_value(t, len(components[0]), 1)
	testing.expect_value(t, len(components[1]), 1)
	testing.expect_value(t, len(components[2]), 1)

	testing.expect_value(t, len(component_of), 3)
	for block, comp in component_of {
		testing.expect_value(t, components[comp][0].label, block)
	}
}

@(test)
test_lifetimes :: proc(t: ^testing.T) {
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
	//     [dead: %7]
	//     %13 = LOAD %6
	//     [dead: %6]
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
	def := ir.FuncDef {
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
	blocks: map[ir.Label]^BlockData

	for block in def.blocks {
		blocks[block.label] = new_clone(BlockData{block = block})
	}
	compute_pred(blocks)

	defer {
		for _, val in blocks {
			delete(val.pred)
			free(val)
		}
		delete(blocks)
	}

	res := compute_lifetimes(def, blocks)
	defer {
		for _, val in res {
			delete(val)
		}
		delete(res)
	}

	sb: strings.Builder
	defer strings.builder_destroy(&sb)

	wprint_func(strings.to_stream(&sb), def, res)

	WANT :: `func $2(%5, %6):
	stack %5[1]
	stack %6[1]
	stack %7[1]
@14:
	%8 = LOAD %5
	%9 = LOAD %6
	%10 = %8 DIV %9
	 ; %8 dies
	 ; %9 dies
	%7 STORE %10
	cond %10 nz=@12 z=@27
	 ; %10 dies (after block action)
@12:
	%11 = LOAD $2
	%12 = LOAD %7
	 ; %7 dies
	%13 = LOAD %6
	%0 = CALL %11(%12, %13)
	 ; %11 dies
	 ; %12 dies
	 ; %13 dies
	jmp @27
@27:
	 ; %7 dies
	 ; %11 dies
	 ; %12 dies
	 ; %13 dies
	%14 = LOAD $3
	%15 = LOAD %5
	 ; %5 dies
	%16 = LOAD %6
	 ; %6 dies
	%17 = %15 MOD %16
	 ; %15 dies
	 ; %16 dies
	%18 = %17 ADD 48
	 ; %17 dies
	%0 = CALL %14(%18)
	 ; %14 dies
	 ; %18 dies
	ret
`

	// @27 live: 14, 15, 16, 17, 18, 5, 6
	//     dep:  {}

	// @12 live: 11, 12, 13, 7, 6
	//     dep:  5, 6, 14, 15, 16, 17, 18

	// @14 live: 5, 6, 7, 8, 9, 10
	//     dep:  5, 6, 7, 11, 12, 13, 14, 15, 16, 17, 18

	got := strings.to_string(sb)

	if WANT != got {
		diff := line_diff(
			got,
			WANT,
			prefix = "[  ",
			prefix_missing = "[\x1b[32m+ ",
			prefix_extra = "[\x1b[31m- ",
			suffix = "\x1b[0m",
		)
		defer delete(diff)

		log.errorf("Wrong result: required changes for correctness:\n%s", diff)
	}

}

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
	def := ir.FuncDef {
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
	blocks: map[ir.Label]^BlockData

	for block in def.blocks {
		blocks[block.label] = new_clone(BlockData{block = block})
	}
	compute_pred(blocks)

	defer {
		for _, val in blocks {
			delete(val.pred)
			free(val)
		}
		delete(blocks)
	}

	lifetimes := compute_lifetimes(def, blocks)
	defer {
		for _, val in lifetimes {
			delete(val)
		}
		delete(lifetimes)
	}

	inter := compute_interference(def, blocks, lifetimes)
	defer delete(inter)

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

wprint_func :: proc(w: io.Writer, f: ir.FuncDef, lifetimes: map[ir.Label][]LifetimeEnd) {
	fmt.wprintf(w, "func $%d(", f.id)
	for arg, i in f.args {
		if i != 0 {
			fmt.wprintf(w, ", ")
		}
		fmt.wprintf(w, "%%%d", arg)
	}
	fmt.wprintfln(w, "):")

	for l in f.locals {
		fmt.wprintfln(w, "\tstack %%%d[%d]", l.id, l.size)
	}

	for b in f.blocks {
		wprint_block(w, b, lifetimes[b.label])
	}
}

wprint_block :: proc(w: io.Writer, b: ir.Block, lifetimes: []LifetimeEnd) {
	fmt.wprintfln(w, "@%d:", b.label)

	l_idx := 0

	for instr, i in b.data {
		for ; l_idx < len(lifetimes) && lifetimes[l_idx].instr_idx < i; l_idx += 1 {  }

		for ; l_idx < len(lifetimes) && lifetimes[l_idx].instr_idx == i; l_idx += 1 {
			fmt.wprintfln(w, "\t ; %%%d dies", lifetimes[l_idx].local)
		}

		ir.wprint_instr(w, instr)
	}

	for ; l_idx < len(lifetimes) && lifetimes[l_idx].instr_idx == len(b.data); l_idx += 1 {
		fmt.wprintfln(w, "\t ; %%%d dies", lifetimes[l_idx].local)
	}

	switch a in b.action {
	case ir.ActionJump: fmt.wprintfln(w, "\tjmp @%d", a)
	case ir.ActionReturn: if a == nil {
				fmt.wprintfln(w, "\tret")
			} else {
				fmt.wprintf(w, "\tret ")
				ir.wprint_operand(w, ir.Operand(a))
				fmt.wprintfln(w, "")
			}
	case ir.ActionCond:
		fmt.wprintf(w, "\tcond ")
		ir.wprint_operand(w, a.cond)
		fmt.wprintfln(w, " nz=@%d z=@%d", a.non_zero_block, a.zero_block)
	case nil:
	// noop
	case: fmt.wprintfln(w, "\t<invalid block>")
	}

	for ; l_idx < len(lifetimes) && lifetimes[l_idx].instr_idx < INSTR_INDEX_BLOCK_ACTION; l_idx += 1 {
		fmt.wprintfln(w, "\t ; %%%d dies (instr=%d)", lifetimes[l_idx].local, lifetimes[l_idx].instr_idx)
	}
	for ; l_idx < len(lifetimes); l_idx += 1 {
		fmt.wprintfln(w, "\t ; %%%d dies (after block action)", lifetimes[l_idx].local)
	}
}

line_diff :: proc(
	got, want: string,
	prefix := "  ",
	prefix_missing := "+ ",
	prefix_extra := "- ",
	suffix := "",
) -> string {
	g := strings.split_lines(got)
	w := strings.split_lines(want)
	defer delete(g)
	defer delete(w)

	// LCS table. dp[i*(nw+1)+j] = LCS length of
	// g[i:] and w[j:].
	ng := len(g)
	nw := len(w)
	dp := make([]int, (ng + 1) * (nw + 1))
	defer delete(dp)

	for i := ng - 1; i >= 0; i -= 1 {
		for j := nw - 1; j >= 0; j -= 1 {
			if g[i] == w[j] {
				dp[i * (nw + 1) + j] = 1 + dp[(i + 1) * (nw + 1) + (j + 1)]
			} else {
				a := dp[(i + 1) * (nw + 1) + j]
				b := dp[i * (nw + 1) + (j + 1)]
				if a > b {
					dp[i * (nw + 1) + j] = a
				} else {
					dp[i * (nw + 1) + j] = b
				}
			}
		}
	}

	sb := strings.builder_make()
	defer strings.builder_destroy(&sb)

	i, j := 0, 0
	for i < ng && j < nw {
		if g[i] == w[j] {
			strings.write_string(&sb, prefix)
			strings.write_string(&sb, g[i])
			strings.write_string(&sb, suffix)
			strings.write_byte(&sb, '\n')
			i += 1
			j += 1
		} else {
			// Prefer consuming from `got` on ties. This makes the
			// output deterministic.
			a := dp[(i + 1) * (nw + 1) + j]
			b := dp[i * (nw + 1) + (j + 1)]

			if a >= b {
				strings.write_string(&sb, prefix_extra)
				strings.write_string(&sb, g[i])
				strings.write_string(&sb, suffix)
				strings.write_byte(&sb, '\n')
				i += 1
			} else {
				strings.write_string(&sb, prefix_missing)
				strings.write_string(&sb, w[j])
				strings.write_string(&sb, suffix)
				strings.write_byte(&sb, '\n')
				j += 1
			}
		}
	}

	for i < ng {
		strings.write_string(&sb, prefix_extra)
		strings.write_string(&sb, g[i])
		strings.write_string(&sb, suffix)
		strings.write_byte(&sb, '\n')
		i += 1
	}

	for j < nw {
		strings.write_string(&sb, prefix_missing)
		strings.write_string(&sb, w[j])
		strings.write_string(&sb, suffix)
		strings.write_byte(&sb, '\n')
		j += 1
	}

	return strings.to_string(sb)
}
