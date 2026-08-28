#+private package
package ir

import "core:hash"
import "core:mem"
import "core:slice"

StringTable :: struct {
	data:    map[u64]^StringTableBucket,
	counter: ^int,
}
StringTableBucket :: [dynamic]StringTableRecord
StringTableRecord :: struct {
	data: []u64,
	id:   int,
}

string_table_make :: proc(counter: ^int) -> StringTable {
	return {data = make(map[u64]^StringTableBucket), counter = counter}
}

string_table_destroy :: proc(st: StringTable) {
	for _, bucket in st.data {
		delete(bucket^)
		free(bucket)
	}
	delete(st.data)
}

string_table_get :: proc(st: ^StringTable, s: []u64) -> Global {
	h := hash.murmur64a(mem.slice_to_bytes(s))

	b, ok := st.data[h]
	if !ok {
		// no bucket, create new one
		b := new(StringTableBucket)
		b^ = make(StringTableBucket, 0, 1)
		st.counter^ += 1
		append(b, StringTableRecord{data = s, id = st.counter^})
		st.data[h] = b
		return Global(st.counter^)
	}

	for elem in b {
		if slice.equal(elem.data, s) {
			return Global(elem.id)
		}
	}

	// Not found, add new element to the bucket.
	st.counter^ += 1
	append(b, StringTableRecord{data = s, id = st.counter^})
	return Global(st.counter^)
}
