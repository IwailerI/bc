package std

import "base:intrinsics"
import "base:runtime"

import "linux"

EOF :: -1 // TODO: fix this mess
EOF_BYTE :: transmute(u8)i8(EOF)

@(export)
char :: proc "c" (data: [^]byte, i: i64) -> i64 {
	return i64(i8(data[i]))
}

@(export)
lchar :: proc "c" (data: [^]byte, i: i64, c: i64) {
	data[i] = byte(i8(c))
}

@(export)
getchar :: proc() -> i64 {
	buf: [1]u8
	n, errno := linux.read(linux.STDIN_FILENO, buf[:])
	if n == 0 || errno != .NONE {
		return EOF
	}
	return i64(buf[0])
}

@(export)
putchar :: proc(c: i64) {
	buf := [1]u8{u8(i8(c))}
	linux.write(linux.STDOUT_FILENO, buf[:])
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

@(export)
printn :: proc "c" (num, base: i64) {
	context = runtime.default_context()

	buf: [MAX_NUM_BYTES]u8
	s := write_i64(buf[:], num, int(base))

	print_string(s)
}

@(export)
printf :: proc "c" (fmt: [^]u8, #c_vararg args: ..i64) {
	context = runtime.default_context()

	fmt := to_string(fmt)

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
			arg: string = to_string(intrinsics.c_va_arg(&va, [^]u8))
			s = arg
			fmt = fmt[2:]
		case:
			s = "%"
			fmt = fmt[1:]
		}

		print_string(s)
	}
}
