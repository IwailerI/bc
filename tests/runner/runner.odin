package runner

import "base:intrinsics"
import "base:runtime"
import "core:bytes"
import "core:crypto"
import "core:crypto/sha2"
import "core:debug/trace"
import "core:diff"
import "core:encoding/hex"
import "core:flags"
import "core:fmt"
import "core:log"
import "core:mem"
import vmem "core:mem/virtual"
import "core:os"
import "core:path/filepath"
import "core:slice"
import "core:strings"
import "core:sync"
import "core:text/regex"
import "core:thread"
import "core:time"

CONFIG: struct {
	verbose:  bool `usage:"if true, print debug logs"`,
	temp_dir: string `usage:"if set, temporary files will be written there and directory will not be deleted"`,
	threads:  uint `usage:"number of threads to use when running tests"`,
	compiler: string `usage:"path to compiler binary to test" args:"required"`,
	testlib:  string `usage:"path to the testlib collection for the judge, flag is not passed if this path is empty"`,
	run:      string `usage:"regex of tests to run, 'suite/test/case' or 'suite/test' or 'test'"`,
	overflow: [dynamic]string `usage:"filenames of test suites to run"`,
}

main :: proc() {
	CONFIG.threads = 16

	ok: bool
	main_block: {
		context.assertion_failure_proc = trace.assertion_failure_proc

		flags.parse_or_exit(&CONFIG, os.args)

		when ODIN_DEBUG {
			tracking_alloc: trace.Tracking_Allocator
			trace.tracking_allocator_init(&tracking_alloc, context.allocator)
			defer {
				trace.tracking_allocator_print_results(&tracking_alloc)
				trace.tracking_allocator_destroy(&tracking_alloc)
			}
			context.allocator = trace.tracking_allocator(&tracking_alloc)
		}

		console_logger := log.create_console_logger(.Debug if CONFIG.verbose else .Info)
		context.logger = console_logger
		defer log.destroy_console_logger(console_logger)

		parse_test_regex(CONFIG.run)

		if len(CONFIG.overflow) == 0 {
			log.warn("no tests to run")
			ok = true
			break main_block
		}

		should_delete_temp := false
		if CONFIG.temp_dir == "" {
			tmpdir, err := os.temp_dir(context.temp_allocator)
			if err != nil {
				log.panicf("get temp dir: %v", err)
			}

			joined: string
			joined, err = filepath.join(
				{tmpdir, fmt.tprintf("testrunner.%s", rand_text(allocator = context.temp_allocator))},
				allocator = global_static_arena,
			)
			if err != nil {
				log.panicf("join temp dir: %v", err)
			}

			CONFIG.temp_dir = joined
			should_delete_temp = true
		}

		log.infof("using temp dir %q (cleanup on exit = %v)", CONFIG.temp_dir, should_delete_temp)
		if err := os.mkdir_all(CONFIG.temp_dir); err != nil && err != .Exist {
			fmt.panicf("create temp dir %q: %v", CONFIG.temp_dir, err)
		}

		defer if should_delete_temp {
			os.remove_all(CONFIG.temp_dir)
		}

		ok = true
		for fname in CONFIG.overflow {
			free_all(context.temp_allocator)
			res := run_test_suite(fname)
			ok = ok && res
		}

		failures := global_failed_tests.data[:]
		ok = ok && len(failures) == 0

		if ok {
			log.info("All tests passed.")
			break main_block
		}

		slice.sort(failures)

		sb: strings.Builder
		defer strings.builder_destroy(&sb)

		strings.write_string(&sb, "Test failures:\n")
		for fail in failures {
			fmt.sbprintfln(&sb, " - %s", fail)
		}

		log.error(strings.to_string(sb))
	}

	if !ok {
		os.exit(1)
	}
}

global_failed_tests: struct {
	data: [dynamic; 1024]string,
	mu:   sync.Mutex,
}

register_test_failure :: proc(name: string) {
	name := strings.clone(name, global_static_arena)

	sync.guard(&global_failed_tests.mu)

	n := append(&global_failed_tests.data, name)
	if n < 1 {
		fmt.panicf("failed to register failed test %q: over %d failures", name, cap(global_failed_tests.data))
	}
}

