package gen

CaseTable :: []Case

ADD := CaseTable {
	// In-place increment.
	{constr = {lhs_eq(.DST), rhs_eq(1)}, instr = {instr(.INC, .DST)}},
	{constr = {lhs_eq(1), rhs_eq(.DST)}, instr = {instr(.INC, .DST)}},

	// Increment register
	{
		lhs_is = {.GPR},
		constr = {rhs_eq(1)},
		instr  = { 	//
			instr(.MOV, .DST, .LHS),
			instr(.INC, .DST),
		},
	},
	{
		rhs_is = {.GPR},
		constr = {lhs_eq(1)},
		instr  = { 	//
			instr(.MOV, .DST, .RHS),
			instr(.INC, .DST),
		},
	},

	// Stack increment
	{
		lhs_is = {.STACK},
		constr = {rhs_eq(1)},
		instr  = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.INC, .RAX),
			instr(.MOV, .DST, .RAX),
		},
	},
	{
		rhs_is = {.STACK},
		constr = {lhs_eq(1)},
		instr  = { 	//
			instr(.MOV, .RAX, .RHS),
			instr(.INC, .RAX),
			instr(.MOV, .DST, .RAX),
		},
	},

	// In-place add imm32.
	{constr = {lhs_eq(.DST), rhs_is_imm32()}, instr = {instr(.ADD, .DST, .RHS32)}},
	{constr = {lhs_is_imm32(), rhs_eq(.DST)}, instr = {instr(.ADD, .DST, .LHS32)}},

	// In-place add imm64, there is no ADD(r64, imm64)
	{
		rhs_is = {.IMM},
		constr = {lhs_eq(.DST)},
		instr  = { 	//
			instr(.MOV, .RAX, .RHS),
			instr(.ADD, .DST, .RAX),
		},
	},
	{
		lhs_is = {.IMM},
		constr = {rhs_eq(.DST)},
		instr  = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.ADD, .DST, .RAX),
		},
	},

	// In-place add general.
	// add r64 *64 in-place
	{lhs_is = {.GPR}, rhs_is = {.GPR, .STACK}, constr = {lhs_eq(.DST)}, instr = {instr(.ADD, .DST, .RHS)}},
	{lhs_is = {.GPR, .STACK}, rhs_is = {.GPR}, constr = {rhs_eq(.DST)}, instr = {instr(.ADD, .DST, .LHS)}},

	// add m64 r64
	{lhs_is = {.STACK}, rhs_is = {.GPR}, constr = {lhs_eq(.DST)}, instr = {instr(.ADD, .DST, .RHS)}},
	{lhs_is = {.GPR}, rhs_is = {.STACK}, constr = {rhs_eq(.DST)}, instr = {instr(.ADD, .DST, .LHS)}},

	// move to register and add
	{
		constr = {not(lhs_eq(.DST)), not(rhs_eq(.DST)), not(lhs_eq(.RHS))},
		lhs_is = {.GPR, .STACK},
		dst_is = {.GPR},
		instr  = { 	//
			instr(.MOV, .DST, .RHS),
			instr(.ADD, .DST, .LHS),
		},
	},
	{
		constr = {not(lhs_eq(.DST)), not(rhs_eq(.DST)), not(lhs_eq(.RHS))},
		rhs_is = {.GPR, .STACK},
		dst_is = {.GPR},
		instr  = { 	//
			instr(.MOV, .DST, .LHS),
			instr(.ADD, .DST, .RHS),
		},
	},

	// move to register and add imm32
	{
		dst_is = {.GPR},
		constr = {lhs_is_imm32()},
		instr  = { 	//
			instr(.MOV, .DST, .RHS),
			instr(.ADD, .DST, .LHS32),
		},
	},
	{
		dst_is = {.GPR},
		constr = {rhs_is_imm32()},
		instr  = { 	//
			instr(.MOV, .DST, .LHS),
			instr(.ADD, .DST, .RHS32),
		},
	},

	// General cases.
	{
		lhs_is_not = {.IMM, .GLOBAL},
		rhs_is_not = {.IMM, .GLOBAL},
		instr      = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.ADD, .RAX, .RHS),
			instr(.MOV, .DST, .RAX),
		},
	},
	{
		instr = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.MOV, .RCX, .RHS),
			instr(.ADD, .RAX, .RCX),
			instr(.MOV, .DST, .RAX),
		},
	},
}

