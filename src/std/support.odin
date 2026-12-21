package std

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
