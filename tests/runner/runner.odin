package runner

import "base:intrinsics"
import "base:runtime"
import "core:crypto"
import "core:crypto/sha2"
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
import "core:thread"
import "core:time"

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

process_run :: proc(
	desc: os.Process_Desc,
	stdin: string = "",
	stdout: ^[dynamic]byte = nil,
	stderr: ^[dynamic]byte = nil,
	timeout := time.Second,
) -> os.Error {
	@(static) mu: sync.Mutex

	process: os.Process
	stdout_r, stdout_w, stderr_r, stderr_w, stdin_f: ^os.File
	defer {
		// in case of early return
		_ = os.process_kill(process)
		os.close(stdout_w)
		os.close(stderr_w)
		os.close(stdout_r)
		os.close(stderr_r)
		os.close(stdin_f)
	}

	desc := desc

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

	buf: [1 << 10]byte = ---

	if stdout != nil {
		for {
			n, err := os.read(stdout_r, buf[:])
			append(stdout, ..buf[:n])
			if err == .EOF || err == .Broken_Pipe {
				break
			} else if err != nil {
				return err
			}
		}
	}

	if stderr != nil {
		for {
			n, err := os.read(stderr_r, buf[:])
			append(stderr, ..buf[:n])
			if err == .EOF || err == .Broken_Pipe {
				break
			} else if err != nil {
				return err
			}
		}
	}

	if !st.success {
		return ExecFailure
	}

}

