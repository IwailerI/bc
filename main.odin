package main

import "core:flags"
import "core:fmt"
import "core:io"
import "core:log"
import "core:os"

import "ast"
import "backend/qbe"
import "checker"
import "parser"
import "tokenizer"

Emit :: enum {
	TOKENS,
	AST,
	QBE_IR,
}

Options :: struct {
	emit: Emit,
}

main :: proc() {
	context.logger = log.create_console_logger()

	opt: Options
	flags.parse_or_exit(&opt, os.args)

	code: int
	switch opt.emit {
	case .TOKENS: code = emit_tokens(opt)
	case .AST: code = emit_ast(opt)
	case .QBE_IR: code = emit_qbe_ir(opt)
	case: panic("bad emit option")
	}

	os.exit(code)
}

emit_tokens :: proc(opt: Options) -> int {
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

	return 0
}

emit_ast :: proc(opt: Options) -> int {
	input, err := os.read_entire_file(os.stdin, context.allocator)
	if err != nil {
		fmt.panicf("could not read file: %v", err)
	}
	defer delete(input)

	defs, errs := parser.parse(string(input))
	log.infof("parsed %d definitions (%d errors)", len(defs), len(errs))

	for def in defs {
		ast.print_scheme(os.to_stream(os.stdout), def)
		fmt.println()

		ast.destroy(def)
	}
	delete(defs)

	src := parser.make_source(string(input))
	defer parser.destroy_source(src)

	w := os.to_stream(os.stderr)
	for err in errs {
		parser.pretty_print_error(w, src, err)
	}

	delete(errs)

	return 0 if len(errs) == 0 else 1
}

emit_qbe_ir :: proc(opt: Options) -> int {
	input, err := os.read_entire_file(os.stdin, context.allocator)
	if err != nil {
		fmt.panicf("could not read file: %v", err)
	}
	defer delete(input)

	file, errs := parser.parse(string(input))
	defer {
		for def in file {
			ast.destroy(def)
		}
		delete(file)
	}

	{
		defer delete(errs)

		src := parser.make_source(string(input))
		defer parser.destroy_source(src)

		w := os.to_stream(os.stderr)
		for err in errs {
			parser.pretty_print_error(w, src, err)
		}

		if len(errs) > 0 {
			return 1
		}
	}

	{
		errs := checker.check(file)
		defer delete(errs)

		for err in errs {
			fmt.fprintfln(os.stderr, "%w", err)
		}

		if len(errs) > 0 {
			return 1
		}
	}

	qbe.compile(os.to_stream(os.stdout), file)
	return 0
}
