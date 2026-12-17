package input

import "core:bufio"
import "core:fmt"
import "core:os"
import "core:strconv"

scanner: bufio.Scanner

words :: proc() {
	bufio.scanner_destroy(&scanner)
	scanner = {}
	bufio.scanner_init(&scanner, os.to_reader(os.stdin))
	scanner.split = bufio.scan_words
}

read_int :: proc(loc := #caller_location) -> int {
	if !bufio.scan(&scanner) {
		err := bufio.scanner_error(&scanner)
		if err == nil { err = .EOF }
		fmt.panicf("read_int(): io error: %v", err, loc = loc)
	}

	val, ok := strconv.parse_int(bufio.scanner_text(&scanner), 10)
	if !ok {
		fmt.panicf("read_int(): %q is not an integer", bufio.scanner_text(&scanner), loc = loc)
	}

	return val
}
