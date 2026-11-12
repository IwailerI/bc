package ir

import "src:ast"

Word :: u64

TranslationUnit :: struct {
	main_func: Global,
	data:      []DataDef,
	external:  []ExternalDef,
	funcs:     []FuncDef,
}

// DataDef is a definition a global mutable array.
// id - global temporary containing address of the first element.
// data - actual data.
// max(size, len(data)) is allocated, trailing elements are zeroes out.
DataDef :: struct {
	id:   Global,
	size: uint,
	data: []DataElem, //[len(data):size] is zero initialized, data may be longer than size
}

DataElem :: union {
	Word,
	Global,
}

// ExternalDef is an extrn definition.
// It MUST be either
// - global vector named "argv"
// - global function
//
// Note that global externally defined variables are not supported :D (excluding argv).
ExternalDef :: struct {
	id:   Global,
	name: string,
}

FuncDef :: struct {
	id:     Global,
	args:   []Local,
	locals: []StackAlloc,
	blocks: []Block,
}

StackAlloc :: struct {
	id:   Local, // temporary with given id contains pointer to data
	size: uint, // # of words
}

Block :: struct {
	label:  Label,
	data:   []Instr,
	action: BlockAction,
}

BlockAction :: union {
	ActionJump,
	ActionReturn,
	ActionCond,
}

ActionJump :: distinct Label
ActionReturn :: distinct Operand
ActionCond :: struct {
	cond:           Operand,
	non_zero_block: Label,
	zero_block:     Label,
}

Instr :: union {
	Instr2,
	Instr1,
	Load,
	Store,
	Call,
	PhiWrite,
}

Instr2 :: struct {
	dst: Local,
	lhs: Operand,
	rhs: Operand,
	op:  BinOp,
}

BinOp :: enum {
	ADD,
	SUB,
	MUL,
	DIV,
	MOD,
	SHIFT_L,
	SHIFT_R,
	LT,
	LE,
	GT,
	GE,
	EQ,
	NEQ,
	AND,
	OR,
}

Instr1 :: struct {
	dst: Local,
	val: Operand,
	op:  UnaryOp,
}

UnaryOp :: enum {
	COPY,
	NEG,
	// !x is x == 0
}

Load :: struct {
	addr: Operand,
	dst:  Local,
}

Store :: struct {
	addr: Operand,
	val:  Operand,
}

Call :: struct {
	dst:  Local,
	f:    Operand,
	args: []Operand,
}

// PhiWrite must observe the following invariants:
// - dst is initialized only by PhiWrites
// - all uses of dst are reachable only after exactly one phi write
PhiWrite :: struct {
	dst: Local,
	val: Operand,
}

Operand :: union {
	Word, // immediate
	Local,
	Global,
}

// ID of a local temporary. Local is immutable and statically assigned.
Local :: distinct int

// ID of a global temporary. Same semantics as locals.
Global :: distinct int

// ID of a label.
Label :: distinct int

new_from_ast :: proc(file: []^ast.Def) -> TranslationUnit {
	return #force_inline from_ast(file)
}

// cleanup_func removes 'fallthrough' actions (action == nil) and replaced them with explicit jumps.
cleanup_func :: proc(func: ^FuncDef) {
	for &block, idx in func.blocks[:len(func.blocks) - 1] {
		next_block := func.blocks[idx + 1].label
		#partial switch action in block.action {
		case nil: block.action = ActionJump(next_block)
		case ActionCond:
			cond := action
			if cond.non_zero_block <= 0 {
				cond.non_zero_block = next_block
			}
			if cond.zero_block <= 0 {
				cond.zero_block = next_block
			}
			block.action = cond
		}
	}
}
