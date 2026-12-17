package irprint

import "core:fmt"
import "core:strings"
import "src:ir"

TokenKind :: enum {
	NONE,
	KEYWORD,
	PUNCT,
	LOCAL,
	GLOBAL,
	LABEL,
	OPERATOR,
	INT_LIT,
	STRING_LIT,
	COMMENT,
}

Token :: struct {
	kind: TokenKind,
	data: string,
}

@(private)
PrintableToken :: union {
	Token,
	Whitespace,
	Punct,
	Keyword,
	Operator,
	Int,
	string,
	EscapedComment,
	Comment,
	ir.Local,
	ir.Global,
	ir.Label,
	ir.Operand,
	ir.BinOp,
	ir.UnaryOp,
}

@(private)
Whitespace :: distinct string

@(private)
Punct :: distinct string

@(private)
Keyword :: distinct string

@(private)
Operator :: distinct string

@(private)
Int :: u64

@(private)
EscapedComment :: distinct string

@(private)
Comment :: distinct string

@(private)
push_tokens :: proc(dst: ^[dynamic]Token, tok: ..PrintableToken) {
	reserve(dst, len(dst) + len(tok))

	for t in tok {
		switch t in t {
		case Token: append(dst, t)
		case Whitespace: append(dst, Token{data = strings.clone(string(t)), kind = .NONE})
		case Punct: append(dst, Token{data = strings.clone(string(t)), kind = .PUNCT})
		case Keyword: append(dst, Token{data = strings.clone(string(t)), kind = .KEYWORD})
		case Comment: append(dst, Token{data = strings.clone(string(t)), kind = .COMMENT})
		case Operator: append(dst, Token{data = strings.clone(string(t)), kind = .OPERATOR})
		case Int: append(dst, Token{data = fmt.aprintf("%d", t), kind = .INT_LIT})
		case string: append(dst, Token{data = fmt.aprintf("%q", t), kind = .STRING_LIT})
		case ir.Local: append(dst, Token{data = fmt.aprintf("%%%d", t), kind = .LOCAL})
		case ir.Global: append(dst, Token{data = fmt.aprintf("$%d", t), kind = .GLOBAL})
		case ir.Label: append(dst, Token{data = fmt.aprintf("@%d", t), kind = .LABEL})
		case ir.Operand: switch t in t {
				case ir.Word: append(dst, Token{data = fmt.aprintf("%d", t), kind = .INT_LIT})
				case ir.Local: append(dst, Token{data = fmt.aprintf("%%%d", t), kind = .LOCAL})
				case ir.Global: append(dst, Token{data = fmt.aprintf("$%d", t), kind = .GLOBAL})
				case: append(dst, Token{data = strings.clone("invalid"), kind = .KEYWORD})
				}
		case ir.BinOp, ir.UnaryOp: append(dst, Token{data = fmt.aprintf("%s", t), kind = .OPERATOR})
		case EscapedComment: append(dst, Token{data = fmt.aprintf("%q", t), kind = .COMMENT})
		case: fmt.panicf("bad token: %w", t)
		}
	}
}

emit :: proc {
	emit_unit,
	emit_external,
	emit_data,
	emit_func,
	emit_block,
	emit_instr,
}

emit_unit :: proc(dst: ^[dynamic]Token, tu: ir.TranslationUnit) {
	first := true
	for e in tu.external {
		if !first {
			push_tokens(dst, Whitespace("\n"))
		}
		first = false
		emit(dst, e)
	}
	for d in tu.data {
		if !first {
			push_tokens(dst, Whitespace("\n"))
		}
		first = false
		emit(dst, d)
	}
	for f in tu.funcs {
		if !first {
			push_tokens(dst, Whitespace("\n"))
		}
		first = false
		emit_func_internal(dst, f, is_entry = f.id == tu.main_func)
	}
}

emit_external :: proc(dst: ^[dynamic]Token, e: ir.ExternalDef) {
	push_tokens(
		dst,
		Keyword("external"),
		Whitespace(" "),
		e.id,
		Whitespace(" "),
		Punct("="),
		Whitespace(" "),
		e.name,
		Whitespace("\n"),
	)
}

emit_data :: proc(dst: ^[dynamic]Token, d: ir.DataDef) {
	push_tokens(
		dst,
		Keyword("data"),
		Whitespace(" "),
		d.id,
		Whitespace(" "),
		Punct("["),
		u64(d.size),
		Punct("]"),
		Whitespace(" "),
		Punct("="),
		Whitespace(" "),
		Punct("["),
	)

	found_data := 0

	for elem, i in d.data {
		if i > 0 {
			push_tokens(dst, Punct(","), Whitespace(" "))
		}

		switch elem in elem {
		case ir.Word:
			push_tokens(dst, elem)
			found_data += 1
		case ir.Global: push_tokens(dst, elem)
		case: push_tokens(dst, Keyword("invalid"))
		}
	}

	push_tokens(dst, Punct("]"))

	if found_data == len(d.data) {
		res: [dynamic]byte = make([dynamic]byte, 0, len(d.data) * 8)

		for elem in d.data {
			bytes := transmute([8]byte)u64le(elem.(ir.Word))
			append(&res, ..bytes[:])
		}

		defer delete(res)

		if len(res) > 0 {
			push_tokens(dst, Whitespace(" "), Comment("; "), EscapedComment(res[:]))
		}
	}

	push_tokens(dst, Whitespace("\n"))
}

