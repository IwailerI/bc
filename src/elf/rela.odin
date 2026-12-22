package elf

import "core:fmt"
import "core:math/bits"

RelaType :: enum u32 {
	NONE,
	ABS64 = 1,
	PC_REL32 = 2,
	PC_REL_PLT = 4,
	ABS32 = 10,
	ABS32S = 11,
	GOTPCRELX = 41,
	GOTPCRELX_REX = 42,

	// Greatest botch known to humankind.
	// Same as ABS64, but ignores addend and divides resulting address by 8.
	// Addend must be set to ABS64_MAGIC.
	CUSTOM_ABS64_DIV8 = 60,
}

// When using RelaType.CUSTOM_ABS64_DIV8, addend must be set to this value. do_rela will panic without it.
ABS64_DIV8_MAGIC: i64 : -873588264824545824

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
		DIV8,
	}],
}

@(private, rodata)
rela_data := #sparse[RelaType]RelaData {
	.NONE              = {},
	.ABS64             = {.U64, {.S, .A}},
	.CUSTOM_ABS64_DIV8 = {.U64, {.S, .DIV8}},
	.PC_REL32          = {.I32, {.S, .A, .P}},
	.PC_REL_PLT        = {.I32, {.S, .A, .P}}, // statically resolved same as PC_REL32
	.ABS32             = {.U32, {.S, .A}},
	.ABS32S            = {.I32, {.S, .A}},
	.GOTPCRELX         = {.I32, {.GOT_S, .A, .P}},
	.GOTPCRELX_REX     = {.I32, {.GOT_S, .A, .P}},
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

rela_requires_got :: proc(t: RelaType) -> bool {
	return is_valid_rela_type(t) && .GOT_S in rela_data[t].ops
}

do_rela :: proc(r: Rela64, dst: [^]byte, s, p, got_s: i64) {
	assert(is_valid_rela_type(r.type))

	assert(r.type != .CUSTOM_ABS64_DIV8 || r.addend == ABS64_DIV8_MAGIC)

	add :: proc(#any_int a: i128, #any_int b: i128) -> i128 {
		res, overflow := bits.overflowing_add(a, b)
		assert(!overflow)
		return res
	}

	data := rela_data[r.type]
	a := r.addend

	res: i128 = 0
	if .S in data.ops { res = add(res, s) }
	if .GOT_S in data.ops { res = add(res, got_s) }
	if .A in data.ops { res = add(res, a) }
	if .P in data.ops { res = add(res, -p) }

	if .DIV8 in data.ops {
		// Is this scuffed? Yes. Do i know of better solution? No.
		fmt.assertf(res % 8 == 0, "rela: %w: cannot store address %x, not divisible by 8", r, res)
		res = res / 8
	}

	sdata := rela_size_data[data.size]

	assert(sdata.lo <= res && res <= sdata.hi)

	bytes := transmute([8]byte)(i64le(res))

	copy(dst[:sdata.size], bytes[:sdata.size])
}
