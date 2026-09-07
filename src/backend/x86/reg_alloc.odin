package x86

import "dep:rexcode/isa/x86"

StackSlot :: int

Slot :: union {
	x86.GPR64,
	StackSlot,
}

@(rodata)
REG_SEQ := [?]x86.GPR64{.RAX, .RCX, .RDX, .RBX, .RSP, .RBP, .RSI, .RDI, .R8, .R9, .R10, .R11, .R12, .R13, .R14}

RegState :: struct {
	real:  bit_set[x86.GPR64],
	stack: uint,
}

reg_alloc :: proc(blocks: BlockData) {  }
