#+private file

package passes

import "core:testing"

import "src:ir"

@(test)
test_compute_components :: proc(t: ^testing.T) {
	f := ir.FuncDef {
		blocks = {
			{label = 1, action = ir.ActionCond{non_zero_block = 2, zero_block = 3}},
			{label = 2, action = ir.ActionJump(3)},
			{label = 3, action = ir.ActionReturn(nil)},
		},
	}

	g := compute(f, NEED_COMPONENTS)
	defer destroy_block_graph(g)

	testing.expect_value(t, len(g.components), 3)
	testing.expect_value(t, len(g.components[0]), 1)
	testing.expect_value(t, len(g.components[1]), 1)
	testing.expect_value(t, len(g.components[2]), 1)

	testing.expect_value(t, len(g.component_of), 3)
	for block, comp in g.component_of {
		testing.expect_value(t, g.components[comp][0].label, block)
	}
}
