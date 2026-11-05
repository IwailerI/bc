package x86

import "base:intrinsics"
import "base:runtime"
import "core:c"
import "core:debug/trace"
import "core:fmt"
import "core:log"
import "core:math/rand"
import "core:os"
import "core:rexcode/isa/x86"
import "core:slice"
import "core:strconv"
import "core:strings"
import "core:sys/posix"
import "core:terminal/ansi"
import "core:testing"
import "core:time"

import "src:ast"
import "src:ir"
import irprint "src:ir/print"
import "src:parser"
import "src:testutil"

tu_from_source :: proc(t: ^testing.T, src: string) -> ir.TranslationUnit {
	res, errs := parser.parse(src)
	for err in errs {
		log.errorf("parse error: %w", err)
	}

	testing.expect_value(t, len(errs), 0)
	delete(errs)

	defer {
		for v in res {
			ast.destroy(v)
		}
		delete(res)
	}

	log.debug("====== AST ======")
	for def in res {
		s := ast.print_schema_to_string(def)
		log.debug(s)
		delete(s)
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
	$CALL: proc(f: $F, params: [PARAMS]i64) -> i64,
) -> (
	proc(t: ^testing.T, judge: F, src: string, cases: [][PARAMS]i64),
) where intrinsics.type_is_proc(F) {
	CaseIDX :: struct {
		args: [PARAMS]i64,
		idx:  int,
	}
	return proc(t: ^testing.T, judge: F, src: string, cases: [][PARAMS]i64) {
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
					delete(s.is_func)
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

			REPS :: #config(BACKEND_EXEC_TEST_REPS, 100)
			#assert(REPS >= 1)

			results: map[[2]i64]struct{}
			defer delete(results)

			cases_idx: []CaseIDX = make([dynamic]CaseIDX, len(cases))[:]
			defer delete(cases_idx)

			for &c, idx in cases_idx {
				c.args = cases[idx]
				c.idx = idx
			}

			testing.set_fail_timeout(t, time.Second * 10)

			// Run test cases
			for _ in 0 ..< REPS {
				rand.shuffle(cases_idx)
				for tc in cases_idx {
					tcidx := tc.idx
					args := tc.args
					args_s := print_ints(args[:])
					defer delete(args_s)

					want := CALL(judge, args)

					res := CALL(transmute(F)func, args)
					if res != want {
						r := [2]i64{res, i64(tcidx)}

						if r not_in results {
							log.errorf("func(%s) = %d, want %d", args_s, res, want)
							results[r] = {}
						}
					}
				}
			}
		}
}

run_exec_test0 := make_exec_test(0, proc(f: proc "c" () -> i64, args: [0]i64) -> i64 { return f() })

run_exec_test_no_args :: proc(t: ^testing.T, src: string, $want: i64) {
	judge :: proc "c" () -> i64 {
		return want
	}

	run_exec_test0(t, judge, src, {{}})
}

run_exec_test1 := make_exec_test(1, proc(f: proc "c" (x: i64) -> i64, args: [1]i64) -> i64 { return f(args.x) })

run_exec_test2 := make_exec_test(
	2,
	proc(f: proc "c" (x, y: i64) -> i64, args: [2]i64) -> i64 { return f(args.x, args.y) },
)

run_exec_test3 := make_exec_test(
	3,
	proc(f: proc "c" (x, y, z: i64) -> i64, args: [3]i64) -> i64 { return f(args.x, args.y, args.z) },
)

run_exec_test4 := make_exec_test(
	4,
	proc(f: proc "c" (x, y, z, w: i64) -> i64, args: [4]i64) -> i64 { return f(args.x, args.y, args.z, args.w) },
)

run_exec_test5 := make_exec_test(
	5,
	proc(f: proc "c" (a1, a2, a3, a4, a5: i64) -> i64, args: [5]i64) -> i64 {return f(
			args[0],
			args[1],
			args[2],
			args[3],
			args[4],
		)},
)

run_exec_test6 := make_exec_test(
	6,
	proc(f: proc "c" (a1, a2, a3, a4, a5, a6: i64) -> i64, args: [6]i64) -> i64 {return f(
			args[0],
			args[1],
			args[2],
			args[3],
			args[4],
			args[5],
		)},
)

@(test)
test_add :: proc(t: ^testing.T) {
	add :: proc "c" (a, b: i64) -> i64 {
		return a + b
	}
	run_exec_test2(
		t,
		add,
		"add (a, b) { return a + b; }",
		{
			{1, 2},
			{0, 1},
			{-100, 24},
			{2305988230593, 12341234},
			{1, -1},
			{i64(1 << 63 - 1), 1}, // overflow
			{i64(-(1 << 63)), -1}, // underflow
		},
	)
}

@(test)
test_add_assign :: proc(t: ^testing.T) {
	add :: proc "c" (a, b: i64) -> i64 {
		return a + b
	}
	run_exec_test2(
		t,
		add,
		"add (a, b) { a =+ b; return a; }",
		{
			{1, 2},
			{0, 1},
			{-100, 24},
			{2305988230593, 12341234},
			{1, -1},
			{i64(1 << 63 - 1), 1}, // overflow
			{i64(-(1 << 63)), -1}, // underflow
		},
	)
}

@(test)
test_abs_if_stmt :: proc(t: ^testing.T) {
	abs :: proc "c" (x: i64) -> i64 {
		return max(x, -x)
	}
	SRC :: "abs (x) { if (x < 0) return -x; else return x;}"
	run_exec_test1(
		t,
		abs,
		SRC,
		{
			{0},
			{1},
			{-1},
			{-12314},
			{12314},
			{i64(1 << 63 - 1)}, // positive limit
			{i64(-(1 << 63))}, // negative limit (overflow)
		},
	)
}

@(test)
test_abs_if_expr :: proc(t: ^testing.T) {
	abs :: proc "c" (x: i64) -> i64 {
		return max(x, -x)
	}
	SRC :: "abs (x) { return (x < 0) ? -x : x; }"
	run_exec_test1(
		t,
		abs,
		SRC,
		{
			{0},
			{1},
			{-1},
			{-12314},
			{12314},
			{i64(1 << 63 - 1)}, // positive limit
			{i64(-(1 << 63))}, // negative limit (overflow)
		},
	)
}

@(test)
test_suc :: proc(t: ^testing.T) {
	suc :: proc "c" (x: i64) -> i64 {
		return x + 1
	}
	run_exec_test1(
		t,
		suc,
		`
		suc(x) {
			return x + 1;
		}
		`,
		{
			{0},
			{1},
			{-100},
			{1 << 63 - 1}, // overflow
		},
	)
}

@(test)
test_funcs_no_args :: proc(t: ^testing.T) {
	get42 :: proc "c" () -> i64 {
		return 42
	}
	run_exec_test0(t, get42, `
		get42() {
			return suc(41);
		}
		suc(x) {
			return x + 1;
		}
		`, {{}})
}

// THIS TEST IS FLAKY TODO
@(test)
test_funcs :: proc(t: ^testing.T) {
	simple_max :: proc "c" (x, y: i64) -> i64 {
		return (x + y + abs(x - y)) / 2
	}
	run_exec_test2(
		t,
		simple_max,
		`
		max(x,y) {
			return (x + y + abs(x - y)) / 2;
		}
		abs(x) {
			if (x < 0) return -x;
			return x;
		}
		`,
		{{1, 2}, {2, 1}, {-100, 100}, {0, 0}},
	)
}

@(test)
test_while :: proc(t: ^testing.T) {
	arhithmetic_sum :: proc "c" (start, stop, step: i64) -> i64 {
		sum: i64
		for i := start; i < stop; i += step {
			sum += i
		}
		return sum
	}

	run_exec_test3(
		t,
		arhithmetic_sum,
		`
		arithmetic_sum(start, stop, step) {
			auto i, sum;
			i = start;
			sum = 0;
			while (i < stop) {
				sum =+ i;
				i =+ step;
			}
			return sum;
		}
		`,
		{{1, 10, 1}, {1, 100, 1}, {1, 100, 3}, {-124, 6346, 21}},
	)

}

@(test)
test_10args_proxy :: proc(t: ^testing.T) {
	first_bad_arg :: proc "c" (a1, a2, a3, a4, a5, a6, a7, a8, a9: i64) -> i64 {
		context = runtime.default_context()

		args := [?]i64{a1, a2, a3, a4, a5, a6, a7, a8, a9}

		for val, idx in args {
			if val != i64(idx) {
				fmt.eprintfln("proxy func: arg(%d) = %d, want %d", idx, val, idx)
			}
		}

		for val, idx in args {
			if val != i64(idx) {
				return i64(idx) + val * 1000
			}
		}

		return -1
	}

	always_neg1 :: proc "c" (a1, a2, a3, a4, a5, a6, a7, a8, a9, a10: i64) -> i64 {
		return -1
	}

	make_exec_test(10, proc(f: proc "c" (a1, a2, a3, a4, a5, a6, a7, a8, a9, a10: i64) -> i64, p: [10]i64) -> i64 {
		return f(p[0], p[1], p[2], p[3], p[4], p[5], p[6], p[7], p[8], p[9])
	})(
	t,
	always_neg1,
	`
		proxy(func, a, b, c, d, e, f, g, h, i) {
			return func(a, b, c, d, e, f, g, h, i);
		}
	`,
	{
		{transmute(i64)(first_bad_arg), 0, 1, 2, 3, 4, 5, 6, 7, 8},
		// {3, 1, 6, 1, 7, 3, 7, 4, 2, 6},
		// {6, 3, 3, 7, 9, 0, 1, 4, 3, 6},
	},
	)
}

@(test)
test_10args :: proc(t: ^testing.T) {
	build_num :: proc "c" (a1, a2, a3, a4, a5, a6, a7, a8, a9, a10: i64) -> i64 {
		context = runtime.default_context()

		args := [?]i64{a1, a2, a3, a4, a5, a6, a7, a8, a9, a10}

		acc: i64 = 0
		for val in args {
			acc = acc * 10 + val
		}

		return acc
	}

	make_exec_test(10, proc(f: proc "c" (a1, a2, a3, a4, a5, a6, a7, a8, a9, a10: i64) -> i64, p: [10]i64) -> i64 {
		return f(p[0], p[1], p[2], p[3], p[4], p[5], p[6], p[7], p[8], p[9])
	})(t, build_num, `
		build_number(a, b, c, d, e, f, g, h, i, j) {
			auto n;

			n = a;
			n = n * 10 + b;
			n = n * 10 + c;
			n = n * 10 + d;
			n = n * 10 + e;
			n = n * 10 + f;
			n = n * 10 + g;
			n = n * 10 + h;
			n = n * 10 + i;
			n = n * 10 + j;

			return n;
		}
	`, {{1, 2, 3, 4, 5, 6, 7, 8, 9, 0}, {3, 1, 6, 1, 7, 3, 7, 4, 2, 6}, {6, 3, 3, 7, 9, 0, 1, 4, 3, 6}})
}

@(test)
test_sum_loop :: proc(t: ^testing.T) {
	SRC :: ```
		sum(data, len) {
			auto i, sum;

			i = 0;
			sum = 0;
			while (i < len) {
				sum =+ data[i];
				i++;
			}

			return sum;
		}
	```

	sum :: proc "c" (data_ptr: i64, len: i64) -> i64 {
		data := slice.from_ptr(transmute([^]i64)data_ptr, int(len))
		sum: i64 = 0

		for elem in data {
			sum += elem
		}

		return sum
	}

	buf := [?]i64{235, 346, 34, 123, 243, 7, 45, 23, 53, 85, 85, 346, 45, 8}
	buf_ptr := transmute(i64)&buf

	cases := [][2]i64{{buf_ptr, 0}, {buf_ptr, 1}, {buf_ptr, 2}, {buf_ptr, 3}, {buf_ptr, 4}, {buf_ptr, len(buf)}}

	run_exec_test2(t, sum, SRC, cases)
}

@(test)
test_single_iteration_loop_with_array_index :: proc(t: ^testing.T) {
	SRC :: ```
		test(data) {
			auto i, res;

			while (i <= 0) {
				res = data[0];
				i = 1;
			}

			return res;
		}
	```

	sum :: proc "c" (data_ptr: i64) -> i64 {
		data := slice.from_ptr(transmute([^]i64)data_ptr, 10)
		return data[0]
	}

	buf: i64 = 123
	buf_ptr := transmute(i64)&buf

	run_exec_test1(t, sum, SRC, {{buf_ptr}})
}

@(test)
test_write_constant :: proc(t: ^testing.T) {
	SRC :: ```
		get_num() {
			/* make the reg alocator allocate something on the stack */

			auto n1, n2, n3, n4, n5, n6, n7, n8, n9, n10, n11, n12, n13, n14, n15, n16, n17, n18, n19, n20;
			n1 = 1;
			n2 = 2;
			n3 = 3;
			n4 = 4;
			n5 = 5;
			n6 = 6;
			n7 = 7;
			n8 = 8;
			n9 = 9;
			n10 = 10;
			n11 = 11;
			n12 = 12;
			n13 = 13;
			n14 = 14;
			n15 = 15;
			n16 = 16;
			n17 = 17;
			n18 = 18;
			n19 = 19;
			n20 = 20;

			return n1 + n2 + n3 + n4 + n5 + n6 + n7 + n8 + n9 + n10 + n11 + n12 + n13 + n14 + n15 + n16 + n17 + n18 
				+ n19 + n20;
		}
	```
	judge :: proc "c" () -> i64 {
		sum: i64
		for i in i64(1) ..= 20 {
			sum += i
		}
		return sum
	}

	run_exec_test0(t, judge, SRC, {{}})
}

@(test)
test_sum_loop_unrolled :: proc(t: ^testing.T) {
	SRC :: ```
		sum(data) {
			auto i, sum;

			sum = 0;
			i = 0;

			sum =+ data[i];
			i++;
			sum =+ data[i];
			i++;
			sum =+ data[i];
			i++;
			sum =+ data[i];
			i++;

			return sum;
		}
	```

	LEN :: 4
	buf := [LEN]i64{235, 346, 34, 123}

	sum :: proc "c" (data_ptr: i64) -> i64 {
		data := slice.from_ptr(transmute([^]i64)data_ptr, LEN)
		sum: i64 = 0

		for elem in data {
			sum += elem
		}

		return sum
	}

	run_exec_test1(t, sum, SRC, {{transmute(i64)(&buf)}})
}

@(test)
test_index :: proc(t: ^testing.T) {
	SRC :: ```
		index(data, idx) {
			return data[idx];
		}
	```

	judge :: proc "c" (data, idx: i64) -> i64 {
		data := transmute([^]i64)data
		return data[idx]
	}

	buf: [100]i64
	cases: [len(buf)][2]i64

	for &elem, idx in buf {
		elem = i64(rand.uint64())
		cases[idx] = {transmute(i64)&buf, i64(idx)}
	}

	run_exec_test2(t, judge, SRC, cases[:])
}

@(test)
test_loop_counter :: proc(t: ^testing.T) {
	SRC :: ```
		counter(len) {
			auto i;
			i = 0;

			while (i < len) {
				i++;
			}

			return i;
		}
	```

	judge :: proc "c" (x: i64) -> i64 {
		return max(x, 0)
	}

	run_exec_test1(t, judge, SRC, {{0}, {1}, {2}, {10}, {13}, {100}})
}

@(test)
test_sum_args :: proc(t: ^testing.T) {
	SRC :: ```
		sum(dst, a, b, c) {
			*dst = 0;
			*dst =+ a;
			*dst =+ b;
			*dst =+ c;

			return *dst;
		}
	```

	sum :: proc "c" (_, b, c, d: i64) -> i64 {
		return b + c + d
	}

	dst: i64
	dst_p := transmute(i64)&dst

	run_exec_test4(
		t,
		sum,
		SRC,
		{{dst_p, 0, 0, 0}, {dst_p, 2, 3, 4}, {dst_p, -347, -34534, -234634567}, {dst_p, 3236, -3463, 235623}},
	)
}

@(test)
test_array_index :: proc(t: ^testing.T) {
	SRC :: ```
		array(data) {
			return data[1];
		}
	```

	array :: proc "c" (ptr: i64) -> i64 {
		ptr := transmute([^]i64)ptr
		return ptr[1]
	}

	arrays := [?][3]i64{{0, 0, 0}, {43, 6, 12}, {-12, 3246, 235}, {1245, -235, 2356}, {100, 100, 100}, {1, 2, 3}}
	cases: [len(arrays)][1]i64
	for &arr, idx in arrays {
		cases[idx] = transmute(i64)&arr
	}

	run_exec_test1(t, array, SRC, cases[:])
}

@(test)
test_array_index_var :: proc(t: ^testing.T) {
	SRC :: ```
		array(data) {
			auto i;
			i = 0;
			i++;
			return data[i];
		}
	```

	array :: proc "c" (ptr: i64) -> i64 {
		ptr := transmute(^[3]i64)ptr
		return ptr[1]
	}

	arrays := [?][3]i64{{0, 0, 0}, {43, 6, 12}, {-12, 3246, 235}, {1245, -235, 2356}, {100, 100, 100}, {1, 2, 3}}
	cases: [len(arrays)][1]i64
	for &arr, idx in arrays {
		cases[idx] = transmute(i64)&arr
	}

	run_exec_test1(t, array, SRC, cases[:])
}

@(test)
test_pointer_load :: proc(t: ^testing.T) {
	SRC :: ```
		ptrload(a) {
			return *a;
		}
	```

	ptrload :: proc "c" (a: i64) -> i64 {
		return (transmute(^i64)a)^
	}

	tests := [?]i64{1, 0, -100, 1000, -1}
	ptrs: [len(tests)][1]i64
	for &val, idx in tests {
		ptrs[idx][0] = transmute(i64)&val
	}

	run_exec_test1(t, ptrload, SRC, ptrs[:])
}

@(test)
test_conditional_call :: proc(t: ^testing.T) {
	SRC :: ```
		func(a, b, user_op) {
			auto f;
			if (user_op == 0) {
				f = add;
			} else {
				f = user_op;
			}
			return f(a, b);
		}
		add(a, b) {
			return a + b;
		}
	```

	user_op :: proc "c" (a, b: i64) -> i64 {
		return a * 100000 + b
	}

	user_op_ptr := transmute(i64)user_op

	judge :: proc "c" (a, b, op: i64) -> i64 {
		op := transmute(proc "c" (a, b: i64) -> i64)op
		if op == nil {
			return a + b
		} else {
			return op(a, b)
		}
	}

	run_exec_test3(
		t,
		judge,
		SRC,
		{ 	//
			{1, 2, user_op_ptr},
			{1, 2, 0},
			{100, 2, user_op_ptr},
			{100, 2, 0},
			{-123, 456, user_op_ptr},
			{-123, 456, 0},
		},
	)
}

@(test)
test_chained_assign :: proc(t: ^testing.T) {
	SRC :: ```
		func() {
			auto a, b, c;
			a = b = c = 2;
			return a * b * c;
		}
	```

	run_exec_test_no_args(t, SRC, 8)
}

@(test)
test_pre_increment_loop :: proc(t: ^testing.T) {
	SRC :: ```
		func() {
			auto res, i;
			i = 0;
			while (++i < 100) {
				res++;
			}
			return res;
		}
	```

	run_exec_test_no_args(t, SRC, 99)
}

@(test)
test_local_array :: proc(t: ^testing.T) {
	SRC :: ```
		func(x) {
			auto vec 5;

			vec[2] = x;
			return vec[2];
		}
	```

	judge :: proc "c" (x: i64) -> i64 {
		return x
	}

	run_exec_test1(t, judge, SRC, {{0}, {1}, {-100}, {1204936}, {249568349634}, {-43634690834}})
}

@(test)
test_local_array_addr :: proc(t: ^testing.T) {
	SRC :: ```
		func() {
			auto vec 5;

			auto a, b, c;

			a = vec;
			b = &vec[0];
			c = &*vec;

			return (a != b) + (a != c);
		}
	```

	run_exec_test_no_args(t, SRC, 0)

}

@(test)
test_array_stuff :: proc(t: ^testing.T) {
	SRC :: ```
		func(a, b, c, x0, checker, ans) {
			auto vec 10;

			vec[0] = x0 % c;

			auto i;
			i = 0;

			while (++i < 10) {
				vec[i] = (vec[i-1] * a + b) % c;
			}

			return checker(vec, ans);
		}
	```

	gen_seq :: proc "contextless" (a, b, c, x0: i64) -> [10]i64 {
		res: [10]i64
		res[0] = x0 % c

		for i in 1 ..< 10 {
			res[i] = (res[i - 1] * a + b) % c
		}

		return res
	}

	checker :: proc "c" (ptr: ^[10]i64, ans: ^[10]i64) -> i64 {
		bad: bool
		for i in 0 ..< 10 {
			if ptr[i] != ans[i] {
				context = runtime.default_context()
				fmt.eprintfln("checker: arr[%d] = %d, want %d", i, ptr[i], ans[i])
				bad = true
			}
		}

		return i64(bad)
	}

	ans :: proc "c" (a, b, c, x0, checker, ans: i64) -> i64 {
		return 0
	}

	args := [?][4]i64 { 	//
		{1, 1, 1023, 1},
		{3457, 2297, 7699, 6143},
		{3947, 3967, 7919, 4001},
	}

	arrs: [len(args)][10]i64
	cases: [len(args)][6]i64

	for arg, idx in args {
		arrs[idx] = gen_seq(arg.x, arg.y, arg.z, arg.w)
		cases[idx] = {arg.x, arg.y, arg.z, arg.w, transmute(i64)checker, transmute(i64)&arrs[idx]}
	}

	run_exec_test6(t, ans, SRC, cases[:])

}

@(test)
test_high_octal_lit :: proc(t: ^testing.T) {
	run_exec_test_no_args(t, "func() {return 091;}", 9 * 8 + 1)
}

@(test)
test_right_assoc_conditional :: proc(t: ^testing.T) {
	SRC :: `cond() { return 1 ? 0 : 1 ? 2 : 3; }`
	run_exec_test_no_args(t, SRC, 0)
}

@(test)
test_goto1 :: proc(t: ^testing.T) {
	SRC :: ```
		func (x) {
			auto sum;
		loop:
			sum =+ x--;
			if (x > 0) goto loop;
			return sum;
		}

	```
	judge :: proc "c" (x: i64) -> i64 {
		sum: i64 = 0
		for x := x; x > 0; x -= 1 {
			sum += x
		}
		return sum
	}

	run_exec_test1(t, judge, SRC, {0, 100, 43})
}

@(test)
test_goto2 :: proc(t: ^testing.T) {
	SRC :: ```
		func (x) {
			auto sum;
		loop:
			sum =+ x;
			if (--x > 0) goto loop;
			return sum;
		}

	```
	judge :: proc "c" (x: i64) -> i64 {
		sum: i64 = 0
		for x := x; x > 0; x -= 1 {
			sum += x
		}
		return sum
	}

	run_exec_test1(t, judge, SRC, {0, 100, 43})
}

@(test)
test_switch :: proc(t: ^testing.T) {
	SRC :: ```
		func (x) {
			switch (x) {
			case 0:
				return 0;
			case 1:
				return 111;
			case 2:
				x++;
			case 3:
				return x;

			case 4:
				return -99999;
			}

			return -1;
		}
	```

	judge :: proc "c" (x: i64) -> i64 {
		switch x {
		case 0: return 0
		case 1: return 111
		case 2: return x + 1
		case 3: return x
		case 4: return -99999
		case: return -1
		}
	}

	run_exec_test1(t, judge, SRC, {0, 1, 2, 3, 4, 100})
}