SUB := CaseTable {
	{
		instr = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.MOV, .RCX, .RHS),
			instr(.SUB, .RAX, .RCX),
			instr(.MOV, .DST, .RAX),
		},
	},
}

MUL := CaseTable {
	{
		instr = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.MOV, .RCX, .RHS),
			instr(.IMUL, .RAX, .RCX),
			instr(.MOV, .DST, .RAX),
		},
	},
}

DIV := CaseTable {
	{
		instr = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.CQO),
			instr(.MOV, .RCX, .RHS),
			instr(.IDIV, .RCX),
			instr(.MOV, .DST, .RAX),
		},
	},
}

MOD := CaseTable {
	{
		instr = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.CQO),
			instr(.MOV, .RCX, .RHS),
			instr(.IDIV, .RCX),
			instr(.MOV, .DST, .RDX),
		},
	},
}

SHIFT_L := CaseTable {
	{
		instr = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.MOV, .RCX, .RHS),
			instr(.SHL, .RAX),
			instr(.MOV, .DST, .RAX),
		},
	},
}

SHIFT_R := CaseTable {
	{
		instr = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.MOV, .RCX, .RHS),
			instr(.SHR, .RAX),
			instr(.MOV, .DST, .RAX),
		},
	},
}

LT := CaseTable {
	{
		instr = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.MOV, .RDX, .RHS),
			instr(.CMP, .RAX, .RDX),
			instr(.SETL, .AL),
			instr(.MOVZX, .RDX, .AL),
			instr(.MOV, .DST, .RDX),
		},
	},
}

LE := CaseTable {
	{
		instr = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.MOV, .RDX, .RHS),
			instr(.CMP, .RAX, .RDX),
			instr(.SETLE, .AL),
			instr(.MOVZX, .RDX, .AL),
			instr(.MOV, .DST, .RDX),
		},
	},
}

GT := CaseTable {
	{
		instr = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.MOV, .RDX, .RHS),
			instr(.CMP, .RAX, .RDX),
			instr(.SETG, .AL),
			instr(.MOVZX, .RDX, .AL),
			instr(.MOV, .DST, .RDX),
		},
	},
}

GE := CaseTable {
	{
		instr = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.MOV, .RDX, .RHS),
			instr(.CMP, .RAX, .RDX),
			instr(.SETGE, .AL),
			instr(.MOVZX, .RDX, .AL),
			instr(.MOV, .DST, .RDX),
		},
	},
}

EQ := CaseTable {
	{
		instr = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.MOV, .RDX, .RHS),
			instr(.CMP, .RAX, .RDX),
			instr(.SETE, .AL),
			instr(.MOVZX, .RDX, .AL),
			instr(.MOV, .DST, .RDX),
		},
	},
}

NEQ := CaseTable {
	{
		instr = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.MOV, .RDX, .RHS),
			instr(.CMP, .RAX, .RDX),
			instr(.SETNE, .AL),
			instr(.MOVZX, .RDX, .AL),
			instr(.MOV, .DST, .RDX),
		},
	},
}

AND := CaseTable {
	{
		instr = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.MOV, .RCX, .RHS),
			instr(.AND, .RAX, .RCX),
			instr(.MOV, .DST, .RAX),
		},
	},
}

OR := CaseTable {
	{
		instr = { 	//
			instr(.MOV, .RAX, .LHS),
			instr(.MOV, .RCX, .RHS),
			instr(.OR, .RAX, .RCX),
			instr(.MOV, .DST, .RAX),
		},
	},
}
