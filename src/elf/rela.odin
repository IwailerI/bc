package elf

import "core:math/bits"

RelaType :: enum u32 {
	NONE,
	ABS64 = 1,
	PC_REL32 = 2,
	PC_REL_PLT = 4,
	ABS32 = 10,
	ABS32S = 11,
	GOTPCRELX = 41,
}

@(private)
valid_rela_types: bit_set[int(min(RelaType)) ..= int(max(RelaType));u64]

@(private, init)
init_valid_rela_type :: proc "contextless" () {
	for t in RelaType {
		valid_rela_types |= {int(t)}
	}
	valid_rela_types &~= {int(RelaType.NONE)}
}

is_valid_rela_type :: proc(t: RelaType) -> bool {
	return int(t) in valid_rela_types
}

Rela64 :: struct #packed {
	offset:     u64,
	using info: bit_field u64 {
		type: RelaType | 32,
		sym:  u32      | 32,
	},
	addend:     i64,
}

@(private)
RelaSize :: enum {
	INVALID,
	U64,
	I32,
	U32,
}

@(private)
RelaData :: struct {
	size: RelaSize,
	ops:  bit_set[enum {
		S,
		GOT_S,
		A,
		P,
	}],
}

@(private, rodata)
rela_data := #sparse[RelaType]RelaData {
	.NONE       = {},
	.ABS64      = {.U64, {.S, .A}},
	.PC_REL32   = {.I32, {.S, .A, .P}},
	.PC_REL_PLT = {.I32, {.S, .A, .P}}, // statically resolved same as PC_REL32
	.ABS32      = {.U32, {.S, .A}},
	.ABS32S     = {.I32, {.S, .A}},
	.GOTPCRELX  = {.I32, {.GOT_S, .A, .P}},
}

@(private, rodata)
rela_size_data := [RelaSize]struct {
	lo, hi: i128,
	size:   uint,
} {
	.INVALID = {},
	.U64 = {size = 8, lo = i128(min(i64)), hi = i128(max(i64))},
	.I32 = {size = 4, lo = i128(min(i32)), hi = i128(max(i32))},
	.U32 = {size = 4, lo = i128(min(u32)), hi = i128(max(u32))},
}

@(private)
rela_requires_got :: proc(t: RelaType) -> bool {
	return is_valid_rela_type(t) && .GOT_S in rela_data[t].ops
}

@(private)
do_rela :: proc(r: Rela64, dst: [^]byte, s, a, p, got_s: i64) {
	assert(is_valid_rela_type(r.type))

	add :: proc(#any_int a: i128, #any_int b: i128) -> i128 {
		res, overflow := bits.overflowing_add(a, b)
		assert(!overflow)
		return res
	}

	data := rela_data[r.type]

	res: i128 = 0
	if .S in data.ops { res = add(res, s) }
	if .GOT_S in data.ops { res = add(res, got_s) }
	if .A in data.ops { res = add(res, a) }
	if .P in data.ops { res = add(res, p) }

	sdata := rela_size_data[data.size]

	assert(sdata.lo <= res && res <= sdata.hi)

	bytes := transmute([8]byte)(i64le(res))

	copy(dst[:sdata.size], bytes[:sdata.size])
}