test_regex: [3]regex.Regular_Expression

parse_test_regex :: proc(s: string) {
	runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

	parts := strings.split_n(s, "/", 3, context.temp_allocator)

	src_strings: [3]string

	switch len(parts) {
	case 1: // */test/*
			src_strings[1] = parts[0]
	case 2: // suite/test/*
			copy(src_strings[:2], parts)
	case 3: // suite/test/case
			copy(src_strings[:], parts)
	case: unreachable()
	}

	for p, idx in src_strings {
		res, err := regex.create(p, {.Case_Insensitive, .No_Capture}, global_static_arena)
		if err != nil {
			fmt.panicf("compile -run pattern %q: %w", p, err)
		}
		test_regex[idx] = res
	}
}

should_run_test :: proc(s: string) -> bool {
	runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

	parts := strings.split_n(s, "/", 3, context.temp_allocator)

	for part, idx in parts {
		_, ok := regex.match(test_regex[idx], part, context.temp_allocator, context.temp_allocator)
		if !ok {
			return false
		}
	}

	return true
}

ExecFailure :: struct {
	stdout: []byte,
	stderr: []byte,
	state:  os.Process_State,
	err:    os.Error,
}

SubmissionCompilationFailed :: distinct ExecFailure
JudgeCompilationFailed :: distinct ExecFailure

Error :: union {
	runtime.Allocator_Error,
	JudgeCompilationFailed,
	SubmissionCompilationFailed,
	ParseError,
}

TestData :: struct {
	testdir:      string,
	tempdir:      string,
	compiler_bin: string,
	compiler_sha: [sha2.DIGEST_SIZE_256]byte,
}

ProcessRunError :: union #shared_nil {
	os.Error,
	ProcessRunErrorCode,
}

ProcessRunErrorCode :: enum {
	NONE,
	CRASHED,
	BAD_EXIT_CODE,
}

read_to_dynamic_array :: proc(dst: ^[dynamic]byte, f: ^os.File) -> os.Error {
	MIN_READ_SIZE :: 256

	for {
		if left := cap(dst^) - len(dst^); left < MIN_READ_SIZE {
			new_cap := max(cap(dst^) * 2, len(dst^) + MIN_READ_SIZE)
			reserve(dst, new_cap) or_return
		}

		old_len := len(dst^)
		resize(dst, cap(dst^))

		n, err := os.read(f, dst[old_len:])
		resize(dst, old_len + n)

		if err == .EOF || err == .Broken_Pipe {
			return nil
		}

		err or_return
	}
}

NO_ENV :: []string{"NOENV=1"}

// process_run is a thread-safe wrapper for os.process_run or os.process_start.
process_run :: proc(
	binary: string,
	args: []string = nil,
	env := NO_ENV,
	stdin: string = "",
	stdout: ^[dynamic]byte = nil,
	stderr: ^[dynamic]byte = nil,
	working_dir := "",
	timeout := 10 * time.Second,
) -> ProcessRunError {
	// Guards thread-unsafe os.process_start call.
	@(static) mu: sync.Mutex

	log.debugf("running command: %q %q", binary, args)

	process: os.Process
	stdout_r, stdout_w, stderr_r, stderr_w: ^os.File // Pipes
	stdin_f: ^os.File // File

	defer {
		if process != {} { _ = os.process_kill(process) }
		os.close(stdout_w)
		os.close(stderr_w)
		os.close(stdout_r)
		os.close(stderr_r)
		os.close(stdin_f)
	}

	runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

	command := make([]string, len(args) + 1, context.temp_allocator)
	command[0] = binary
	copy(command[1:], args)

	desc := os.Process_Desc {
		env         = env,
		command     = command,
		working_dir = working_dir,
	}

	if stdout != nil {
		stdout_r, stdout_w = os.pipe() or_return
		desc.stdout = stdout_w
	}

	if stderr != nil {
		stderr_r, stderr_w = os.pipe() or_return
		desc.stderr = stderr_w
	}

	if stdin != "" {
		stdin_f = os.open(stdin) or_return
		desc.stdin = stdin_f
	}

	{sync.guard(&mu)

		defer {
			os.close(stdout_w)
			stdout_w = nil

			os.close(stderr_w)
			stderr_w = nil
		}

		process = os.process_start(desc) or_return
	}

	st := os.process_wait(process, timeout) or_return

	if !st.exited {
		_ = os.process_kill(process)
		st, _ = os.process_wait(process, 0)
	}
	process = {}

	if stdout != nil {
		clear(stdout)
		read_to_dynamic_array(stdout, stdout_r) or_return
	}

	if stderr != nil {
		clear(stderr)
		read_to_dynamic_array(stderr, stderr_r) or_return
	}

	if st.exit_code != 0 {
		if stderr != nil {
			s := transmute([]byte)fmt.tprintf("\n==============================\nexit code: %d\n", st.exit_code)
			append(stderr, ..s)
		}
		return .BAD_EXIT_CODE
	}

	if !st.success {
		return .CRASHED
	}

	return nil
}

