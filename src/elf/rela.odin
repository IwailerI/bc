package elf

RelaType :: enum u32 {
	NONE,
	ABS64 = 1,
	PC_REL32 = 2,
	PC_REL_PLT = 4,
	GOTPCRELX = 41,
}

is_valid_rela_type :: proc(t: RelaType) -> bool {
	@(static, rodata)
	valid := bit_set[0 ..= int(max(RelaType))] {
		int(RelaType.ABS64),
		int(RelaType.PC_REL32),
		int(RelaType.PC_REL_PLT),
		int(RelaType.GOTPCRELX),
	}

	return t >= min(RelaType) && t <= max(RelaType) && int(t) in valid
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
RelaData :: struct {
	size: enum {
		INVALID,
		U64,
		I32,
	},
	ops:  bit_set[RelaOperand],
}

@(private)
RelaOperand :: enum {
	S,
	A,
	P, // must be provided negative
	L,
	G, // global offset into GOT
}

@(private, rodata)
rela_data := #sparse[RelaType]RelaData {
	.NONE = {},
	.ABS64 = {size = .U64, ops = {.S, .A}},
	.PC_REL32 = {size = .I32, ops = {.S, .A, .P}},
	.PC_REL_PLT = {size = .I32, ops = {.L, .A, .P}},
	.GOTPCRELX = {size = .I32, ops = {.G, .A, .P}},
}

@(private)
do_rela :: proc(t: RelaType, vals: [RelaOperand]i64, dst: []byte) {
	assert(is_valid_rela_type(t))

	data := rela_data[t]

	res: i64 = 0
	for val, key in vals {
		if key in data.ops {
			res += val
		}
	}

	b := transmute([8]byte)i64le(res)

	n: int
	#partial switch data.size {
	case .U64: n = 8
	case .I32:
		n = 4
		if res < i64(min(i32)) || res > i64(max(i32)) {
			panic("rel32 overflows i32")
		}
	case: panic("invalid size for relocation")
	}

	copy(dst, b[:n])
}
