package x86

import "base:intrinsics"
import "base:runtime"
import "core:debug/trace"
import "core:fmt"
import "core:log"
import "core:math/rand"
import vmem "core:mem/virtual"
import "core:os"
import "core:reflect"
import "core:rexcode/isa/x86"
import "core:slice"
import "core:strings"
import "core:sync"
import "core:testing"
import "core:time"
import astprint "src:ast/print"
import "src:ir/optimization"
import stdlib "src:std/lib"

import "src:ir"
import irprint "src:ir/print"
import "src:parser"

tu_from_source :: proc(t: ^testing.T, src: string) -> ir.TranslationUnit {
	res := parser.must_parse(t, src)

	s := astprint.to_string(..res)
	log.debugf("====== AST ======\n%s", s)
	delete(s)

	return ir.new_from_ast(res)
}

vmem_alloc :: proc(size: int) -> []u8 {
	assert(size >= 0)
	if size == 0 {
		return nil
	}

	data, err := vmem.reserve_and_commit(uint(size))
	if err != nil {
		log.errorf("reserve_and_commit(%d): %v", size, err)
		return nil
	}

	if !vmem.protect(raw_data(data), uint(size), {.Write}) {
		log.errorf("failed to make virtual memory writable")
		vmem.release(raw_data(data), len(data))
		return nil
	}

	return data
}

vmem_protect_exec_only :: proc(buf: []u8) {
	if buf == nil || len(buf) == 0 {
		return
	}

	if !vmem.protect(raw_data(buf), len(buf), {.Execute}) {
		log.errorf("failed to make virtual memory executable")
	}
}

