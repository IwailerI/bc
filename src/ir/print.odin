package ir

import "core:fmt"
import "core:io"

wprint :: proc {
	wprint_unit,
	wprint_data,
	wprint_external,
	wprint_func,
	wprint_block,
	wprint_operand,
	wprint_instr,
}

wprint_unit :: proc(w: io.Writer, tu: TranslationUnit) {
	for e in tu.external {
		wprint_external(w, e)
	}
	for d in tu.data {
		wprint_data(w, d)
	}
	for f in tu.funcs {
		wprint_func(w, f)
	}
}

wprint_data :: proc(w: io.Writer, d: DataDef) {
	fmt.wprintf(w, "data $%d [%d] = [", d.size)

	for elem, i in d.data {
		if i != 0 {
			fmt.wprintf(w, ", ")
		}

		switch elem in elem {
		case Word: fmt.wprintf(w, "%d", elem)
		case Global: fmt.wprintf(w, "$%d", elem)
		case: fmt.wprintf(w, "<invalid>")
		}
	}

	fmt.wprintfln(w, "]")
}

wprint_external :: proc(w: io.Writer, e: ExternalDef) {
	fmt.wprintfln(w, "external $%d = %q", e.id, e.name)
}

wprint_func :: proc(w: io.Writer, f: FuncDef) {
	fmt.wprintf(w, "func $%d(", f.id)
	for arg, i in f.args {
		if i != 0 {
			fmt.wprintf(w, ", ")
		}
		fmt.wprintf(w, "%%%d", arg)
	}
	fmt.wprintfln(w, "):")

	for l in f.locals {
		fmt.wprintfln(w, "\tstack %%%d[%d]", l.id, l.size)
	}

	for b in f.blocks {
		wprint_block(w, b)
	}
}

wprint_block :: proc(w: io.Writer, b: Block) {
	fmt.wprintfln(w, "@%d:", b.label)
	for instr in b.data {
		wprint_instr(w, instr)
	}
	switch a in b.action {
	case ActionJump: fmt.wprintfln(w, "\tjmp @%d", a)
	case ActionReturn: if a == nil {
				fmt.wprintfln(w, "\tret")
			} else {
				fmt.wprintf(w, "\tret ")
				wprint_operand(w, Operand(a))
				fmt.wprintfln(w, "")
			}
	case ActionCond:
		fmt.wprintf(w, "\tcond ")
		wprint_operand(w, a.cond)
		fmt.wprintfln(w, " nz=@%d z=@%d", a.non_zero_block, a.zero_block)
	case nil:
	// noop
	case: fmt.wprintfln(w, "\t<invalid block>")
	}
}

wprint_operand :: proc(w: io.Writer, o: Operand) {
	switch o in o {
	case Word: fmt.wprintf(w, "%d", o)
	case Local: fmt.wprintf(w, "%%%d", o)
	case Global: fmt.wprintf(w, "$%d", o)
	case: fmt.wprintf(w, "<invalid>")
	}
}

wprint_instr :: proc(w: io.Writer, i: Instr) {
	switch i in i {
	case Instr2:
		fmt.wprintf(w, "\t%%%d = ", i.dst)
		wprint_operand(w, i.lhs)
		fmt.wprintf(w, " %v ", i.op)
		wprint_operand(w, i.rhs)
		fmt.wprintfln(w, "")
	case Instr1:
		fmt.wprintf(w, "\t%%%d = %s ", i.dst, i.op)
		wprint_operand(w, i.val)
		fmt.wprintfln(w, "")
	case Load:
		fmt.wprintf(w, "\t%%%d = LOAD ", i.dst)
		wprint_operand(w, i.addr)
		fmt.wprintfln(w, "")
	case Store:
		fmt.wprintf(w, "\t")
		wprint_operand(w, i.addr)
		fmt.wprintf(w, " STORE ")
		wprint_operand(w, i.val)
		fmt.wprintfln(w, "")
	case Call:
		fmt.wprintf(w, "\t%%%d = CALL ", i.dst)
		wprint_operand(w, i.f)
		fmt.wprintf(w, "(")

		for arg, i in i.args {
			if i != 0 {
				fmt.wprintf(w, ", ")
			}
			wprint_operand(w, arg)
		}

		fmt.wprintfln(w, ")")
	case Phi:
		fmt.wprintf(w, "\t%%%d = PHI @%d=", i.label)
		wprint_operand(w, i.label_val)
		fmt.wprintf(w, " else ")
		wprint_operand(w, i.other_val)
		fmt.wprintfln(w, "")
	case: fmt.wprintfln(w, "\t<invalid>")
	}
}
