package std

import "linux"

to_string :: proc "contextless" (s: [^]byte) -> string {
	if s == nil {
		return ""
	}
	size: int
	for ; s[size] != EOF_BYTE; size += 1 {  }
	return string(s[:size])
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
