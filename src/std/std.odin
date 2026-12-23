package std

import "base:intrinsics"
import "base:runtime"

import "datetime"
import "lib"
import "linux"

EOF :: lib.EOF

// Standard library functions.

// > c = char(string, i);
// > The i-th character of the string is returned.
//
// Returned character is sign extended from a signed byte.
@(export)
char :: proc "c" (data: lib.Pointer([^]byte), i: i64) -> i64 {
	data := lib.get(data)
	assert_contextless(data != nil, #procedure + ": null pointer dereference")
	assert_contextless(i >= 0, #procedure + ": negative index")
	return i64(i8(data[i]))
}

// > lchar(string, i, char);
// > The character char is stored in the i-th character of the string.
@(export)
lchar :: proc "c" (data: lib.Pointer([^]byte), i: i64, c: i64) {
	data := lib.get(data)
	assert_contextless(data != nil, #procedure + ": null pointer")
	assert_contextless(i >= 0, #procedure + ": negative index")
	data[i] = byte(i8(c))
}

// > char = getchar();
// > The next character form the standard input file is returned. The character `*e' is returned for an end-of-file.
@(export)
getchar :: proc "c" () -> i64 {
	context = runtime.default_context()
	return i64(getchar_internal() or_else EOF)
}

// > putchar(char);
// > The character char is written on the standard output file.
@(export)
putchar :: proc "c" (c: i64) {
	b := u8(i8(c))
	linux.write(linux.STDOUT_FILENO, {b})
}

// > printn(number, base);
// > See section 9.1 below.
//
// Prints number num in base base to standard output.
// Base must be between 2 and 36 (inclusive).
@(export)
printn :: proc "c" (num, base: i64) {
	context = runtime.default_context()

	assert(2 <= base && base <= 36, #procedure + ": invalid base")

	buf: [MAX_NUM_BYTES]u8
	s := write_i64(buf[:], num, int(base))

	print_string(s)
}

// > printf(format, argl, ...);
// > See section 9.3 below.
//
// Supported formats (formatting argument x):
// - %d - decimal integer, same as printn(x, 10);
// - %o - octal integer, same as printn(x, 8);
// - %c - a single character, same as putchar(x);
// - %s - a string pointer, same as write(x, 1, <len of x>);
// - any other %X pair is printed verbatim.
@(export)
printf :: proc "c" (fmt: lib.String, #c_vararg args: ..i64) {
	context = runtime.default_context()

	fmt := lib.get(fmt)

	va: intrinsics.c_va_list
	intrinsics.c_va_start(&va, args)
	buf: [MAX_NUM_BYTES]u8

	for {
		idx := find_u8(fmt, '%')

		if idx == -1 {
			print_string(fmt)
			return
		}

		if idx > 0 {
			print_string(fmt[:idx])
			fmt = fmt[idx:]
		}

		if len(fmt) == 1 {
			return
		}

		s: string

		switch fmt[1] {
		case 'd':
			arg: i64 = intrinsics.c_va_arg(&va, i64)
			s = write_i64(buf[:], arg, 10)
			fmt = fmt[2:]
		case 'o':
			arg: i64 = intrinsics.c_va_arg(&va, i64)
			s = write_i64(buf[:], arg, 8)
			fmt = fmt[2:]
		case 'c':
			arg: i64 = intrinsics.c_va_arg(&va, i64)
			buf[0] = u8(i8(arg))
			s = transmute(string)(buf[:1])
			fmt = fmt[2:]
		case 's':
			arg: lib.String = intrinsics.c_va_arg(&va, lib.String)
			s = lib.get(arg)
			fmt = fmt[2:]
		case:
			s = "%"
			fmt = fmt[1:]
		}

		print_string(s)
	}
}

// > error = chdir(string);
// > The path name represented by the string becomes the current directory.
// > A negative number returned indicates an error.
@(export)
chdir :: proc "c" (path: lib.String) -> i64 {
	context = runtime.default_context()
	defer arena_reset()

	path := get_cstring(path)
	return -i64(linux.chdir(path))
}

// > error = chmod(string, mode);
// > The file specified by the string has its mode changed to the mode argument.
// > A negative number returned indicates an error. (*)
@(export)
chmod :: proc "c" (path: lib.String, mode: i64) -> i64 {
	context = runtime.default_context()
	defer arena_reset()

	path := get_cstring(path)

	err := linux.chmod(path, transmute(linux.Mode)u32(mode))
	return i64(-err)
}

// > error = chown(string, owner);
// > The file specified by the string has its owner changed to the owner argument.
// > A negative number returned indicates an error. (*)
@(export)
chown :: proc "c" (path: lib.String, owner_id: i64) -> i64 {
	context = runtime.default_context()
	defer arena_reset()

	path := get_cstring(path)

	err := linux.chown(path, linux.Uid(owner_id), linux.Gid(owner_id))
	return i64(-err)
}

// > error = close(file);
// > The open file specified by the file argument is closed. A negative number returned indicates an error. (*)
@(export)
close :: proc "c" (fd: i64) -> i64 {
	err := linux.close(linux.Fd(fd))
	return i64(-err)
}

// > file = creat(string, mode);
// > The file specified by the string is either truncated or created in the mode specified depending on its prior existence.
// > In both cases, the file is opened for writing and a file descriptor is returned.
// > A negative number returned indicates an error. (*)
@(export)
creat :: proc "c" (path: lib.String, mode: i64) -> i64 {
	context = runtime.default_context()
	defer arena_reset()

	path := get_cstring(path)

	fd, err := linux.open(path, {.CREAT, .TRUNC, .WRONLY}, transmute(linux.Mode)u32(mode))
	if err != nil {
		return i64(-err)
	}

	return i64(fd)
}

UNIX_TIME :: datetime.DateTime {
	day   = 1,
	month = 1,
	year  = 1970,
}

// > time(timev);
// > The current system time is returned in the 2-word vector timev. (*)
//
// There is no meaningful way to translate this function to 64 bit. So instead, a modernized 64-bit version is provided.
//
// Original spec mentions a 2-word vector, which was 32 bit.
// Since our words are 64 bit, we can just return a single word.
@(export)
time64 :: proc "c" () -> i64 {
	ts, _ := linux.clock_gettime(.REALTIME)
	return i64(ts.time_sec) * 60 + i64(ts.time_nsec * 60 / 1e9)
}

// > ctime(time, date);
// > The system time (60-ths of a second) represented in the two-word vector time is converted to a 16-character date in the 8-word vector date.
// > The converted date has the following format: "Mmm dd hh:mm:ss".
//
// There is no meaningful way to translate this function to 64 bit. So instead, a modernized 64-bit version is provided.
//
// Original spec mentions a 2-word vector, which was 32 bit.
// This implementation just uses first argument as the time value (no pointer), because our words are 64 bit.
//
// Date pointer is also 16 characters, but is equivalent to 2 words in this implementation.
@(export)
ctime64 :: proc "c" (t: i64, d: lib.Pointer(^[16]byte)) {
	context = runtime.default_context()

	nanos := t * 1e9 / 60
	d := lib.get(d)

	dt, err := datetime.add_delta_to_datetime(UNIX_TIME, datetime.Delta{nanos = nanos})
	if err != nil {
		write_time_error(err, d[:])
		return
	}

	@(static, rodata)
	month_name := [13][3]byte {
		"!!!",
		"Jan",
		"Feb",
		"Mar",
		"Apr",
		"May",
		"Jun",
		"Jul",
		"Aug",
		"Sep",
		"Oct",
		"Nov",
		"Dec",
	}

	digit :: #force_inline proc(#any_int i: u8) -> u8 {
		return '0' + i
	}

	// 012  3  45  6  78 9 ab c de  f
	// Mmm < > dd < > hh : mm : ss <EOF>

	(^[3]byte)(raw_data(d[0:3]))^ = month_name[dt.month]

	d[3] = ' '

	d[4] = digit(dt.day / 10)
	d[5] = digit(dt.day % 10)

	d[6] = ' '

	d[7] = digit(dt.hour / 10)
	d[8] = digit(dt.hour % 10)

	d[9] = ':'

	d[10] = digit(dt.minute / 10)
	d[11] = digit(dt.minute % 10)

	d[12] = ':'

	d[13] = digit(dt.second / 10)
	d[14] = digit(dt.second % 10)

	d[15] = EOF
}

// > exit();
// > The current process is terminated. (*)
@(export)
exit :: proc "c" () -> ! {
	linux.exit(0)
}

// > error = fstat(file, status);
// > The i-node of the open file designated by file is put in the 20-word vector status.
// > A negative number returned indicates an error. (*)
//
// Following fields are written in order to status vector:
// 0  - dev
// 1  - ino
// 2  - nlink
// 3  - mode
// 4  - uid
// 5  - gid
// 6  - rdev
// 7  - size
// 8  - blksize
// 9  - blocks
// 10 - atime seconds
// 11 - atime nanos
// 12 - mtime seconds
// 13 - mtime nanos
// 14 - ctime seconds
// 15 - ctime nanos
@(export)
fstat :: proc "c" (file: i64, status: lib.Pointer(^[16]i64)) -> i64 {
	status := lib.get(status)
	stat: linux.Stat

	if err := linux.fstat(linux.Fd(file), &stat); err != nil {
		return i64(-err)
	}

	write_file_stat(stat, status)
	return 0
}

// > error = stat(string, status);
// > The i-node of the file specified by the string is put in the 20-word vector status.
// > A negative number returned indicates an error. (*)
//
// See fstat implementation.
@(export)
stat :: proc "c" (name: lib.String, status: lib.Pointer(^[16]i64)) -> i64 {
	context = runtime.default_context()
	arena_temp_guard()

	name := get_cstring(name)

	status := lib.get(status)
	stat: linux.Stat

	if err := linux.stat(name, &stat); err != nil {
		return i64(-err)
	}

	write_file_stat(stat, status)
	return 0
}

// > id = getuid();
// > The user-ID of the current process is returned. (*)
@(export)
id :: proc "c" () -> i64 {
	return i64(linux.getuid())
}

// > error = gtty(file, ttystat);
// > The teletype modes of the open file designated by file is returned in the 3-word vector ttstat.
// > A negative number returned indicates an error. (*)
//
// Not implemented.
@(export)
gtty :: proc "c" (file: i64, ttystat: i64) -> i64 {
	unimplemented_contextless()
}

// > error = stty(file, ttystat);
// > The teletype modes of the open file designated by file is set from the 3-word vector ttystat.
// > A negative number returned indicates an error. (*)
//
// Not implemented.
@(export)
stty :: proc "c" (file: i64, ttystat: i64) -> i64 {
	unimplemented_contextless()
}

// > error = link(string1, string2);
// > The pathname specified by string2 is created such that it is a link to the existing file specified by string1.
// > A negative number returned indicates an error. (*)
@(export)
link :: proc "c" (s1, s2: lib.String) -> i64 {
	context = runtime.default_context()
	arena_temp_guard()

	s1 := get_cstring(s1)
	s2 := get_cstring(s2)

	return i64(-linux.link(s1, s2))
}

// > error = mkdir(string, mode);
// > The directory specified by the string is made to exist with the specified access mode.
// > A negative number returned indicates an error. (*)
@(export)
mkdir :: proc "c" (path: lib.String, mode: i64) -> i64 {
	context = runtime.default_context()
	arena_temp_guard()

	path := get_cstring(path)

	return i64(-linux.mkdir(path, transmute(linux.Mode)u32(mode)))
}

// > file = open(string, mode);
// > The file specified by the string is opened for reading if mode is zero, for writing if mode is not zero.
// > The open file designator is returned. A negative number returned indicates an error. (*)
@(export)
open :: proc "c" (path: lib.String, mode: i64) -> i64 {
	context = runtime.default_context()
	arena_temp_guard()

	path := get_cstring(path)

	flags: linux.Open_Flags
	if mode != 0 {
		flags += {.WRONLY}
	}

	fd, err := linux.open(path, flags)
	if err != nil {
		return i64(-err)
	}

	return i64(fd)
}

// > nread = read(file, buffer, count);
// > Count bytes are read into the vector buffer from the open file designated by file.
// > The actual number of bytes read are returned. A negative number returned indicates an error. (*)
@(export)
read :: proc "c" (file: i64, buf: lib.Pointer([^]byte), count: i64) -> i64 {
	buf := lib.get(buf)
	assert_contextless(file != 0, #procedure + ": invalid file")
	assert_contextless(buf != nil, #procedure + ": null buffer pointer")
	assert_contextless(count >= 0, #procedure + ": invalid count")

	if count == 0 {
		return 0
	}

	n, err := linux.read(linux.Fd(file), buf[:count])
	if err != nil {
		return i64(-err)
	}

	return i64(n)
}

// > nwrite = write(file, buffer, count);
// > Count bytes are written out of the vector buffer on the open file designated by file.
// > The actual number of bytes written are returned.
// > A negative number returned indicates an error. (*)
@(export)
write :: proc "c" (file: i64, buf: lib.Pointer([^]byte), count: i64) -> i64 {
	buf := lib.get(buf)
	assert_contextless(file != 0, #procedure + ": invalid file")
	assert_contextless(buf != nil, #procedure + ": null buffer pointer")
	assert_contextless(count >= 0, #procedure + ": invalid count")

	if count == 0 {
		return 0
	}

	n, err := linux.write(linux.Fd(file), buf[:count])
	if err != nil {
		return i64(-err)
	}
	return i64(n)
}

// > error = seek(file, offset, pointer);
// > The I/O pointer on the open file designated by file is set to the value of the designated pointer plus the offset.
// > A pointer of zero designates the beginning of the file.
// > A pointer of one designates the current I/O pointer.
// > A pointer of two designates the end of the file.
// > A negative number returned indicates an error. (*)
@(export)
seek :: proc "c" (file: i64, offset: i64, whence: i64) -> i64 {
	assert_contextless(0 <= whence && whence <= 2, #procedure + ": invalid whence")

	_, err := linux.lseek(linux.Fd(file), offset, linux.Seek_Whence(whence))
	if err != nil {
		return i64(-err)
	}

	return 0
}

// > error = setuid(id);
// > The user-ID of the current process is set to id. A negative number returned indicates an error. (*)
@(export)
setuid :: proc "c" (id: i64) -> i64 {
	return i64(-linux.setuid(linux.Uid(id)))
}

// > error = unlink(string);
// > The link specified by the string is removed. A negative number returned indicates an error. (*)
unlink :: proc "c" (path: lib.String) -> i64 {
	context = runtime.default_context()
	arena_temp_guard()

	path := get_cstring(path)

	return i64(-linux.unlink(path))
}

// > execl(string, arg0, arg1, ..., 0);
// > The current process is replaced by the execution of the file specified by string.
// > The arg-i strings are passed as arguments. A return indicates an error. (*)
@(export)
execl :: proc "c" (path: lib.String, #c_vararg args: ..lib.String) {
	context = runtime.default_context()

	arena_temp_guard()

	arena.offset = align_forward(arena.offset, 8)
	data := ([^]lib.String)(raw_data(arena.buf[arena.offset:]))
	n := 0

	va: intrinsics.c_va_list
	intrinsics.c_va_start(&va, args)

	for ;; n += 1 {
		arg := intrinsics.c_va_arg(&va, lib.String)
		if arg == 0 {
			break
		}

		data[n] = arg
	}

	arena.offset += n * size_of(lib.String)
	strings := data[:n]

	exec_internal(path, strings, #procedure)
}

// > execv(string, argv, count);
// > The current process is replaced by the execution of the file specified by string.
// > The vector of strings of length count are passed as arguments. A return indicates an error. (*)
@(export)
execv :: proc "c" (path: lib.String, argv: lib.Pointer([^]lib.String), count: i64) {
	context = runtime.default_context()
	argv := lib.get(argv)

	assert(count >= 0, #procedure + ": negative argument count")
	assert(count == 0 || argv != nil, #procedure + ": null arg vector")

	exec_internal(path, argv[:count], #procedure)
}

// > error = fork( ) ;
// > The current process splits into two.
// > The child process is returned a zero.
// > The parent process is returned the process ID of the child.
// > A negative number returned indicates an error. (*)
@(export)
fork :: proc "c" () -> i64 {
	context = runtime.default_context()

	pid, err := linux.fork()
	if err != nil {
		return i64(-err)
	}

	return i64(pid)
}

// > error = wait( );
// > The current process is suspended until one of its child processes terminates.
// > At that time, the child's process-ID is returned.
// > A negative number returned indicates an error. (*)
@(export)
wait :: proc "c" () -> i64 {
	context = runtime.default_context()

	pid, err := linux.wait4(-1, nil, {.WSTOPPED, .WEXITED}, nil)
	if err != nil {
		return i64(-err)
	}

	return i64(pid)
}

// Additional useful functions.

@(export)
read_int :: proc "c" () -> i64 {
	context = runtime.default_context()

	parse :: proc() -> (res: i64, ok: bool) {
		c: byte = ' '
		negative: bool
		digits: int

		// consume whitespace & find sign
		loop: for {
			switch c := getchar_internal() or_return; c {
			case ' ', '\t', '\n', '\r', '\v', '\f': continue
			case '-': negative = true
			case '+': negative = false
			case '0' ..= '9':
				res += i64(c - '0')
				digits += 1
			case: return 0, false
			}
			break loop
		}

		loop2: for {
			switch c := getchar_internal() or_break loop2; c {
			case '0' ..= '9':
				res = res * 10 + i64(c - '0')
				digits += 1
			case: break loop2
			}
		}

		if digits < 1 {
			return 0, false
		}

		if negative {
			res = -res
		}

		return res, true
	}

	return parse() or_else 0
}

@(export)
blackbox :: proc "c" (x: i64) -> i64 {
	return x
}
