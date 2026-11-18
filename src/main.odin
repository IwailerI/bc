package main

import "core:debug/trace"
import "core:flags"
import "core:fmt"
import "core:io"
import "core:log"
import vmem "core:mem/virtual"
import "core:os"
import "src:elf"
import "src:linker"

import "src:ast"
import "src:backend/x86"
import "src:checker"
import "src:ir"
import irprint "src:ir/print"
import "src:parser"
import "src:tokenizer"

args: struct {
	inp:     ^os.File `args:"file=r" usage:"B source input file, stdin by default"`,
	out:     ^os.File `args:"o,file=wct" usage:"output file, will be created and truncated stdout by default"`,
	emit:    Emit `usage:"what to emit: TOKENS, AST, IR, OBJ or EXECUTABLE (default)"`,
	nocolor: bool `usage:"do not emit ansii escaped codes for syntax highlighting"`,
}

Emit :: enum {
	DEFAULT,
	TOKENS,
	AST,
	IR,
	OBJ,
	EXECUTABLE,
}

STD_OBJ_PATH :: #config(STD_OBJ_PATH, "std/std.o")
STD_OBJ :: #load(STD_OBJ_PATH)

main :: proc() {
	context.logger = log.create_console_logger()
	context.assertion_failure_proc = trace.assertion_failure_proc

	if args.inp == nil {
		args.inp = os.stdin
	}
	if args.out == nil {
		args.out = os.stdout
	}
	if args.emit == .DEFAULT {
		args.emit = .EXECUTABLE
	}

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
			fmt.fprintfln(args.out, "[%d:%d] %v %q", tok.span.start, tok.span.end, tok.kind, tok.text)
		}

		if len(token_iterator.src) > 0 {
			fmt.fprintfln(args.out, "following was not tokenized: %q", token_iterator.src)
		}

		return
	}

	defs, errs := parser.parse(string(source))
	defer {
		for def in defs {
			ast.destroy(def)
		}
		delete(defs)
	}
	defer delete(errs)
	if len(errs) > 0 {
		src := parser.make_source(string(source))
		w := os.to_writer(os.stderr)

		for err in errs {
			parser.pretty_print_error(w, src, err)
		}

		panic("failed to parse")
	}

	if args.emit == .AST {
		for def in defs {
			ast.print_scheme(os.to_writer(args.out), def)
			os.write_rune(args.out, '\n')
		}

		return
	}

	if errs := checker.check(defs); len(errs) > 0 {
		w := os.to_writer(os.stderr)
		for err in errs {
			checker.print(w, err)
		}

		panic("checker returned errors")
	}

	unit := ir.new_from_ast(defs)

	if args.emit == .IR {
		cols := irprint.NO_COLORS if args.nocolor else irprint.DEFAULT_COLORS
		irprint.wprint(os.to_writer(args.out), unit, cols)
		return
	}

	user_obj, varena, compile_err := x86.compile_unit(unit)
	if compile_err != nil {
		fmt.eprintfln("compilation error: %w", compile_err)
		panic("compilation error")
	}
	defer vmem.arena_destroy(&varena)

	if args.emit == .OBJ {
		for sec in user_obj.sections {
			log.debugf(
				"section %s: size=%d len(data)=%d len(symtab)=%d len(rela)=%d",
				sec.name,
				sec.size,
				len(sec.data),
				len(sec.symtab),
				len(sec.rela),
			)
		}
		elf_bytes := elf.format(user_obj)
		io.write_full(os.to_stream(args.out), elf_bytes)
		return
	}

	std_obj := elf.parse(STD_OBJ, allocator = vmem.arena_allocator(&varena))

	binary := linker.link(std_obj, user_obj)

	binary_bytes := elf.format(binary)
	io.write_full(os.to_stream(args.out), binary_bytes)

	if f_info, err := os.fstat(args.out, context.allocator); err == nil {
		mode := f_info.mode
		mode |= {.Execute_User}
		os.fchange_mode(args.out, mode)
	}
}
