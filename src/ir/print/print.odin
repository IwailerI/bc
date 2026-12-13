package irprint

import "core:io"
import vmem "core:mem/virtual"
import "core:terminal/ansi"

import "src:ir"

Colors :: [TokenKind]string

DEFAULT_COLORS :: #partial Colors {
	.NONE       = ansi.CSI + ansi.RESET + ansi.SGR,
	.PUNCT      = "\x1b[38;5;245m", // gray
	.KEYWORD    = "\x1b[38;5;141m", // magenta
	.LOCAL      = "\x1b[38;5;81m", // cyan
	.GLOBAL     = "\x1b[38;5;118m", // lime
	.LABEL      = "\x1b[38;5;215m", // gold
	.OPERATOR   = "\x1b[38;5;203m", // red
	.INT_LIT    = "\x1b[38;5;180m", // orange
	.STRING_LIT = "\x1b[38;5;180m", // orange
	.COMMENT    = "\x1b[38;5;250m", // light gray
}

NO_COLORS: Colors : {min(TokenKind) ..= max(TokenKind) = ""}

wprint_tokens :: proc(w: io.Writer, t: []Token, colors := DEFAULT_COLORS) {
	last_kind := TokenKind.NONE
	for tok in t {
		if last_kind != tok.kind {
			io.write_string(w, colors[tok.kind])
			last_kind = tok.kind
		}

		io.write_string(w, tok.data)
	}

	if last_kind != .NONE {
		io.write_string(w, colors[.NONE])
	}
}

@(private)
wprint_generic :: proc($EMIT: proc(dst: ^[dynamic]Token, obj: $T), w: io.Writer, obj: T, colors: Colors) {
	arena: vmem.Arena
	defer vmem.arena_destroy(&arena)

	tokens: [dynamic]Token
	defer delete(tokens)

	{
		context.allocator = vmem.arena_allocator(&arena)
		EMIT(&tokens, obj)
	}

	wprint_tokens(w, tokens[:], colors)
}

wprint :: proc {
	wprint_unit,
	wprint_data,
	wprint_external,
	wprint_func,
	wprint_block,
	wprint_instr,
}

wprint_unit :: proc(w: io.Writer, tu: ir.TranslationUnit, colors := DEFAULT_COLORS) {
	wprint_generic(emit_unit, w, tu, colors)
}

wprint_data :: proc(w: io.Writer, d: ir.DataDef, colors := DEFAULT_COLORS) {
	wprint_generic(emit_data, w, d, colors)
}

wprint_external :: proc(w: io.Writer, e: ir.ExternalDef, colors := DEFAULT_COLORS) {
	wprint_generic(emit_external, w, e, colors)
}

wprint_func :: proc(w: io.Writer, f: ir.FuncDef, colors := DEFAULT_COLORS) {
	wprint_generic(emit_func, w, f, colors)
}

wprint_block :: proc(w: io.Writer, b: ir.Block, colors := DEFAULT_COLORS) {
	wprint_generic(emit_block, w, b, colors)
}

wprint_instr :: proc(w: io.Writer, i: ir.Instr, colors := DEFAULT_COLORS) {
	wprint_generic(emit_instr, w, i, colors)
}
