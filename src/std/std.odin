package std

import "base:intrinsics"
import "base:runtime"

import "lib"
import "linux"

EOF :: lib.EOF

@(export)
char :: proc "c" (data: lib.Pointer([^]byte), i: i64) -> i64 {
	data := lib.get(data)
	return i64(i8(data[i]))
}

@(export)
lchar :: proc "c" (data: lib.Pointer([^]byte), i: i64, c: i64) {
	data := lib.get(data)
	data[i] = byte(i8(c))
}

@(export)
getchar :: proc "c" () -> i64 {
	context = runtime.default_context()
	return i64(getchar_internal() or_else EOF)
}

@(export)
putchar :: proc "c" (c: i64) {
	buf := [1]u8{u8(i8(c))}
	linux.write(linux.STDOUT_FILENO, buf[:])
}

@(export)
printn :: proc "c" (num, base: i64) {
	context = runtime.default_context()

	buf: [MAX_NUM_BYTES]u8
	s := write_i64(buf[:], num, int(base))

	print_string(s)
}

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
