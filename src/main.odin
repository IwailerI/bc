package main

import "core:debug/trace"
import "core:flags"
import "core:fmt"
import "core:io"
import "core:log"
import "core:mem"
import vmem "core:mem/virtual"
import "core:os"
import "src:elf"
import "src:ir/optimization"
import "src:linker"

import astprint "src:ast/print"
import "src:backend/x86"
import "src:checker"
import "src:ir"
import irprint "src:ir/print"
import "src:parser"
import "src:source"
import "src:tokenizer"

args: struct {
	inp:         ^os.File `args:"file=r" usage:"B source input file, stdin by default"`,
	out:         ^os.File `args:"o,file=wct" usage:"output file, will be created and truncated stdout by default"`,
	emit:        Emit `usage:"what to emit: TOKENS, AST, IR, OBJ or EXECUTABLE (default)"`,
	nocolor:     bool `usage:"do not emit ansii escaped codes for syntax highlighting"`,
	no_optimize: bool `usage:"whether to optimize the binary"`,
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
	defer log.destroy_console_logger(context.logger)

	context.assertion_failure_proc = trace.assertion_failure_proc

	when ODIN_DEBUG {
		ta_main: trace.Tracking_Allocator
		trace.tracking_allocator_init(&ta_main, context.allocator)
		defer {
			trace.tracking_allocator_print_results(&ta_main)
			trace.tracking_allocator_destroy(&ta_main)
		}
		context.allocator = trace.tracking_allocator(&ta_main)

		ta_temp: trace.Tracking_Allocator
		trace.tracking_allocator_init(&ta_temp, context.temp_allocator)
		defer {
			trace.tracking_allocator_print_results(&ta_temp)
			trace.tracking_allocator_destroy(&ta_temp)
		}
		context.temp_allocator = trace.tracking_allocator(&ta_temp)

		defer mem.free_all(context.temp_allocator)
	}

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

	source_text, err := os.read_entire_file(args.inp, context.allocator)
	if err != nil {
		log.panicf("read input: %v", err)
	}
	defer delete(source_text)

	if args.emit == .TOKENS {
		tokens: [dynamic]tokenizer.Token
		defer delete(tokens)

		token_iterator := tokenizer.Iterator {
			src = string(source_text),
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

	ast_arena: vmem.Arena
	if err := vmem.arena_init_growing(&ast_arena); err != nil {
		fmt.panicf("allocate arena for ast: %w", err)
	}

	defs, errs := parser.parse(string(source_text), vmem.arena_allocator(&ast_arena))
	if len(errs) > 0 {
		src := source.make_source(string(source_text))
		w := os.to_writer(os.stderr)

		for err in errs {
			parser.pretty_print_error(w, src, err)
		}

		panic("failed to parse")
	}

	if args.emit == .AST {
		w := os.to_stream(os.stdout)
		astprint.wprint(w, ..defs, cols = astprint.pick_colors(!args.nocolor))

		return
	}

	if errs := checker.check(defs); len(errs) > 0 {
		src := source.make_source(string(source_text))
		w := os.to_writer(os.stderr)
		for err in errs {
			checker.print(w, err, &src)
		}

		panic("checker returned errors")
	}

	unit := ir.new_from_ast(defs)
	defer ir.unit_destroy(unit)

	if !args.no_optimize {
		optimization.optimize(&unit)
	}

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
		elf_bytes := elf.format(user_obj)
		io.write_full(os.to_stream(args.out), elf_bytes)
		delete(elf_bytes)
		return
	}

	std_obj := elf.parse(STD_OBJ, allocator = vmem.arena_allocator(&varena))

	binary_arena: vmem.Arena
	if err := vmem.arena_init_growing(&binary_arena); err != nil {
		log.panicf("init arena for resulting binary: %v", err)
	}
	defer vmem.arena_destroy(&binary_arena)

	binary := linker.link(std_obj, user_obj, allocator = vmem.arena_allocator(&binary_arena))

	binary_bytes := elf.format(binary)
	io.write_full(os.to_stream(args.out), binary_bytes)
	delete(binary_bytes)

	if f_info, err := os.fstat(args.out, context.allocator); err == nil {
		mode := f_info.mode
		mode |= {.Execute_User}
		os.fchange_mode(args.out, mode)
		os.file_info_delete(f_info, context.allocator)
	}
}
