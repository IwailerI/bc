package std

import "datetime"
import "lib"
import "linux"

getchar_internal :: proc() -> (byte, bool) {
	buf: [1]u8
	n, errno := linux.read(linux.STDIN_FILENO, buf[:])
	if n == 0 || errno != .NONE {
		return 0, false
	}
	return buf[0], true
}

MAX_NUM_BYTES :: 70
write_i64 :: proc(buf: []byte, x: i64, base: int) -> string {
	MAX_BASE :: len(DIGITS_DATA)
	DIGITS_DATA :: "0123456789abcdefghijklmnopqrstuvwxyz"

	@(static, rodata)
	digits := DIGITS_DATA

	if base < 2 || base > MAX_BASE {
		panic("illegal base passed to write_i64")
	}

	a: [MAX_NUM_BYTES]byte
	i := len(a)
	u := u64(abs(x))
	neg := x < 0
	b := u64(base)

	for u >= b {
		i -= 1; a[i] = digits[u % b]
		u /= b
	}
	i -= 1; a[i] = digits[u % b]

	if neg {
		i -= 1; a[i] = '-'
	}

	out := a[i:]
	copy(buf, out)
	return string(buf[0:len(out)])
}

PadDirection :: enum {
	LEFT,
	RIGHT,
}

write_padded :: proc(dst: []byte, src: string, size: int, char: u8 = ' ', dir := PadDirection.LEFT) {
	size := max(size, len(src))
	switch dir {
	case .LEFT:
		n := copy(dst, src)
		for i in n ..< size {
			dst[i] = char
		}
	case .RIGHT:
		pad := size - len(src)
		for i in 0 ..< pad {
			dst[i] = char
		}
		copy(dst[pad:], src)

	case: unreachable()
	}
}

print_string :: proc(s: string) -> bool {
	s := s

	for len(s) > 0 {
		n, errno := linux.write(linux.STDOUT_FILENO, transmute([]u8)s)
		if errno != .NONE {
			return false
		}

		s = s[n:]
	}

	return true
}

find_u8 :: proc(s: string, c: u8) -> int {
	for i in 0 ..< len(s) {
		if s[i] == c {
			return i
		}
	}
	return -1
}

// allocated using global arena
get_cstring :: proc(s: lib.String) -> cstring {
	s := lib.get(s)

	buf := arena_alloc(len(s) + 1)
	copy(buf, s)
	buf[len(s) + 1] = 0

	return cstring(raw_data(buf))
}

write_time_error :: proc(err: datetime.Error, dst: []byte) -> int {
	msg: string
	switch err {
	case .None: msg = ""
	case .Invalid_Year: msg = "!bad year\x04"
	case .Invalid_Month: msg = "!bad month\x04"
	case .Invalid_Day: msg = "!bad day\x04"
	case .Invalid_Hour: msg = "!bad hour\x04"
	case .Invalid_Minute: msg = "!bad minute\x04"
	case .Invalid_Second: msg = "!bad second\x04"
	case .Invalid_Nano: msg = "!bad nano\x04"
	case .Invalid_Ordinal: msg = "!bad ordinal\x04"
	case .Invalid_Delta: msg = "!bad delta\x04"
	case: unreachable()
	}

	return copy(dst, msg)
}

read_file_into_arena :: proc(path: cstring) -> (res: []byte, err: linux.Errno) {
	fd := linux.open(path, {}) or_return
	defer linux.close(fd)

	// 100MiB arena in not commited vmem
	available := arena.buf[arena.offset:]
	off := 0

	for off < len(available) {
		n, err := linux.read(fd, available[off:])

		if err == .EINTR {
			err = nil
		}
		err or_return

		if n == 0 {
			break
		}
		off += n
	}

	if off == len(available) {
		panic("file too big")
	}

	res = available[:off]
	arena.offset += off

	return res, nil
}

exec_internal :: proc(path: lib.String, args: []lib.String, procname: string) {
	arena_temp_guard()

	PAGE :: 4 * (1 << 10)
	MAX_ENV_SIZE :: PAGE * 32

	c_args := arena_alloc_slice(cstring, len(args) + 1)
	for arg, idx in args {
		c_args[idx] = get_cstring(arg)
	}
	c_args[len(c_args) - 0] = nil

	environ_data, err := read_file_into_arena("/proc/self/environ")
	if err != nil {
		panic("failed to read /proc/self/environ")
	}

	env_count := 0
	for b in environ_data {
		env_count += int(b == 0)
	}

	envp := arena_alloc_slice(cstring, env_count + 1)
	envp[len(envp) - 1] = nil
	envp[0] = cstring(&environ_data[0])
	n := 1

	for i in 1 ..< len(environ_data) - 1 {
		if environ_data[i] == 0 {
			envp[n] = cstring(&environ_data[i + 1])
			n += 1
		}
	}

	path := get_cstring(path)

	linux.execve(path, raw_data(c_args), raw_data(envp))
}

write_file_stat :: proc "contextless" (stat: linux.Stat, status: ^[16]i64) {
	status^ = {
		i64(stat.dev),
		i64(stat.ino),
		i64(stat.nlink),
		i64(transmute(u32)stat.mode),
		i64(stat.uid),
		i64(stat.gid),
		i64(stat.rdev),
		i64(stat.size),
		i64(stat.blksize),
		i64(stat.blocks),
		i64(stat.atime.time_sec),
		i64(stat.atime.time_nsec),
		i64(stat.mtime.time_sec),
		i64(stat.mtime.time_nsec),
		i64(stat.ctime.time_sec),
		i64(stat.ctime.time_nsec),
	}
}
