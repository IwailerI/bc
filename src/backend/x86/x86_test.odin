package x86

import "base:runtime"
import "core:c"
import "core:debug/trace"
import "core:fmt"
import "core:log"
import "core:rexcode/isa/x86"
import "core:slice"
import "core:strconv"
import "core:strings"
import "core:sys/posix"
import "core:terminal/ansi"
import "core:testing"

import "src:ast"
import "src:ir"
import irprint "src:ir/print"
import "src:parser"
import "src:testutil"

tu_from_source :: proc(t: ^testing.T, src: string) -> ir.TranslationUnit {
	res, errs := parser.parse(src)
	for err in errs {
		log.error("parse error: %w", err)
	}

	testing.expect_value(t, len(errs), 0)
	delete(errs)

	defer {
		for v in res {
			ast.destroy(v)
		}
		delete(res)
	}

	return ir.new_from_ast(res)
}

do_test_compile_func :: proc(t: ^testing.T, src: string, want: string) {
	tu := tu_from_source(t, src)
	defer ir.unit_destroy(tu)

	{
		sb: strings.Builder
		defer strings.builder_destroy(&sb)

		irprint.wprint(strings.to_stream(&sb), tu)
		log.debugf("====== IR ======\n%s", strings.to_string(sb))
	}

	s := CompilerState {
		unit = tu,
	}
	defer {
		delete(s.globals)
		delete(s.instr_buf)
		delete(s.label_buf)
		delete(s.rip_relative_globals)
	}
	compile_globals(&s)

	for func in tu.funcs {
		compile_func(&s, func)
	}

	{
		sb: strings.Builder
		defer strings.builder_destroy(&sb)
		print_instrs(t, &sb, s.instr_buf[:], s.label_buf[:])

		log.debugf("====== ASM ======\n%s", strings.to_string(sb))

		testutil.eq(strings.to_string(sb), want, comment_prefix = ";")
	}
}

print_instrs :: proc(t: ^testing.T, sb: ^strings.Builder, instr: []x86.Instruction, labels: []x86.Label_Definition) {
	sb_temp: strings.Builder
	defer strings.builder_destroy(&sb_temp)

	buf: []byte = make([dynamic]byte, x86.encode_max_code_size(instr[:]))[:]
	defer delete(buf)

	relocs: [dynamic]x86.Relocation
	errs: [dynamic]x86.Error

	defer delete(errs)
	defer delete(relocs)

	bc, ok := x86.encode(instr, labels, buf, &relocs, &errs)
	if !ok {
		log.errorf("print instrs: encode failed:")
		for err in errs {
			log.errorf("%w", err)
		}

		return
	}

	inst_out: [dynamic]x86.Instruction
	inst_info: [dynamic]x86.Instruction_Info
	labels_out: [dynamic]x86.Label_Definition

	defer {
		delete(inst_out)
		delete(inst_info)
		delete(labels_out)
	}

	bc, ok = x86.decode(buf[:bc], relocs[:], &inst_out, &inst_info, &labels_out, &errs)

	if !ok {
		log.errorf("print instrs: decode failed:")
		for err in errs {
			log.errorf("%w", err)
		}

		return
	}

	tokens: [dynamic]x86.Token
	defer delete(tokens)

	x86.sbprint(&sb_temp, inst_out[:], inst_info[:], labels_out[:], &tokens)

	print_highlighted(sb, strings.to_string(sb_temp), tokens[:])

	if len(relocs) > 0 {
		fmt.sbprintfln(sb, "\n====== RELOCATIONS ======")
		for reloc in relocs {
			fmt.sbprintfln(sb, "%w", reloc)
		}
	}
}

alloc_exec :: proc(size: int) -> []u8 {
	ptr := posix.mmap(nil, c.size_t(size), {.EXEC, .READ, .WRITE}, {.ANONYMOUS, .PRIVATE})
	if ptr == posix.MAP_FAILED {
		err := posix.errno()
		log.errorf("alloc_exec(%d) failed: %w", size, err)
		return nil
	}

	return slice.from_ptr((^u8)(ptr), int(size))
}

free_exec :: proc(buf: []u8) {
	if buf != nil {
		posix.munmap(raw_data(buf), len(buf))
	}
}