emit_entrypoint :: proc(dst: ^[dynamic]Token, f: ir.FuncDef) {
	emit_func_internal(dst, f, is_entry = true)
}

emit_func :: proc(dst: ^[dynamic]Token, f: ir.FuncDef) {
	emit_func_internal(dst, f)
}

emit_func_internal :: proc(dst: ^[dynamic]Token, f: ir.FuncDef, is_entry := false) {
	push_tokens(dst, Keyword("func"), Whitespace(" "), f.id, Punct("("))

	for arg, i in f.args {
		if i > 0 {
			push_tokens(dst, Punct(","), Whitespace(" "))
		}

		push_tokens(dst, arg)
	}

	push_tokens(dst, Punct(")"))

	if is_entry {
		push_tokens(dst, Whitespace(" "), Keyword("entrypoint"))
	}

	push_tokens(dst, Punct(":"), Whitespace("\n"))

	for l in f.locals {
		push_tokens(
			dst,
			Whitespace("\t"),
			Keyword("stack"),
			Whitespace(" "),
			l.id,
			Punct("["),
			u64(l.size),
			Punct("]"),
			Whitespace("\n"),
		)
	}

	for b in f.blocks {
		emit(dst, b)
	}
}

emit_block :: proc(dst: ^[dynamic]Token, b: ir.Block) {
	push_tokens(dst, b.label, Punct(":"), Whitespace("\n"))
	for instr in b.data {
		emit(dst, instr)
	}
	switch a in b.action {
	case ir.ActionJump:
		push_tokens(dst, Whitespace("\t"), Keyword("jmp"), Whitespace(" "), ir.Label(a), Whitespace("\n"))
	case ir.ActionReturn:
		push_tokens(dst, Whitespace("\t"), Keyword("ret"))
		if a != nil {
			push_tokens(dst, Whitespace(" "), ir.Operand(a))
		}
		push_tokens(dst, Whitespace("\n"))
	case ir.ActionCond:
		push_tokens(
				dst,
				Whitespace("\t"),
				Keyword("cond"),
				Whitespace(" "),
				a.cond,
				Whitespace(" "),
				Keyword("nz"),
				Punct("="),
				a.non_zero_block,
				Whitespace(" "),
				Keyword("z"),
				Punct("="),
				a.zero_block,
				Whitespace("\n"),
			)
	case nil:
	case:
		push_tokens(
				dst,
				Whitespace("\t"),
				Keyword("invalid"),
				Whitespace(" "),
				Token{kind = .COMMENT, data = fmt.aprintf("; action %w", b.action)},
			)
	}
}

emit_instr :: proc(dst: ^[dynamic]Token, i: ir.Instr) {
	switch i in i {
	case ir.Instr2:
		push_tokens(
				dst,
				Whitespace("\t"),
				i.dst,
				Whitespace(" "),
				Punct("="),
				Whitespace(" "),
				i.lhs,
				Whitespace(" "),
				i.op,
				Whitespace(" "),
				i.rhs,
				Whitespace("\n"),
			)
	case ir.Instr1:
		push_tokens(
				dst,
				Whitespace("\t"),
				i.dst,
				Whitespace(" "),
				Punct("="),
				Whitespace(" "),
				i.op,
				Whitespace(" "),
				i.val,
				Whitespace("\n"),
			)
	case ir.Load:
		push_tokens(
				dst,
				Whitespace("\t"),
				i.dst,
				Whitespace(" "),
				Punct("="),
				Whitespace(" "),
				Operator("LOAD"),
				Whitespace(" "),
				i.addr,
				Whitespace("\n"),
			)
	case ir.Store:
		push_tokens(
				dst,
				Whitespace("\t"),
				i.addr,
				Whitespace(" "),
				Operator("STORE"),
				Whitespace(" "),
				i.val,
				Whitespace("\n"),
			)
	case ir.Call:
		push_tokens(dst, Whitespace("\t"))
		if i.dst > 0 {
			push_tokens(dst, i.dst, Whitespace(" "), Punct("="), Whitespace(" "))
		}
		push_tokens(dst, Operator("CALL"), Whitespace(" "), i.f, Punct("("))

		for arg, i in i.args {
			if i > 0 {
				push_tokens(dst, Punct(","), Whitespace(" "))
			}
			push_tokens(dst, arg)
		}

		push_tokens(dst, Punct(")"), Whitespace("\n"))
	case ir.PhiWrite:
		push_tokens(
				dst,
				Whitespace("\t"),
				i.dst,
				Whitespace(" "),
				Operator("PHI_WRITE"),
				Whitespace(" "),
				i.val,
				Whitespace("\n"),
			)
	case:
		push_tokens(
				dst,
				Whitespace("\t"),
				Keyword("invalid"),
				Whitespace(" "),
				Token{kind = .COMMENT, data = fmt.aprintf("; instr %w", i)},
			)
	}
}
