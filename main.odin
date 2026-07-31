package main

import "core:bufio"
import "core:flags"
import "core:fmt"
import "core:io"
import "core:log"
import "core:os"
import "core:strings"

import "parser"
import "parser/ast"
import "parser/tokenizer"

Emit :: enum {
	TOKENS,
	AST,
}

Options :: struct {
	emit: Emit,
}

main :: proc() {
	context.logger = log.create_console_logger()

	opt: Options
	flags.parse_or_exit(&opt, os.args)

	switch opt.emit {
	case .TOKENS: emit_tokens(opt)
	case .AST: emit_ast(opt)
	}
}

emit_tokens :: proc(opt: Options) {
	input, err := os.read_entire_file(os.stdin, context.allocator)
	if err != nil {
		fmt.panicf("could not read file: %v", err)
	}
	defer delete(input)

	it := tokenizer.Iterator {
		src = string(input),
	}
	for tok in tokenizer.iterate(&it) {
		fmt.printfln("%20v (% 3d:% 3d) %q", tok.kind, tok.span.start, tok.span.end, tok.text)
	}
}

emit_ast :: proc(opt: Options) {
	input, err := os.read_entire_file(os.stdin, context.allocator)
	if err != nil {
		fmt.panicf("could not read file: %v", err)
	}
	defer delete(input)

	defs, errs := parser.parse(string(input))
	log.infof("parsed %d definitions (%d errors)", len(defs), len(errs))

	for def in defs {
		fmt.printfln("%#w", def)
	}

	src := parser.make_source(string(input))
	defer parser.destroy_source(src)

	w := os.to_stream(os.stderr)
	for err in errs {
		parser.pretty_print_error(w, src, err)
	}
}