rand_text :: proc(
	bits := 64,
	allocator := context.allocator,
) -> (
	string,
	runtime.Allocator_Error,
) #optional_allocator_error {
	ALPHA_DATA :: "abcdefghijklmnopqrstuvwxyz234567"

	@(static, rodata)
	ALPHA := ALPHA_DATA
	ALPHA_SIZE :: len(ALPHA_DATA)

	ENTROPY_BITS_PER_CHAR :: intrinsics.constant_log2(ALPHA_SIZE)

	#assert(ENTROPY_BITS_PER_CHAR > 0)

	size := max((bits + ENTROPY_BITS_PER_CHAR - 1) / ENTROPY_BITS_PER_CHAR, 1)

	buf := make([]byte, size, allocator)
	crypto.rand_bytes(buf)

	for &b in buf {
		b = ALPHA[b % len(ALPHA_DATA)]
	}

	return string(buf), nil
}

escape_multiline :: proc(sb: ^strings.Builder, d: []byte, prefix := "\t| ", reset := true) {
	if reset {
		strings.builder_reset(sb)
	}
	s := string(d)
	for line in strings.split_lines_iterator(&s) {
		fmt.sbprintf(sb, "%s%s\n", prefix, strings.trim_right_space(line))
	}
}

file_sha256 :: proc(fname: string) -> (res: [sha2.DIGEST_SIZE_256]byte, err: os.Error) {
	SIZE :: 4 << 10

	f := os.open(fname) or_return
	defer os.close(f)

	buf := make([]byte, SIZE)

	ctx: sha2.Context_256
	sha2.init_256(&ctx)

	for {
		n, e := os.read(f, buf)
		sha2.update(&ctx, buf[:n])

		if err == .EOF {
			break
		} else if err != nil {
			sha2.final(&ctx, res[:])
			return res, err
		}
	}

	sha2.final(&ctx, res[:])
	os.close(f) or_return

	return res, nil
}

sha256 :: proc(b: []byte) -> (res: [sha2.DIGEST_SIZE_256]byte) {
	ctx: sha2.Context_256
	sha2.init_256(&ctx)
	sha2.update(&ctx, b)
	sha2.final(&ctx, res[:])
	return res
}

TestLoggerData :: struct {
	underlying: log.Logger,
	id:         string,
}

test_logger_proc :: proc(
	data: rawptr,
	level: log.Level,
	text: string,
	options: log.Options,
	location := #caller_location,
) {
	data := (^TestLoggerData)(data)

	// dispatch to console
	if level >= data.underlying.lowest_level && data.underlying.procedure != nil {
		runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
		s := fmt.tprintf("<%s> %s", data.id, text)
		data.underlying.procedure(data.underlying.data, level, s, options, location)
	}
}

