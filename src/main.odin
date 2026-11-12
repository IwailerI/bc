package main

import "core:flags"
import "core:fmt"
import "core:log"
import "core:os"
import "src:parser"

import "src:tokenizer"

args := struct {
	inp:   ^os.File `args:"file=r"`,
	emit:  Emit,
	color: bool,
} {
	inp  = os.stdin,
	emit = .EXECUTABLE,
}

Emit :: enum {
	TOKENS,
	AST,
	IR,
	ASM,
	OBJ,
	EXECUTABLE,
}

main :: proc() {
	context.logger = log.create_console_logger()

	flags.parse_or_exit(&args, os.args)

	source, err := os.read_entire_file(args.inp, context.allocator)
	if err != nil {
		log.panicf("read input: %v", err)
	}

	if args.emit == .TOKENS {
		tokens: [dynamic]tokenizer.Token
		defer delete(tokens)

		token_iterator := tokenizer.Iterator {
			src = string(source),
		}

		for tok in tokenizer.iterate(&token_iterator) {
			append(&tokens, tok)
		}

		for tok in tokens {
			fmt.printfln("[%d:%d] %v %q", tok.span.start, tok.span.end, tok.kind, tok.text)
		}

		if len(token_iterator.src) > 0 {
			fmt.printfln("following was not tokenized: %q", token_iterator.src)
		}

		return
	}

	defs, errs := parser.parse(string(source))
	if len(errs) > 0 {
		parser.pretty_print_error
	}
}