rand_text :: proc(
	bits := 128,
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

@(rodata)
NO_ENV := []string{"NOENV=1"}

// run_test :: proc(testdir, tempdir, compiler_path: string) -> Error {
//
// 	arena: vmem.Arena
// 	vmem.arena_init_growing(&arena) or_return
// 	defer vmem.arena_destroy(&arena)
// 	context.temp_allocator = vmem.arena_allocator(&arena)
//
// 	sb: strings.Builder
// 	defer strings.builder_destroy(&sb)
//
// 	submission_bin: string
//
// 	{ 	// Compile source
// 		source_path := filepath.join({testdir, "source.b"}, context.temp_allocator) or_return
// 		submission_bin = filepath.join({tempdir, "sumbission.bin"}, context.temp_allocator) or_return
//
// 		log.infof("compiling user code...")
// 		st, stdout, stderr, err := os.process_exec(
// 			{
// 				env = NO_ENV,
// 				command = {
// 					compiler_path,
// 					"-nocolor",
// 					fmt.tprintf("-inp:%s", source_path),
// 					fmt.tprintf("-out:%s", submission_bin),
// 				},
// 			},
// 			context.allocator,
// 		)
// 		if err != nil {
// 			log.errorf("user code compilation failed (exit code %d)", st.exit_code)
// 			return SubmissionCompilationFailed{stdout = stdout, stderr = stderr, err = err, state = st}
// 		}
//
// 		if len(stdout) > 0 {
// 			escape_multiline(&sb, stdout)
// 			log.debugf("compiler stdout:\n%s", strings.to_string(sb))
// 		}
//
// 		if len(stderr) > 0 {
// 			escape_multiline(&sb, stderr)
// 			log.debugf("compiler stderr:\n%s", strings.to_string(sb))
// 		}
//
// 		delete(stdout)
// 		delete(stderr)
//
// 		log.infof("user code compilation - ok")
// 	}
//
// 	judge_bin: string
//
// 	{ 	// Compile judge
// 		source_path := filepath.join({testdir, "judge.odin"}, context.temp_allocator) or_return
// 		judge_bin = filepath.join({tempdir, "judge.bin"}, context.temp_allocator) or_return
//
// 		log.infof("compiling judge...")
// 		st, stdout, stderr, err := os.process_exec(
// 			{
// 				env = NO_ENV,
// 				command = {
// 					"odin",
// 					"build",
// 					"-sanitize:address",
// 					"-file",
// 					fmt.tprintf("-out:%s", judge_bin),
// 					source_path,
// 				},
// 			},
// 			context.allocator,
// 		)
// 		if err != nil {
// 			log.errorf("judge compilation failed (exit code %d)", st.exit_code)
// 			return JudgeCompilationFailed{stdout = stdout, stderr = stderr, err = err, state = st}
// 		}
//
// 		if len(stdout) > 0 {
// 			escape_multiline(&sb, stdout)
// 			log.debugf("judge compiler stdout:\n%s", strings.to_string(sb))
// 		}
//
// 		if len(stderr) > 0 {
// 			escape_multiline(&sb, stderr)
// 			log.debugf("judge compiler stderr:\n%s", strings.to_string(sb))
// 		}
//
// 		delete(stdout)
// 		delete(stderr)
//
// 		log.infof("judge compilation - ok")
//
// 	}
// }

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

CONFIG: struct {
	temp_dir:   string,
	keep_cache: bool,
	keep_logs:  bool,
	threads:    uint,
}

main :: proc() {
	flags.parse_or_exit(&CONFIG, os.args)

	console_logger := log.create_console_logger(ident = "tester")

	if CONFIG.cache == "" {
		tmpdir, err := os.temp_dir(context.temp_allocator)
		if err != nil {
			log.panicf("get temp dir: %v", err)
		}

	}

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

AtomicArray :: struct {
	data: []string,
	size: int,
}

atomic_write :: proc(a: ^AtomicArray, s: string) {
	idx := sync.atomic_add_explicit(&a.size, 1, .Relaxed) - 1
	a.data[idx] = s
}

TestSuiteRunner :: struct {
	name:         string,
	path:         string,
	compiler_bin: string, // TODO fill
	// global_arena lives for the duration of the test suite and is freed after.
	global_arena: mem.Allocator,
	suite:        Suite,
	pool:         thread.Pool,
	failures:     AtomicArray,
}

run_test_suite :: proc(path: string) -> (ok: bool) {
	name := filepath.base(path)

	global_arena: vmem.Arena
	if err := vmem.arena_init_growing(&global_arena); err != nil {
		return false
	}
	defer vmem.arena_destroy(&global_arena)

	global_guarded_arena: mem.Mutex_Allocator
	mem.mutex_allocator_init(&global_guarded_arena, vmem.arena_allocator(&global_arena))

	r := TestSuiteRunner {
		name         = name,
		path         = path,
		global_arena = mem.mutex_allocator(&global_guarded_arena),
	}

	logger: log.Logger

	context.logger = make_test_logger(name, alloc = r.global_arena)

	test_bytes, read_err := os.read_entire_file(path, context.allocator)
	if read_err != nil {
		log.errorf("failed to read test suite: %v", read_err)
		return
	}

	parsed_suite_buf := make([]byte, len(test_bytes))
	defer delete(parsed_suite_buf)

	suite, parse_err := parse_suite(string(test_bytes), allocator_result = r.global_arena)
	if parse_err != nil {
		log.errorf("failed to parse test suite: %v", parse_err)
		return
	}

	total := 0
	for test in suite {
		total += max(len(test.cases), 1)
	}

	r.failures.data = make([]string, total, allocator = r.global_arena)

	thread.pool_init(&r.pool, runtime.heap_allocator(), int(CONFIG.threads))
	defer thread.pool_destroy(&r.pool)

	for _, idx in suite {
		thread.pool_add_task(&r.pool, runtime.heap_allocator(), proc(t: thread.Task) {
				r := (^TestSuiteRunner)(t.data)
				test := r.suite[t.user_index]

				if setup_ok := run_test(r, r.suite[t.user_index]); !setup_ok {
					joined := strings.concatenate({r.name, "/", test.name}, allocator = r.global_arena)
					atomic_write(&r.failures, joined)
				}

			}, &r, idx)
	}

	thread.pool_finish(&r.pool)

	failures := r.failures.data[:r.failures.size]
	slice.sort(failures)

	return len(failures) == 0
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
	hex_buf: [len(hash) * 2 + MAX_SUFFIX]byte
	sb := strings.builder_from_bytes(hex_buf[:])
	hex.encode_into_writer(strings.to_stream(&sb), hash[:])
	strings.write_string(&sb, suffix)

	filename := filepath.join({CONFIG.temp_dir, strings.to_string(sb)}, allocator = allocator) or_return

	os.write_entire_file(filename, transmute([]byte)ref.data) or_return

	return filename, nil
}

run_test :: proc(r: ^TestSuiteRunner, test: Test) -> (setup_ok: bool) {
	context.logger = make_test_logger(test.name, alloc = r.global_arena)

	defer free_all(context.temp_allocator)

	if test.source == {} {
		log.errorf("missing source")
		return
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

		state, stdout, stderr, compile_err := os.process_exec(
			{
				env     = NO_ENV,

				// Hopefully odin is in path.
				command = {"odin", "build", "-file", fmt.tprintf("-out:%s", judge_path), src},
			},
			context.allocator,
		)

		log.debugf("Judge compilation stats: %+v", state)

		sb: strings.Builder
		defer strings.builder_destroy(&sb)

		if len(stdout) > 0 {
			escape_multiline(&sb, stdout)
			log.info("Judge compilation stdout:\n%s", strings.to_string(sb))
		}
		delete(stdout)

		if len(stderr) > 0 {
			escape_multiline(&sb, stderr)
			log.info("Judge compilation stderr:\n%s", strings.to_string(sb))
		}
		delete(stderr)

		if compile_err != nil {
			log.errorf("judge compilation failed: %v, exit code %v", compile_err, state.exit_code)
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

		state, stdout, stderr, compile_err := os.process_exec(
			{
				env = NO_ENV,
				command = {r.compiler_bin, fmt.tprintf("-inp:%s", src), fmt.tprintf("-out:%s", user_bin_path)},
			},
			context.allocator,
		)

		log.debugf("Compilation stats: %+v", state)

		sb: strings.Builder
		defer strings.builder_destroy(&sb)

		if len(stdout) > 0 {
			escape_multiline(&sb, stdout)
			log.info("Judge compilation stdout:\n%s", strings.to_string(sb))
		}
		delete(stdout)

		if len(stderr) > 0 {
			escape_multiline(&sb, stderr)
			log.info("Judge compilation stderr:\n%s", strings.to_string(sb))
		}
		delete(stderr)

		if compile_err != nil {
			log.errorf("compilation failed: %v, exit code %v", compile_err, state.exit_code)
			return
		}
	}

	for tc, idx in test.cases {

		ctx := new_clone(
			TestCaseExecContext{runner = r, test = test, judge_path = judge_path, bin_path = user_bin_path},
			allocator = r.global_arena,
		)

		thread.pool_add_task(&r.pool, runtime.heap_allocator(), proc(t: thread.Task) {
				ctx := (^TestCaseExecContext)(t.data)
				testcase := ctx.test.cases[t.user_index]
				if ok := run_test_case(ctx, testcase); !ok {
					joined := strings.concatenate(
						{ctx.runner.name, "/", ctx.test.name, "/", testcase.name},
						allocator = ctx.global_arena,
					)
					atomic_write(&ctx.failures, joined)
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
}

run_test_case :: proc(ctx: ^TestCaseExecContext, tc: TestCase) -> (ok: bool) {
	defer free_all(context.temp_allocator)

	desc := os.Process_Desc {
		env     = NO_ENV,
		command = make([]string, len(tc.args) + 1, context.temp_allocator),
		stdin   = nil, // may be set later
		// TODO capture output
	}

	defer if desc.stdin != nil {
		os.close(desc.stdin)
	}

	desc.command[0] = ctx.bin_path
	copy(desc.command[1:], tc.args)

	if tc.stdin != {} {
		name, ref_err := fileref_file(ctx, tc.stdin, context.temp_allocator, suffix = ".stdin")

		if ref_err != nil {
			log.errorf("get stdin data: %v", ref_err)
			return
		}

		f, open_err := os.open(name)
		if open_err != nil {
			log.errorf("open input file: %v", open_err)
			return
		}

		desc.stdin = f
	}

	p, start_err := os.process_start(desc)
	if start_err != nil {
		log.errorf("failed to start binary: %v", start_err)
		return
	}

	return true
}

// run_with_input executes binary, passing in the stdin_file and capturing std out.
run_with_input :: proc(
	ctx: ^TestCaseExecContext,
	binary, stdin_file: string,
	timeout := time.Second,
	allocator := context.allocator,
) -> (
	stdout: []byte,
	err: os.Error,
) {

	inp := os.open(stdin_file) or_return
	defer os.close(inp)

	stdout_r, stdout_w := os.pipe() or_return
	defer os.close(stdout_r)

	desc := os.Process_Desc {
		command = {binary},
		stdin   = inp,
		env     = NO_ENV,
		stdout  = stdout_w,
	}

	p: os.Process
	if sync.guard(&ctx.subprocess_mu) {
		p = os.process_start(desc) or_return
	}
	defer _ = os.process_kill(p)

	st: os.Process_State
	st = os.process_wait(p, timeout) or_return
	assert(st.exited)

	if !st.success {
		// return nil, .Env_Var_Not_Found
	}

}