make_test_logger :: proc(
	ident: string,
	underlying := context.logger,
	alloc := context.allocator,
) -> (
	res: log.Logger,
	err: runtime.Allocator_Error,
) #optional_allocator_error {
	underlying := underlying
	id: string
	if underlying.procedure == test_logger_proc {
		prev_data := (^TestLoggerData)(underlying.data)
		prev := prev_data.id
		buf := make([]byte, len(prev) + len(ident) + 1, allocator = alloc) or_return
		id = fmt.bprintf(buf, "%s/%s", prev, ident)
		underlying = prev_data.underlying
	} else {
		id = strings.clone(ident, alloc) or_return
	}
	defer if err != nil {
		delete(id, alloc)
	}

	data := new_clone(TestLoggerData{underlying = underlying, id = id}, alloc) or_return
	return {
			data = data,
			procedure = test_logger_proc,
			lowest_level = underlying.lowest_level,
			options = underlying.options,
		},
		nil
}

TaskCounter :: struct {
	cond: sync.Cond,
	mu:   sync.Mutex,
	num:  int,
}

task_counter_task_started :: proc(tc: ^TaskCounter, loc := #caller_location) {
	sync.guard(&tc.mu)
	assert(tc.num >= 0, "cannot start task in closed task coutner", loc = loc)
	tc.num += 1
}

task_counter_task_finished :: proc(tc: ^TaskCounter, loc := #caller_location) {
	should_signal: bool

	{sync.guard(&tc.mu)

		assert(tc.num >= 0, "cannot finish task in closed task counter", loc = loc)
		assert(tc.num != 0, "cannot finish unstarted task", loc = loc)

		tc.num -= 1
		should_signal = tc.num == 0
	}

	if should_signal {
		sync.cond_broadcast(&tc.cond)
	}
}

task_counter_wait_all_tasks :: proc(tc: ^TaskCounter) {
	sync.guard(&tc.mu)

	for tc.num > 0 {
		sync.wait(&tc.cond, &tc.mu)
	}

	tc.num = -1
}

TestSuiteRunner :: struct {
	name:              string,
	path:              string,
	compiler_bin:      string,
	// global_arena lives for the duration of the test suite and is freed after.
	global_arena:      mem.Allocator,
	suite:             Suite,
	pool:              thread.Pool,
	logger:            log.Logger,
	outstanding_tasks: TaskCounter,
	failed:            bool,
}

run_test_suite :: proc(path: string) -> (ok: bool) {
	cut_last_suffix :: proc(s: string, b: byte) -> string {
		idx := strings.index_byte(s, b)
		if idx == -1 {
			return s
		}
		return s[:idx]

	}

	name := cut_last_suffix(filepath.base(path), '.')

	if !should_run_test(name) {
		return true
	}

	defer if !ok {
		register_test_failure(name)
	}

	global_arena: vmem.Arena
	if err := vmem.arena_init_growing(&global_arena); err != nil {
		return false
	}
	defer vmem.arena_destroy(&global_arena)

	global_guarded_arena: mem.Mutex_Allocator
	mem.mutex_allocator_init(&global_guarded_arena, vmem.arena_allocator(&global_arena))

	global_arena_alloc := mem.mutex_allocator(&global_guarded_arena)
	context.logger = make_test_logger(name, alloc = global_arena_alloc)

	r := new_clone(
		TestSuiteRunner {
			name = name,
			path = filepath.dir(path),
			global_arena = global_arena_alloc,
			compiler_bin = CONFIG.compiler,
			logger = context.logger,
		},
		global_arena_alloc,
	)

	logger: log.Logger

	test_bytes, read_err := os.read_entire_file(path, context.allocator)
	if read_err != nil {
		log.errorf("failed to read test suite: %v", read_err)
		return
	}

	{
		orig := test_bytes
		test_bytes = bytes.clone(orig, r.global_arena)
		delete(orig)
	}

	parsed_suite_buf := make([]byte, len(test_bytes))
	defer delete(parsed_suite_buf)

	suite, parse_err := parse_suite(string(test_bytes), allocator_result = r.global_arena)
	if parse_err != nil {
		log.errorf("failed to parse test suite: %v", parse_err)
		return
	}

	if len(suite) == 0 {
		log.errorf("empty test suite")
		return
	}
	r.suite = suite

	total := 0
	for test in suite {
		total += max(len(test.cases), 1)
	}

	thread.pool_init(&r.pool, runtime.heap_allocator(), int(CONFIG.threads))
	defer thread.pool_destroy(&r.pool)

	thread.pool_start(&r.pool)

	for _, idx in suite {
		task_counter_task_started(&r.outstanding_tasks)
		thread.pool_add_task(&r.pool, runtime.heap_allocator(), proc(t: thread.Task) {
				r := (^TestSuiteRunner)(t.data)
				defer task_counter_task_finished(&r.outstanding_tasks)

				test := r.suite[t.user_index]

				if setup_ok := run_test(r, r.suite[t.user_index]); !setup_ok {
					joined := strings.concatenate({r.name, "/", test.name}, allocator = context.temp_allocator)
					register_test_failure(joined)
					sync.atomic_store_explicit(&r.failed, true, .Relaxed)
				}
			}, r, idx)
	}

	task_counter_wait_all_tasks(&r.outstanding_tasks)

	thread.pool_finish(&r.pool)

	return !r.failed
}

