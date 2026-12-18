#+private package
package ir

import "src:ir"
import stdlib "src:std/lib"

StringTable :: struct {
	data:    map[string]Global,
	counter: ^int,
}
StringTableBucket :: [dynamic]StringTableRecord
StringTableRecord :: struct {
	data: []u64,
	id:   int,
}

string_table_make :: proc(counter: ^int) -> StringTable {
	return {counter = counter}
}

string_table_destroy :: proc(st: StringTable) {
	for key in st.data {
		delete(key)
	}
	delete(st.data)
}

@(private = "file")
EOF :: stdlib.EOF

string_table_get :: proc(st: ^StringTable, s: string) -> Global {
	b := make([dynamic]byte, round_up(len(s) + 2, 8))
	copy(b[:], s)
	// both, add a zero termination and EOF termination, just in case.
	b[len(s)] = EOF
	b[len(s) + 1] = 0

	id, ok := st.data[string(b[:])]
	if ok {
		delete(b)
		return id
	}

	st.counter^ += 1
	id = ir.Global(st.counter^)

	st.data[string(b[:])] = id

	return id
}

@(private = "file")
round_up :: proc(x, to: int) -> int {
	return (x + to - 1) / to * to
}
