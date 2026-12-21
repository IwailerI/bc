package stdlib

import "base:intrinsics"

EOF :: 4 // ASCII EOT

Pointer :: struct($T: typeid) where intrinsics.type_is_pointer(T) || intrinsics.type_is_multi_pointer(T) {
	val: i64,
}
#assert(align_of(Pointer(rawptr)) == align_of(i64))
#assert(size_of(Pointer(rawptr)) == size_of(i64))

String :: distinct i64

get_pointer :: proc "contextless" (
	p: Pointer($T),
) -> T where intrinsics.type_is_pointer(T) ||
	intrinsics.type_is_multi_pointer(T) {
	return get_raw_pointer(T, p)
}

get_string :: proc "contextless" (s: String) -> string {
	s := get_pointer(Pointer([^]byte){i64(s)})
	if s == nil {
		return ""
	}
	size: int
	for ; s[size] != EOF; size += 1 {  }
	return string(s[:size])
}

get_raw_pointer :: proc "contextless" ($P: typeid, p: $I) -> P where size_of(P) == size_of(u64),
	align_of(P) == align_of(u64),
	intrinsics.type_is_pointer(P) || intrinsics.type_is_multi_pointer(P) {

	i := transmute(i64)(p)
	return transmute(P)(i * 8)
}

get :: proc {
	get_string,
	get_pointer,
	get_raw_pointer,
}

make_raw_pointer_as :: proc($O: typeid, v: $P, loc := #caller_location) -> O where size_of(O) == size_of(u64),
	align_of(O) == align_of(u64),
	intrinsics.type_is_pointer(P) || intrinsics.type_is_multi_pointer(P) {
	ptr := transmute(i64)v
	assert(ptr % 8 == 0, "pointer must be aligned to 8 bytes", loc = loc)

	return transmute(O)(ptr / 8)
}

make_raw_pointer_i64 :: proc(
	v: $P,
	loc := #caller_location,
) -> i64 where intrinsics.type_is_pointer(P) ||
	intrinsics.type_is_multi_pointer(P) {
	return make_raw_pointer_as(i64, v, loc)
}

make_raw_pointer :: proc {
	make_raw_pointer_i64,
	make_raw_pointer_as,
}
