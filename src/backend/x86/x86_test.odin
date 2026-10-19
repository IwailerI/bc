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

run_exec_test0 := make_exec_test(0, proc(f: rawptr, args: [0]i64) -> i64 { return (transmute(proc "c" () -> i64)f)() })

run_exec_test1 := make_exec_test(
	1,
	proc(f: rawptr, args: [1]i64) -> i64 { return (transmute(proc "c" (a: i64) -> i64)f)(args[0]) },
)

run_exec_test2 := make_exec_test(
	2,
	proc(f: rawptr, args: [2]i64) -> i64 { return (transmute(proc "c" (a: i64, b: i64) -> i64)f)(args[0], args[1]) },
)

run_exec_test3 := make_exec_test(
	3,
	proc(f: rawptr, args: [3]i64) -> i64 {return (transmute(proc "c" (a: i64, b: i64, c: i64) -> i64)f)(
			args[0],
			args[1],
			args[2],
		)},
)

@(test)
test_add :: proc(t: ^testing.T) {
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
test_abs_if_stmt :: proc(t: ^testing.T) {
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

@(test)
test_abs_if_expr :: proc(t: ^testing.T) {
	SRC :: "abs (x) { return (x < 0) ? -x : x; }"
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

@(test)
test_suc :: proc(t: ^testing.T) {
	run_exec_test1(
		t,
		`
		suc(x) {
			return x + 1;
		}
		`,
		{
			{0, 1},
			{1, 2},
			{-100, -99},
			{1 << 63 - 1, (-(1 << 63))}, // overflow
		},
	)
}

@(test)
test_funcs_no_args :: proc(t: ^testing.T) {
	run_exec_test0(t, `
		get42() {
			return suc(41);
		}
		suc(x) {
			return x + 1;
		}
		`, {{42}})
}

@(test)
test_funcs :: proc(t: ^testing.T) {
	run_exec_test2(
		t,
		`
		max(x,y) {
			return (x + y + abs(x - y)) / 2;
		}
		abs(x) {
			if (x < 0) return -x;
			return x;
		}
		`,
		{{1, 2, 2}, {2, 1, 2}, {-100, 100, 100}, {0, 0, 0}},
	)
}