fileref_file :: proc(
	r: ^TestSuiteRunner,
	ref: FileRef,
	allocator: mem.Allocator,
	suffix := "",
) -> (
	path: string,
	err: os.Error,
) {
	MAX_SUFFIX :: 10
	assert(len(suffix) <= MAX_SUFFIX)

	if !ref.inline {
		j := filepath.join({r.path, ref.data}, allocator = allocator) or_return
		return j, nil
	}

	hash := sha256(transmute([]byte)(ref.data))
	hex_buf: [16 + MAX_SUFFIX]byte
	sb := strings.builder_from_bytes(hex_buf[:])
	hex.encode_into_writer(strings.to_stream(&sb), hash[:8]) // 8 bytes is plenty of entropy
	strings.write_string(&sb, suffix)

	filename := filepath.join({CONFIG.temp_dir, strings.to_string(sb)}, allocator = allocator) or_return

	os.write_entire_file(filename, transmute([]byte)ref.data) or_return

	return filename, nil
}

fileref_data :: proc(r: ^TestSuiteRunner, ref: FileRef, allocator: mem.Allocator) -> (res: []byte, err: os.Error) {
	if ref.inline {
		return slice.clone(transmute([]byte)ref.data, allocator)
	}

	runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

	path := filepath.join({r.path, ref.data}, context.temp_allocator) or_return

	data := os.read_entire_file(path, runtime.heap_allocator()) or_return
	defer delete(data, runtime.heap_allocator())

	return slice.clone(data, allocator)
}