// print_highlighted: Print disassembly with ANSI color codes based on token metadata
print_highlighted :: proc(sb: ^strings.Builder, text: string, tokens: []x86.Token) {
	if len(tokens) == 0 {
		fmt.sbprintf(sb, "%s", text)
		return
	}

	// Color codes for each token kind
	MNEMONIC_COLOR :: "\x1b[38;5;141m" // Purple
	REGISTER_COLOR :: "\x1b[38;5;81m" // Cyan
	IMMEDIATE_COLOR :: "\x1b[38;5;180m" // Orange/tan
	LABEL_DEF_COLOR :: "\x1b[38;5;215m" // Gold
	LABEL_REF_COLOR :: "\x1b[38;5;215m" // Gold
	MEMORY_COLOR :: "\x1b[38;5;245m" // Gray
	BRACKET_COLOR :: "\x1b[38;5;250m" // Light gray
	PUNCTUATION_COLOR :: "\x1b[38;5;245m" // Gray
	RESET :: "\x1b[0m"

	pos := 0
	for tok in tokens {
		start := int(tok.offset)
		end := start + int(tok.length)

		// Skip tokens beyond our trimmed text
		if start >= len(text) { break }
		if end > len(text) { end = len(text) }

		// Print any gap before this token (shouldn't happen normally)
		if pos < start {
			fmt.sbprintf(sb, "%s", text[pos:start])
		}

		// Print token with appropriate color
		#partial switch tok.kind {
		case .MNEMONIC: fmt.sbprintf(sb, "%s%s%s", MNEMONIC_COLOR, text[start:end], RESET)
		case .REGISTER: fmt.sbprintf(sb, "%s%s%s", REGISTER_COLOR, text[start:end], RESET)
		case .IMMEDIATE, .MEMORY_DISP, .MEMORY_SCALE:
			fmt.sbprintf(sb, "%s%s%s", IMMEDIATE_COLOR, text[start:end], RESET)
		case .LABEL_DEF: fmt.sbprintf(sb, "%s%s%s", LABEL_DEF_COLOR, text[start:end], RESET)
		case .LABEL_REF: fmt.sbprintf(sb, "%s%s%s", LABEL_REF_COLOR, text[start:end], RESET)
		case .MEMORY_BRACKET: fmt.sbprintf(sb, "%s%s%s", BRACKET_COLOR, text[start:end], RESET)
		case .MEMORY_OPERATOR: fmt.sbprintf(sb, "%s%s%s", MEMORY_COLOR, text[start:end], RESET)
		case .PUNCTUATION: fmt.sbprintf(sb, "%s%s%s", PUNCTUATION_COLOR, text[start:end], RESET)
		case: // Whitespace, newlines, etc - print as-is
				fmt.sbprintf(sb, "%s", text[start:end])
		}

		pos = end
	}

	// Print any remaining text
	if pos < len(text) {
		fmt.sbprintf(sb, "%s", text[pos:])
	}
}

make_exec_test :: proc "contextless" (
	$PARAMS: uint,
	$CALL: proc(f: rawptr, args: [PARAMS]i64) -> i64,
) -> (
	proc(t: ^testing.T, src: string, cases: [][PARAMS + 1]i64),
) {

	return proc(t: ^testing.T, src: string, cases: [][PARAMS + 1]i64) {
			context.assertion_failure_proc = trace.assertion_failure_proc

			// Compile source into x86 assembly
			s: CompilerState
			buf: []u8
			defer free_exec(buf)
			instr_buf: []u8 // view into buf
			func: rawptr // points into buf

			// TODO: run type check just in case
			{
				tu := tu_from_source(t, src)
				defer ir.unit_destroy(tu)

				s = CompilerState {
					unit = tu,
				}
				defer {
					delete(s.globals)
					delete(s.instr_buf)
					delete(s.label_buf)
					delete(s.rip_relative_globals)
				}
				compile_globals(&s)

				for func in tu.funcs {
					compile_func(&s, func)
				}

				buf = alloc_exec(x86.encode_max_code_size(s.instr_buf[:]))

				relocs: [dynamic]x86.Relocation
				errs: [dynamic]x86.Error
				defer {
					delete(relocs)
					delete(errs)
				}

				n, ok := x86.encode(s.instr_buf[:], s.label_buf[:], buf, &relocs, &errs)
				instr_buf = buf[:n]

				for err in errs {
					ok = false
					log.errorf("encode error: %w", err)
				}

				for reloc in relocs {
					ok = false
					log.errorf("encode result in a relocation: %w", reloc)
				}

				if !ok {
					return
				}

				label := s.globals[tu.funcs[0].id]
				addr := uintptr(raw_data(buf)) + uintptr(s.label_buf[label])
				func = rawptr(addr)
			}

			// Print IR for debugging
			{
				sb: strings.Builder
				defer strings.builder_destroy(&sb)

				irprint.wprint(strings.to_stream(&sb), s.unit)

				log.debugf("====== IR ======\n%s", strings.to_string(sb))
			}

			// Disassemble and print for debugging
			{
				instr: [dynamic]x86.Instruction
				instr_info: [dynamic]x86.Instruction_Info
				labels: [dynamic]x86.Label_Definition
				errors: [dynamic]x86.Error
				defer {
					delete(instr)
					delete(instr_info)
					delete(labels)
					delete(errors)
				}

				_, ok := x86.decode(instr_buf, nil, &instr, &instr_info, &labels, &errors)
				for err in errors {
					log.errorf("decode error: %w", err)
				}

				sb: strings.Builder
				defer strings.builder_destroy(&sb)

				tokens: [dynamic]x86.Token
				defer delete(tokens)

				x86.sbprintln(&sb, instr[:], instr_info[:], labels[:], &tokens)

				sb2: strings.Builder
				defer strings.builder_destroy(&sb2)
				print_highlighted(&sb2, strings.to_string(sb), tokens[:])

				log.debugf("====== ASSEMBLY ======\n%s", strings.to_string(sb2))
			}

			print_ints :: proc(i: []i64) -> string {
				sb: strings.Builder

				if len(i) == 0 {
					return ""
				}

				strings.write_i64(&sb, i[0])

				for val, idx in i[1:] {
					strings.write_string(&sb, ", ")
					strings.write_i64(&sb, val)
				}

				return strings.to_string(sb)
			}

			// Run test cases
			for &tc in cases {
				args: [PARAMS]i64
				copy(args[:], tc[:PARAMS])

				args_s := print_ints(args[:])
				defer delete(args_s)

				want := tc[PARAMS]

				res := CALL(func, args)
				if res == want {
					log.debugf("func(%s) = %d OK", args_s, res)
				} else {
					log.errorf("func(%s) = %d, want %d", args_s, res, want)
				}
			}
		}
}

