#+feature dynamic-literals
package gen

import "base:runtime"

import "core:rexcode/isa/x86"
import "core:slice"

import "src:ir"

Instr :: struct {
	m:   x86.Mnemonic,
	ops: []Operand,
}

Ref :: enum {
	LHS,
	RHS,
	DST,
	RAX,
	RDX,
	RCX,
	AL, // RAX low 8 bits
}

Imm32Ref :: enum {
	LHS32,
	RHS32,
}

Const :: ir.Word

Operand :: union {
	Ref,
	Imm32Ref,
	Const,
}

instr :: proc "contextless" (m: x86.Mnemonic, ops: ..Operand) -> Instr {
	context = runtime.default_context()
	return {ops = slice.clone(ops), m = m}
}

DstType :: enum {
	GPR,
	STACK,
}

OperandType :: enum {
	IMM,
	GLOBAL,
	GPR,
	STACK,
}

Constraint :: union {
	Not,
	NConstraint,
}

LhsEq :: distinct Operand
RhsEq :: distinct Operand
LhsRange :: struct {
	min: i64,
	max: i64,
}
RhsRange :: distinct LhsRange

Not :: distinct NConstraint
NConstraint :: union {
	LhsEq,
	RhsEq,
	LhsRange,
	RhsRange,
}

Case :: struct {
	lhs_is:     bit_set[OperandType],
	rhs_is:     bit_set[OperandType],
	dst_is:     bit_set[DstType],
	lhs_is_not: bit_set[OperandType],
	rhs_is_not: bit_set[OperandType],
	dst_is_not: bit_set[DstType],
	constr:     []Constraint,
	instr:      []Instr,
}

lhs_eq :: proc "contextless" (v: Operand) -> NConstraint {
	return LhsEq(v)
}
rhs_eq :: proc "contextless" (v: Operand) -> NConstraint {
	return RhsEq(v)
}
not :: proc "contextless" (c: NConstraint) -> Constraint {
	return Not(c)
}

lhs_range :: proc "contextless" (lo, hi: i64) -> NConstraint {
	return LhsRange{min = min(lo, hi), max = max(lo, hi)}
}

rhs_range :: proc "contextless" (lo, hi: i64) -> NConstraint {
	return RhsRange{min = min(lo, hi), max = max(lo, hi)}
}

MIN_I32 :: i64(-(1 << 31))
MAX_I32 :: i64(1 << 31 - 1)

lhs_is_imm32 :: proc "contextless" () -> NConstraint {
	return lhs_range(MIN_I32, MAX_I32)
}

rhs_is_imm32 :: proc "contextless" () -> NConstraint {
	return rhs_range(MIN_I32, MAX_I32)
}