run_test :: proc(r: ^TestSuiteRunner, test: Test) -> (setup_ok: bool) {
	context.logger = make_test_logger(test.name, underlying = r.logger, alloc = r.global_arena)

	if fullname := strings.join({r.name, test.name}, "/", context.temp_allocator); !should_run_test(fullname) {
		return true
	}

	log.debugf("running test; cases=%d flags=%v", len(test.cases), test.flags)

	defer free_all(context.temp_allocator)

	if test.source == {} {
		log.errorf("missing source")
		return
	}

	if .COMPFAIL in test.flags {
		if test.judge != {} {
			log.error("judge and COMPFAIL flag are mutually exclusive")
			return
		}

		if len(test.cases) > 0 {
			log.error("COMPFAIL test cannot have test cases")
			return
		}

		if .WSTOKENS in test.flags {
			log.error("COMPFAIL and WSTOKENS flgs are mutually exclusive")
			return
		}
	}

	judge_path: string
	if test.judge != {} {
		judge_name := fmt.tprintf("judge.%s.bin", rand_text(allocator = context.temp_allocator))
		p, allocerr := filepath.join({CONFIG.temp_dir, judge_name}, allocator = r.global_arena)
		assert(allocerr == nil)

		judge_path = p

		src, err := fileref_file(r, test.judge, context.temp_allocator, suffix = ".odin")
		if err != nil {
			log.errorf("get judge file: %v", err)
			return
		}

		output: [dynamic]byte
		defer delete(output)

		args: []string

		if CONFIG.testlib == "" {
			args = {"build", "-file", fmt.tprintf("-out:%s", judge_path), src}
		} else {
			args = {
				"build",
				"-file",
				fmt.tprintf("-out:%s", judge_path),
				fmt.tprintf("-collection:testlib=%s", CONFIG.testlib),
				src,
			}
		}

		// Hopefully odin is in path.
		comp_err := process_run("odin", args, stdout = &output, stderr = &output, timeout = 10 * time.Second)

		if len(output) > 0 {
			sb: strings.Builder
			defer strings.builder_destroy(&sb)
			escape_multiline(&sb, output[:])
			log.debugf("Judge compilation output:\n%s", strings.to_string(sb))
		}

		if comp_err != nil {
			log.errorf("Judge compilation error: %v", comp_err)
			return
		}
	}

	user_bin_path: string

	{ 	// Compile user code.
		out_name := fmt.tprintf("user.%s.bin", rand_text(allocator = context.temp_allocator))
		p, alocerr := filepath.join({CONFIG.temp_dir, out_name}, allocator = r.global_arena)
		assert(alocerr == nil)

		user_bin_path = p

		src, err := fileref_file(r, test.source, r.global_arena, ".b")
		if err != nil {
			log.errorf("get user source file: %v", err)
			return
		}

		output: [dynamic]byte
		defer delete(output)

		comp_err := process_run(
			r.compiler_bin,
			{fmt.tprintf("-inp:%s", src), fmt.tprintf("-out:%s", user_bin_path)},
			stdout = &output,
			stderr = &output,
		)

		if len(output) > 0 {
			sb: strings.Builder
			defer strings.builder_destroy(&sb)
			escape_multiline(&sb, output[:])
			log.debugf("Compilation stdout:\n%s", strings.to_string(sb))
		}

		if comp_err != nil && .COMPFAIL not_in test.flags {
			log.errorf("compilation failed: %v", comp_err)
			return
		}

		if .COMPFAIL in test.flags {
			if comp_err != .BAD_EXIT_CODE {
				log.errorf("expected compilation to gracefuly fail, instead err = %v", err)
			}
			return comp_err == .BAD_EXIT_CODE
		}
	}

	for tc, idx in test.cases {
		ctx := new_clone(
			TestCaseExecContext {
				runner = r,
				test = test,
				judge_path = judge_path,
				bin_path = user_bin_path,
				test_logger = context.logger,
			},
			allocator = r.global_arena,
		)

		task_counter_task_started(&r.outstanding_tasks)
		thread.pool_add_task(&r.pool, runtime.heap_allocator(), proc(t: thread.Task) {
				ctx := (^TestCaseExecContext)(t.data)
				defer task_counter_task_finished(&ctx.outstanding_tasks)

				testcase := ctx.test.cases[t.user_index]
				if ok := run_test_case(ctx, testcase); !ok {
					joined := strings.concatenate(
						{ctx.runner.name, "/", ctx.test.name, "/", testcase.name},
						allocator = context.temp_allocator,
					)
					register_test_failure(joined)
				}
			}, ctx, idx)
	}

	return true
}

TestCaseExecContext :: struct {
	using runner: ^TestSuiteRunner,
	test:         Test,
	judge_path:   string,
	bin_path:     string,
	test_logger:  log.Logger,
}

fileref_id :: proc(r: FileRef) -> string {
	if r.inline {
		return fmt.tprintf("inline, %d bytes", len(r.data))
	} else {
		return fmt.tprintf("file, %s", r.data)
	}
}

// ws_tokens_normalize normalized whitespace separated tokens into a stream of single space separated tokens.
// It does not allocate. b is modified in-place.
ws_tokens_normalize :: proc(b: ^[]byte) {
	s := string(b^)
	n := 0

	for word in strings.fields_iterator(&s) {
		if n > 0 {
			b[n] = ' '; n += 1
		}
		n += copy(b[n:], word)
	}

	b^ = b[:n]
}

_destroy_diff :: proc(s: string, ok: bool) {
	if ok {
		delete(s)
	}
}

