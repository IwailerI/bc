package astprint

import "base:intrinsics"
import "base:runtime"
import "core:io"
import "core:strings"
import "core:terminal/ansi"

import "src:ast"

Colors :: [TokenKind]string

DEFAULT_COLORS :: Colors {
	.NONE       = ansi.CSI + ansi.RESET + ansi.SGR,
	.ERROR      = ansi.CSI + ansi.FG_COLOR_8_BIT + ";203" + ansi.SGR, // red
	.KEYWORD    = ansi.CSI + ansi.FG_COLOR_8_BIT + ";141" + ansi.SGR, // magenta
	.PUNCT      = ansi.CSI + ansi.FG_COLOR_8_BIT + ";245" + ansi.SGR, // gray
	.OPERATOR   = ansi.CSI + ansi.FG_COLOR_8_BIT + ";180" + ansi.SGR, // sandy
	.NAME       = ansi.CSI + ansi.FG_COLOR_8_BIT + ";118" + ansi.SGR, // lime
	.INT_LIT    = ansi.CSI + ansi.FG_COLOR_8_BIT + ";202" + ansi.SGR, // orange
	.STRING_LIT = ansi.CSI + ansi.FG_COLOR_8_BIT + ";202" + ansi.SGR, // orange
}

NO_COLORS :: Colors {
	min(TokenKind) ..= max(TokenKind) = "",
}

tokenize :: proc(dst: ^[dynamic]Token, node: ^ast.Node, string_alloc := context.allocator) {
	context.allocator = string_alloc
	emit_node(dst, node, 0)
}

wprint :: proc {
	wprint_tokens,
	wprint_nodes,
}

wprint_nodes :: proc(
	w: io.Writer,
	nodes: ..^$T,
	cols := DEFAULT_COLORS,
	sep: []Token = nil,
) -> io.Error where intrinsics.type_is_subtype_of(T, ast.Node) {
	if len(nodes) == 0 {
		return nil
	}

	dst: [dynamic]Token
	defer delete(dst)

	runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

	tokenize(&dst, nodes[0], context.temp_allocator)
	for node in nodes[1:] {
		append(&dst, ..sep)
		tokenize(&dst, node, context.temp_allocator)
	}

	return wprint_tokens(w, dst[:], cols)
}

wprint_tokens :: proc(w: io.Writer, tok: []Token, cols := DEFAULT_COLORS) -> io.Error {
	last_kind := TokenKind.NONE

	for t in tok {
		if t.kind != last_kind {
			last_kind = t.kind
			io.write_string(w, cols[t.kind]) or_return
		}
		io.write_string(w, t.data) or_return
	}

	if last_kind != .NONE {
		io.write_string(w, cols[.NONE]) or_return
	}

	return nil
}

to_string :: proc(nodes: ..^$T, cols := DEFAULT_COLORS, sep: []Token = nil, alloc := context.allocator) -> string {
	sb: strings.Builder
	wprint(strings.to_stream(&sb), ..nodes, cols = cols, sep = sep)

	if alloc == context.allocator {
		return strings.to_string(sb)
	}

	res := strings.clone(strings.to_string(sb), alloc)
	strings.builder_destroy(&sb)

	return res
}

pick_colors :: proc(color: bool) -> Colors {
	return DEFAULT_COLORS if color else NO_COLORS
}
