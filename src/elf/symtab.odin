package elf

Symbol :: struct {
	name:        string,
	type:        SymbolType,
	bind:        SymbolBinding,
	visibility:  SymbolVisibility,
	section_idx: uint,
	value:       u64,
	size:        u64,
}

SECTION_UNDEF :: 0x0000
SECTION_LORESERVE :: 0xFF00
SECTION_ABS :: 0xFFF1
SECTION_COMMON :: 0xFFF2
SECTION_HIRESERVE :: 0xFFFF

SymbolBinding :: enum {
	LOCAL,
	GLOBAL,
	WEAK,
}

SymbolType :: enum {
	NOTYPE,
	OBJECT,
	FUNC,
	SECTION,
	FILE,
	COMMON,
	TLS,
}

SymbolVisibility :: enum {
	DEFAULT,
	INTERNAL,
	HIDDEN,
	PROTECTED,
}

RawSymbol :: struct #packed {
	name:        u32le,
	using info:  bit_field u8 {
		type: SymbolType    | 4,
		bind: SymbolBinding | 4,
	},
	using other: bit_field u8 {
		visibility: SymbolVisibility | 2,
	},
	shndx:       u16le,
	value:       u64le,
	size:        u64le,
}
#assert(size_of(RawSymbol) == 24)