@(deferred_out = _destroy_diff)
render_diff :: proc(got, want: []byte) -> (res: string, ok: bool) #optional_ok {
	runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

	d, err := diff.diff_text(string(got), string(want), context.allocator, context.temp_allocator)
	if err != nil {
		return "<allocation failed>", false
	}
	defer diff.text_diff_destroy(d, context.allocator)

	n := diff.emphasis_scratch_size(d, .Words)
	scratch := make([]byte, n, context.temp_allocator)

	res, err = diff.unified(
		d,
		context.allocator,
		a_name = "got",
		b_name = "want",
		style = diff.STYLE_ANSI,
		emphasis = .Words,
		scratch = scratch,
	)
	if err != nil {
		return "<allocation failed>", false
	}

	return res, true
}

run_test_case :: proc(ctx: ^TestCaseExecContext, tc: TestCase) -> (test_success: bool) {
	defer free_all(context.temp_allocator)
	context.logger = make_test_logger(tc.name, underlying = ctx.test_logger, alloc = ctx.global_arena)

	if fullname := strings.join({ctx.name, ctx.test.name, tc.name}, "/", context.temp_allocator);
	   !should_run_test(fullname) {
		return true
	}

	log.debugf("running test case; judge=%v stdin=%v stdout=%v", ctx.judge_path != "", tc.stdin != {}, tc.stdout != {})

	sb: strings.Builder
	defer strings.builder_destroy(&sb)

	stderr_buf: [dynamic]byte
	defer delete(stderr_buf)

	report_stderr :: proc(what: string, buf: []byte, sb: ^strings.Builder, loc := #caller_location) {
		if len(buf) == 0 {
			return
		}

		escape_multiline(sb, buf)
		log.debugf("%s stderr:\n%s", what, strings.to_string(sb^), location = loc)
	}

	want_stdout: []byte
	want_stdout_set: bool

	stdin_path: string

	if tc.stdin != {} {
		err: os.Error
		stdin_path, err = fileref_file(ctx, tc.stdin, context.temp_allocator, ".stdin")
		if err != nil {
			log.errorf("prepere stdin filepath: %v", err)
			return
		}
	}

	if tc.stdout != {} {
		log.debugf("stdout: %s", fileref_id(tc.stdout))
		err: os.Error
		want_stdout, err = fileref_data(ctx, tc.stdout, context.temp_allocator)
		if err != nil {
			log.errorf("read stdout data: %v", err)
			return
		}

		if .WSTOKENS in ctx.test.flags {
			ws_tokens_normalize(&want_stdout)
		}
		want_stdout_set = true
	}

	run_judge: if ctx.judge_path != "" {
		stdout: [dynamic]byte
		defer delete(stdout)

		err := process_run(ctx.judge_path, args = tc.args, stdin = stdin_path, stdout = &stdout, stderr = &stderr_buf)
		report_stderr("judge", stderr_buf[:], &sb)

		if err != nil {
			log.errorf("run judge: %v", err)
			return
		}

		temp_buf := stdout[:]

		if .WSTOKENS in ctx.test.flags {
			ws_tokens_normalize(&temp_buf)
		}

		if want_stdout_set {
			eq := bytes.equal(want_stdout, temp_buf)
			if !eq {
				log.errorf("judge output does not match stdout:\n%s", render_diff(temp_buf, want_stdout))
				return
			}

			break run_judge
		}

		want_stdout = slice.clone(temp_buf, context.temp_allocator)
		want_stdout_set = true
	}

	stdout_buf: [dynamic]byte
	defer delete(stdout_buf)

	err := process_run(ctx.bin_path, args = tc.args, stdin = stdin_path, stdout = &stdout_buf, stderr = &stderr_buf)
	report_stderr("binary", stderr_buf[:], &sb)

	if err != nil {
		log.errorf("run binary: %v", err)
		return
	}

	if want_stdout_set {
		stdout := stdout_buf[:]
		if .WSTOKENS in ctx.test.flags {
			ws_tokens_normalize(&stdout)
		}

		if !bytes.equal(stdout, want_stdout) {
			log.errorf("binary output does not match expected output:\n%s", render_diff(stdout, want_stdout))
			return
		}
	}

	log.info("ok")
	return true
}
