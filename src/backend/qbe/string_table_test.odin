#+private package
package qbe

import "core:testing"

@(test)
test_hashmap :: proc(t: ^testing.T) {
	c := 0
	m := string_table_make(&c)
	defer string_table_destroy(&m)

	testing.expect_value(t, string_table_get(&m, {}), 1)
	testing.expect_value(t, string_table_get(&m, {}), 1)
	testing.expect_value(t, string_table_get(&m, {1, 2, 3}), 2)
	testing.expect_value(t, string_table_get(&m, {}), 1)
	testing.expect_value(t, string_table_get(&m, {1, 2, 3}), 2)
	testing.expect_value(t, string_table_get(&m, {1, 3, 2}), 3)
}
