#+private package
package ir

import "src:ir"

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

string_table_get :: proc(st: ^StringTable, s: string) -> Global {
	b := make([dynamic]byte, (len(s) + 7 + 1) / 8)
	copy(b[:], s)
	b[len(s)] = 0 // zero terminator

	id, ok := st.data[string(b[:])]
	if ok {
		delete(b)
		return id
	}

	id = ir.Global(st.counter^)
	st.counter^ += 1

	st.data[string(b[:])] = id

	return id
}