run_exec_test1 := make_exec_test(
	1,
	proc(f: rawptr, args: [1]i64) -> i64 { return (transmute(proc(a: i64) -> i64)f)(args[0]) },
)

run_exec_test2 := make_exec_test(
	2,
	proc(f: rawptr, args: [2]i64) -> i64 { return (transmute(proc(a: i64, b: i64) -> i64)f)(args[0], args[1]) },
)

run_exec_test3 := make_exec_test(
	3,
	proc(f: rawptr, args: [3]i64) -> i64 {return (transmute(proc(a: i64, b: i64, c: i64) -> i64)f)(
			args[0],
			args[1],
			args[2],
		)},
)

@(test)
test_compile_add :: proc(t: ^testing.T) {
	do_test_compile_func(
		t,
		`
		add(a, b) {
			return a + b;
		}
		`,
		`
		; function prologue:
		sub rsp, 0x10
		mov rax, rsp
		mov r9, rax
		add rax, 8
		mov r8, rax
		mov.q [rsp + 0x8], 0
		mov.q [rsp], 0
		mov.q [r8], rdi
		mov.q [r9], rsi

		; load args
		mov.q rdi, [r8]
		mov.q rsi, [r9]

		; add
		add rdi, rsi

		; return rdi
		mov rax, rdi
		add rsp, 0x10
		ret
		`,
	)
}

@(test)
test_compile_funcs :: proc(t: ^testing.T) {
	do_test_compile_func(
		t,
		`
		suc(x) {
			return x + 1;
		}
		plus1(x) {
			return suc(x);
		}
		`,
		`
		; func suc(x)
		sub rsp, 8
		mov rax, rsp
		mov rsi, rax
		mov.q [rsp], 0
		mov.q [rsi], rdi
		mov.q rdi, [rsi]
		movabs rsi, 1
		add rdi, rsi
		mov rax, rdi
		add rsp, 8
		ret

		; func plus1(x)
		sub rsp, 8
		mov rax, rsp
		mov rsi, rax
		mov.q [rsp], 0
		mov.q [rsi], rdi
		mov.q rdi, [rip - 0x52]
		mov.q rsi, [rsi]
		mov rax, rdi
		mov.q [rsp - 0x8], rax
		mov rax, rsi
		mov.q [rsp - 0x10], rax
		mov.q rdi, [rsp - 0x10]
		sub rsp, 0x10
		call.q [rsp + 0x8]
		add rsp, 0x10
		mov rdi, rax
		mov rax, rdi
		add rsp, 8
		ret
		`,
	)
}

@(test)
test_compile_abs :: proc(t: ^testing.T) {
	do_test_compile_func(t, `
		abs(x) {
			if (x < 0) {
				return -x;
			}
			return x;
		}
		`, `
		`)
}

@(test)
test_exec_add :: proc(t: ^testing.T) {
	run_exec_test2(
		t,
		"add (a, b) { return a + b; }",
		{
			{1, 2, 3},
			{0, 1, 1},
			{-100, 24, 24 - 100},
			{2305988230593, 12341234, 2305988230593 + 12341234},
			{1, -1, 0},
			{i64(1 << 63 - 1), 1, i64(-(1 << 63))}, // overflow
			{i64(-(1 << 63)), -1, i64(1 << 63 - 1)}, // underflow
		},
	)
}

@(test)
test_exec_abs :: proc(t: ^testing.T) {
	// FIXME: this can be implemented with ? operator, but phi is not implemented yet
	// SRC :: "abs (x) { return (x < 0) ? -x : x; }"
	SRC :: "abs (x) { if (x < 0) return -x; else return x;}"
	run_exec_test1(
		t,
		SRC,
		{
			{0, 0},
			{1, 1},
			{-1, 1},
			{-12314, 12314},
			{12314, 12314},
			{i64(1 << 63 - 1), i64(1 << 63 - 1)}, // positive limit
			{i64(-(1 << 63)), i64(-(1 << 63))}, // negative limit (overflow)
		},
	)
}
