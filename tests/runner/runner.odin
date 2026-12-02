package runner

import "base:intrinsics"
import "base:runtime"
import "core:bytes"
import "core:crypto"
import "core:crypto/sha2"
import "core:flags"
import "core:fmt"
import "core:io"
import "core:log"
import "core:mem"
import vmem "core:mem/virtual"
import "core:os"
import "core:path/filepath"
import "core:strings"
import "core:thread"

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

run_test :: proc(testdir, tempdir, compiler_path: string) -> Error {
	@(static, rodata)
	NO_ENV := []string{"NOENV=1"}

	arena: vmem.Arena
	vmem.arena_init_growing(&arena) or_return
	defer vmem.arena_destroy(&arena)
	context.temp_allocator = vmem.arena_allocator(&arena)

	sb: strings.Builder
	defer strings.builder_destroy(&sb)

	submission_bin: string

	{ 	// Compile source
		source_path := filepath.join({testdir, "source.b"}, context.temp_allocator) or_return
		submission_bin = filepath.join({tempdir, "sumbission.bin"}, context.temp_allocator) or_return

		log.infof("compiling user code...")
		st, stdout, stderr, err := os.process_exec(
			{
				env = NO_ENV,
				command = {
					compiler_path,
					"-nocolor",
					fmt.tprintf("-inp:%s", source_path),
					fmt.tprintf("-out:%s", submission_bin),
				},
			},
			context.allocator,
		)
		if err != nil {
			log.errorf("user code compilation failed (exit code %d)", st.exit_code)
			return SubmissionCompilationFailed{stdout = stdout, stderr = stderr, err = err, state = st}
		}

		if len(stdout) > 0 {
			escape_multiline(&sb, stdout)
			log.debugf("compiler stdout:\n%s", strings.to_string(sb))
		}

		if len(stderr) > 0 {
			escape_multiline(&sb, stderr)
			log.debugf("compiler stderr:\n%s", strings.to_string(sb))
		}

		delete(stdout)
		delete(stderr)

		log.infof("user code compilation - ok")
	}

	judge_bin: string

	{ 	// Compile judge
		source_path := filepath.join({testdir, "judge.odin"}, context.temp_allocator) or_return
		judge_bin = filepath.join({tempdir, "judge.bin"}, context.temp_allocator) or_return

		log.infof("compiling judge...")
		st, stdout, stderr, err := os.process_exec(
			{
				env = NO_ENV,
				command = {
					"odin",
					"build",
					"-sanitize:address",
					"-file",
					fmt.tprintf("-out:%s", judge_bin),
					source_path,
				},
			},
			context.allocator,
		)
		if err != nil {
			log.errorf("judge compilation failed (exit code %d)", st.exit_code)
			return JudgeCompilationFailed{stdout = stdout, stderr = stderr, err = err, state = st}
		}

		if len(stdout) > 0 {
			escape_multiline(&sb, stdout)
			log.debugf("judge compiler stdout:\n%s", strings.to_string(sb))
		}

		if len(stderr) > 0 {
			escape_multiline(&sb, stderr)
			log.debugf("judge compiler stderr:\n%s", strings.to_string(sb))
		}

		delete(stdout)
		delete(stderr)

		log.infof("judge compilation - ok")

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

do_sha256 :: proc(s: ..[]byte) -> (res: [sha2.DIGEST_SIZE_256]byte) {
	ctx: sha2.Context_256
	sha2.init_256(&ctx)

	slen := transmute([8]byte)i64le(len(s))
	sha2.update(&ctx, slen[:])

	for v, idx in s {
		b := transmute([8]byte)i64le(idx)
		sha2.update(&ctx, b[:])
		sha2.update(&ctx, v)
	}

	sha2.final(&ctx, res[:])

	return res
}

CONFIG: struct {
	cache:      string,
	keep_cache: bool,
	keep_logs:  bool,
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
	using runner: ^TestSuiteRunner,
	id:           string,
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
	if level >= data.console_logger.lowest_level && data.console_logger.procedure != nil {
		runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
		s := fmt.tprintf("<%s> %s", data.id, text)
		data.console_logger.procedure(data.console_logger.data, level, s, options, location)
	}

	buf := data.logs[data.id]

	start_size := len(buf)
	resize(buf, buf, 123)

	// do_level_header(options, &buf, level)
	//
	// when time.IS_SUPPORTED {
	// 	do_time_header(options, &buf, time.now())
	// }
	//
	// do_location_header(options, &buf, location)
	//
	// if .Thread_Id in options {
	// 	fmt.sbprintf(&buf, "[{}] ", os.get_current_thread_id())
	// }
	//
	// if ident != "" {
	// 	fmt.sbprintf(&buf, "[%s] ", ident)
	// }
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

	data := new_clone(TestLoggerData{underlying = underlying, id = id, alloc = alloc}, alloc) or_return
	return {
			data = data,
			procedure = test_logger_proc,
			lowest_level = underlying.lowest_level,
			options = underlying.options,
		},
		nil
}

destroy_test_logger :: proc(logger := context.logger) -> runtime.Allocator_Error {
	if logger.procedure != test_logger_proc {
		return nil
	}

	data := (^TestLoggerData)(logger.data)

	delete(data.id, data.alloc) or_return
	free(data, data.alloc) or_return

	return nil
}

TestSuiteRunner :: struct {
	// global_arena lives for the duration of the test suite and is freed after.
	global_arena:   mem.Allocator,
	console_logger: log.Logger,
	logs:           map[string]^[dynamic]byte,
	pool:           thread.Pool,
}

magic_test_logger :: proc(r: ^TestSuiteRunner, ident: string) -> runtime.Logger {
	res, err := make_test_logger(ident, alloc = r.global_arena)
	fmt.ensuref(err == nil, "failed to allocate test logger: %v", err)
	return res
}

run_test_suite :: proc(path: string) {
	name := filepath.base(path)

	logger: log.Logger

	magic_test_logger(name)
	context.logger = logger

	test_bytes, read_err := os.read_entire_file(path, context.allocator)
	if read_err != nil {
		log.errorf("failed to read test suite: %v", read_err)
		return
	}

	parsed_suite_buf := make([]byte, len(test_bytes))
	defer delete(parsed_suite_buf)
	parsed_arena: mem.Arena
	mem.arena_init(&parsed_arena, parsed_suite_buf)

	suite, parse_err := parse_suite(string(test_bytes), mem.arena_allocator(&parsed_arena))
	if parse_err != nil {
		log.errorf("failed to parse test suite: %v", parse_err)
		return
	}

	for test in suite {
		thread.pool_add_task(p, runtime.heap_allocator(), nil, nil)
	}
}

run_test :: proc(p: ^thread.Pool, test: Test) {

}