vmem_free :: proc(buf: []u8) {
	if buf != nil {
		vmem.release(raw_data(buf), len(buf))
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

log_disassemble_rexcode :: proc(code: []byte) {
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

	_, ok := x86.decode(code, nil, &instr, &instr_info, &labels, &errors)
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

log_disassemble_r2 :: proc(code: []byte) {
	@(static) mu: sync.Mutex
	sync.guard(&mu)

	stdin_r, stdin_w, pipe_err := os.pipe()
	fmt.assertf(pipe_err == nil, "create pipe: %v", pipe_err)

	if _, err := os.write(stdin_w, code); err != nil {
		fmt.panicf("disassemble: write to pipe: %v", err)
	}

	os.close(stdin_w)

	st, stdout, stderr, err := os.process_exec(
		{
			stdin = stdin_r,
			env = {"NOENV=1"},
			command = {"rasm2", "-B", "-a", "x86", "-b", "64", "-l", fmt.tprint(len(code)), "-d", "-"},
		},
		context.allocator,
	)

	if len(stderr) > 0 {
		log.debugf("rasm2 stderr:\n%s", string(stderr))
	}

	delete(stderr)
	defer delete(stdout)

	os.close(stdin_r)

	assert(st.exited)
	fmt.assertf(err == nil, "disassemble: r2: %v", err)

	log.debugf("====== ASSEMBLY ======\n%s", string(stdout))
}

log_disassemble :: log_disassemble_r2 when #config(R2_DISASM, false) else log_disassemble_rexcode

run_exec_test_args :: proc(t: ^testing.T, $N: int, judge: $F, src: string, cases: [][N]i64) where N >= 0,
	intrinsics.type_is_proc(F) {
	context.assertion_failure_proc = trace.assertion_failure_proc

	PARAMS :: intrinsics.type_proc_parameter_count(F)

	#assert(PARAMS == N)

	if !check_proc_type(F, PARAMS) {
		return
	}

	CaseIDX :: struct {
		args: [PARAMS]i64,
		idx:  int,
	}

	// Compile source into x86 assembly
	s: CompilerState
	buf: []u8
	defer vmem_free(buf)
	instr_buf: []u8 // view into buf
	func: rawptr // points into buf

	// TODO: run type check just in case
	{
		tu := tu_from_source(t, src)
		defer ir.unit_destroy(tu)

		optimization.optimize(&tu)

		s = CompilerState {
			unit = tu,
		}
		defer {
			delete(s.globals)
			delete(s.instr_buf)
			delete(s.label_buf)
		}
		register_globals(&s)

		for func in tu.funcs {
			compile_func(&s, func)
		}

		buf = vmem_alloc(x86.encode_max_code_size(s.instr_buf[:]))

		relocs: [dynamic]x86.Relocation
		errs: [dynamic]x86.Error
		defer {
			delete(relocs)
			delete(errs)
		}

		n, ok := x86.encode(s.instr_buf[:], s.label_buf[:], buf, &relocs, &errs)
		instr_buf = buf[:n]

		vmem_protect_exec_only(buf)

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

		label := s.globals[tu.funcs[0].id].label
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
	log_disassemble(instr_buf)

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

	call :: proc(f: $F, args: [N]i64) -> i64 {
		when N == 0 {
			return (transmute(proc "c" () -> i64)f)()
		} else {
			when N == 1 {
				f := transmute(proc "c" (a1: i64) -> i64)(f)
			} else when N == 2 {
				f := transmute(proc "c" (a1, a2: i64) -> i64)(f)
			} else when N == 3 {
				f := transmute(proc "c" (a1, a2, a3: i64) -> i64)(f)
			} else when N == 4 {
				f := transmute(proc "c" (a1, a2, a3, a4: i64) -> i64)(f)
			} else when N == 5 {
				f := transmute(proc "c" (a1, a2, a3, a4, a5: i64) -> i64)(f)
			} else when N == 6 {
				f := transmute(proc "c" (a1, a2, a3, a4, a5, a6: i64) -> i64)(f)
			} else when N == 7 {
				f := transmute(proc "c" (a1, a2, a3, a4, a5, a6, a7: i64) -> i64)(f)
			} else when N == 8 {
				f := transmute(proc "c" (a1, a2, a3, a4, a5, a6, a7, a8: i64) -> i64)(f)
			} else when N == 9 {
				f := transmute(proc "c" (a1, a2, a3, a4, a5, a6, a7, a8, a9: i64) -> i64)(f)
			} else when N == 10 {
				f := transmute(proc "c" (a1, a2, a3, a4, a5, a6, a7, a8, a9, a10: i64) -> i64)(f)
			} else {
				#panic("at most 10 arguments are supported")
			}

			return f(**args)
		}
	}

	// Run test cases
	for _ in 0 ..< REPS {
		rand.shuffle(cases_idx)
		for tc in cases_idx {
			tcidx := tc.idx
			args := tc.args
			args_s := print_ints(args[:])
			defer delete(args_s)

			want := call(judge, args)
			res := call(func, args)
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

run_exec_test_no_args :: proc(t: ^testing.T, src: string, $want: i64) {
	P :: proc "c" () -> i64 {
		return want
	}
	run_exec_test_args(t, 0, P, src, {{}})
}

run_exec_test :: proc {
	run_exec_test_no_args,
	run_exec_test_args,
}

check_proc_type :: proc(T: typeid, want_params: int) -> (ok: bool) {
	ti := type_info_of(T)
	ti = reflect.type_info_base(ti)

	p: ^reflect.Type_Info_Procedure
	p, ok = ti.variant.(^reflect.Type_Info_Procedure)
	if !ok {
		log.errorf("type %v is not a procedure", T)
		return false
	}

	ok = true

	if p.convention != .CDecl {
		log.errorf("proc %v must have C calling convention", T)
		ok = false
	}

	if p.variadic {
		log.error("proc %v cannot be variadic", T)
		ok = false
	}

	check_type :: proc(ti: ^reflect.Type_Info, ok: ^bool) {
		if ti.size != size_of(u64) {
			log.errorf("type %v is not an i64 (size %d)", ti.id, ti.size)
			ok^ = false
		}
		if ti.align != align_of(u64) {
			log.errorf("type %v is not an i64 (align %d)", ti.id, ti.size)
			ok^ = false
		}
	}

	if p.params == nil {
		if want_params != 0 {
			log.errorf("proc %v has 0 params, want %d", T, want_params)
			ok = false
		}
	} else if params, ok := p.params.variant.(^reflect.Type_Info_Parameters); ok {
		if len(params.types) != want_params {
			log.errorf("proc %v has %d params, want %d", T, len(params.types), want_params)
			ok = false
		}

		for t in params.types {
			check_type(t, &ok)
		}
	} else {
		if want_params != 1 {
			log.errorf("proc %v has 1 param, want %d", T, want_params)
			ok = false
		}

		check_type(p.params, &ok)
	}

	if p.results == nil {
		log.errorf("proc %v has no return value", T)
		ok = false
	} else if results, ok := p.results.variant.(^reflect.Type_Info_Parameters); ok {
		if len(results.types) != 1 {
			log.errorf("proc %v has %d return values, want 1", T, len(results.types))
			ok = false
		}
		for t in results.types {
			check_type(t, &ok)
		}
	} else {
		check_type(p.results, &ok)
	}

	return ok
}

@(test)
test_add :: proc(t: ^testing.T) {
	add :: proc "c" (a, b: i64) -> i64 {
		return a + b
	}
	run_exec_test(
		t,
		2,
		add,
		"add (a, b) { return a + b; }",
		[][2]i64 {
			{1, 2},
			{0, 1},
			{-100, 24},
			{2305988230593, 12341234},
			{1, -1},
			{max(i64), 1}, // overflow
			{min(i64), -1}, // underflow
		},
	)
}

@(test)
test_add_assign :: proc(t: ^testing.T) {
	add :: proc "c" (a, b: i64) -> i64 {
		return a + b
	}
	run_exec_test(
		t,
		2,
		add,
		"add (a, b) { a =+ b; return a; }",
		[][2]i64 {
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
	run_exec_test(
		t,
		1,
		abs,
		SRC,
		[][1]i64 {
			0,
			1,
			-1,
			-12314,
			12314,
			max(i64), // no overflow
			min(i64), // overflow
		},
	)
}

@(test)
test_abs_if_expr :: proc(t: ^testing.T) {
	abs :: proc "c" (x: i64) -> i64 {
		return max(x, -x)
	}
	SRC :: "abs (x) { return (x < 0) ? -x : x; }"
	run_exec_test(
		t,
		1,
		abs,
		SRC,
		[][1]i64 {
			0,
			1,
			-1,
			-12314,
			12314,
			max(i64), // no overflow
			min(i64), // overflow
		},
	)
}

@(test)
test_suc :: proc(t: ^testing.T) {
	suc :: proc "c" (x: i64) -> i64 {
		return x + 1
	}
	SRC :: "suc(x) { return x + 1; }"
	run_exec_test(
		t,
		1,
		suc,
		SRC,
		[][1]i64 {
			0,
			1,
			-100,
			max(i64), // overflow
		},
	)
}

@(test)
test_funcs_no_args :: proc(t: ^testing.T) {
	run_exec_test(t, `
		get42() {
			return suc(41);
		}
		suc(x) {
			return x + 1;
		}
		`, 42)
}

@(test)
test_funcs :: proc(t: ^testing.T) {
	simple_max :: proc "c" (x, y: i64) -> i64 {
		return (x + y + abs(x - y)) / 2
	}
	run_exec_test(
		t,
		2,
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
		[][2]i64{{1, 2}, {2, 1}, {-100, 100}, {0, 0}},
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

	run_exec_test(
		t,
		3,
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
		[][3]i64{{1, 10, 1}, {1, 100, 1}, {1, 100, 3}, {-124, 6346, 21}},
	)

}

@(test)
test_10args_proxy :: proc(t: ^testing.T) {
	first_bad_arg :: proc "c" (a1, a2, a3, a4, a5, a6, a7, a8, a9: i64) -> i64 {
		context = runtime.default_context()

		args := [?]i64{a1, a2, a3, a4, a5, a6, a7, a8, a9}

		for val, idx in args {
			want := i64(idx + 1000)
			if val != want {
				fmt.eprintfln("proxy func: arg(%d) = %d, want %d", idx, val, want)
			}
		}

		for val, idx in args {
			want := i64(idx + 1000)
			if val != want {
				return i64(idx) + val * 100000
			}
		}

		return -1
	}

	always_neg1 :: proc "c" (a1, a2, a3, a4, a5, a6, a7, a8, a9, a10: i64) -> i64 {
		return -1
	}

	run_exec_test(
		t,
		10,
		always_neg1,
		```
			proxy(func, a, b, c, d, e, f, g, h, i) {
				return func(a, b, c, d, e, f, g, h, i);
			}
		```,
		[][10]i64{{transmute(i64)(first_bad_arg), 1000, 1001, 1002, 1003, 1004, 1005, 1006, 1007, 1008}},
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

	run_exec_test(
		t,
		10,
		build_num,
		```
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
		```,
		[][10]i64{{1, 2, 3, 4, 5, 6, 7, 8, 9, 0}, {3, 1, 6, 1, 7, 3, 7, 4, 2, 6}, {6, 3, 3, 7, 9, 0, 1, 4, 3, 6}},
	)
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

	sum :: proc "c" (data_ptr: stdlib.Pointer([^]i64), len: i64) -> i64 {
		data := slice.from_ptr(stdlib.get(data_ptr), int(len))
		sum: i64 = 0

		for elem in data {
			sum += elem
		}

		return sum
	}

	buf := [?]i64{235, 346, 34, 123, 243, 7, 45, 23, 53, 85, 85, 346, 45, 8}
	buf_ptr := stdlib.make_raw_pointer(i64, &buf)

	cases := [][2]i64{{buf_ptr, 0}, {buf_ptr, 1}, {buf_ptr, 2}, {buf_ptr, 3}, {buf_ptr, 4}, {buf_ptr, len(buf)}}

	run_exec_test(t, 2, sum, SRC, cases)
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

	dereference :: proc "c" (data_ptr: stdlib.Pointer(^i64)) -> i64 {
		return stdlib.get(data_ptr)^
	}

	buf: i64 = 123
	buf_ptr := stdlib.make_raw_pointer(&buf)

	run_exec_test(t, 1, dereference, SRC, [][1]i64{buf_ptr})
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

	run_exec_test(t, SRC, 20 * 21 / 2)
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

	sum :: proc "c" (data_ptr: stdlib.Pointer([^]i64)) -> i64 {
		data := slice.from_ptr(stdlib.get(data_ptr), LEN)

		sum: i64 = 0
		for elem in data {
			sum += elem
		}

		return sum
	}

	run_exec_test(t, 1, sum, SRC, [][1]i64{stdlib.make_raw_pointer(i64, &buf)})
}

@(test)
test_index :: proc(t: ^testing.T) {
	SRC :: ```
		index(data, idx) {
			return data[idx];
		}
	```

	judge :: proc "c" (data: stdlib.Pointer([^]i64), idx: i64) -> i64 {
		data := stdlib.get(data)
		return data[idx]
	}

	buf: [100]i64
	cases: [len(buf)][2]i64

	for &elem, idx in buf {
		elem = i64(rand.uint64())
		cases[idx] = {stdlib.make_raw_pointer(i64, &buf), i64(idx)}
	}

	run_exec_test(t, 2, judge, SRC, cases[:])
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

	run_exec_test(t, 1, judge, SRC, [][1]i64{0, 1, 2, 10, 13, 100})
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
	dst_p := stdlib.make_raw_pointer(i64, &dst)

	run_exec_test(
		t,
		4,
		sum,
		SRC,
		[][4]i64{{dst_p, 0, 0, 0}, {dst_p, 2, 3, 4}, {dst_p, -347, -34534, -234634567}, {dst_p, 3236, -3463, 235623}},
	)
}

@(test)
test_array_index_1 :: proc(t: ^testing.T) {
	SRC :: ```
		array(data) {
			return data[1];
		}
	```

	array :: proc "c" (ptr: stdlib.Pointer([^]i64)) -> i64 {
		ptr := stdlib.get(ptr)
		return ptr[1]
	}

	arrays := [?][3]i64{{0, 0, 0}, {43, 6, 12}, {-12, 3246, 235}, {1245, -235, 2356}, {101, 102, 103}, {1, 2, 3}}

	cases: [len(arrays)][1]i64
	for &arr, idx in arrays {
		cases[idx] = stdlib.make_raw_pointer(i64, &arr)
	}

	run_exec_test(t, 1, array, SRC, cases[:])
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

	array :: proc "c" (ptr: stdlib.Pointer([^]i64)) -> i64 {
		ptr := stdlib.get(ptr)
		return ptr[1]
	}

	arrays := [?][3]i64{{0, 0, 0}, {43, 6, 12}, {-12, 3246, 235}, {1245, -235, 2356}, {101, 102, 103}, {1, 2, 3}}

	cases: [len(arrays)][1]i64
	for &arr, idx in arrays {
		cases[idx] = stdlib.make_raw_pointer(i64, &arr)
	}

	run_exec_test(t, 1, array, SRC, cases[:])
}

@(test)
test_pointer_load :: proc(t: ^testing.T) {
	SRC :: ```
		ptrload(a) {
			return *a;
		}
	```

	ptrload :: proc "c" (a: stdlib.Pointer(^i64)) -> i64 {
		return stdlib.get(a)^
	}

	tests := [?]i64{1, 0, -100, 1000, -1}
	ptrs: [len(tests)][1]i64
	for &val, idx in tests {
		ptrs[idx][0] = stdlib.make_raw_pointer(i64, &val)
	}

	run_exec_test(t, 1, ptrload, SRC, ptrs[:])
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

	judge :: proc "c" (a, b: i64, op: proc "c" (lhs, rhs: i64) -> i64) -> i64 {
		if op == nil {
			return a + b
		} else {
			return op(a, b)
		}
	}

	run_exec_test(
		t,
		3,
		judge,
		SRC,
		[][3]i64 { 	//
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

	run_exec_test(t, SRC, 8)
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

	run_exec_test(t, SRC, 99)
}

@(test)
test_local_array :: proc(t: ^testing.T) {
	SRC :: ```
		func(x, idx) {
			auto vec 5;

			vec[idx] = x;
			return vec[idx];
		}
	```

	judge :: proc "c" (x, _: i64) -> i64 {
		return x
	}

	tests: [10 * 5][2]i64
	for &tc, idx in tests {
		tc[0] = i64(rand.uint64())
		tc[1] = i64(idx % 5)
	}

	run_exec_test(t, 2, judge, SRC, tests[:])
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
	// a, b, c, x0 - integers
	// checker - function pointer
	// ans - opaque 64 bit value passed to checker (^[10]i64)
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

		for i in 1 ..< len(res) {
			res[i] = (res[i - 1] * a + b) % c
		}

		return res
	}

	checker :: proc "c" (ptr: stdlib.Pointer(^[10]i64), ans: ^[10]i64) -> i64 {
		ptr := stdlib.get(ptr)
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

		// B does not inspect this pointer, keep it raw.
		ans := transmute(i64)(&arrs[idx])

		cases[idx] = {arg.x, arg.y, arg.z, arg.w, transmute(i64)checker, ans}
	}

	run_exec_test(t, 6, ans, SRC, cases[:])
}

@(test)
test_high_octal_lit :: proc(t: ^testing.T) {
	run_exec_test(t, "func() {return 091;}", 9 * 8 + 1)

	run_exec_test(t, "func() {return 089898;}", (((8 * 8 + 9) * 8 + 8) * 8 + 9) * 8 + 8)
}

@(test)
test_right_assoc_conditional :: proc(t: ^testing.T) {
	SRC :: `cond() { return 1 ? 0 : 1 ? 2 : 3; }`
	run_exec_test(t, SRC, 0)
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

	run_exec_test(t, 1, judge, SRC, [][1]i64{0, 100, 43})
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

	run_exec_test(t, 1, judge, SRC, [][1]i64{0, 100, 43})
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

	run_exec_test(t, 1, judge, SRC, [][1]i64{0, 1, 2, 3, 4, 100})
}
