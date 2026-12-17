package judge
import "core:fmt"
v: [2000]int
N :: 2000
main :: proc() {
	i, col: int
	v = 1
	for col < 2 * N {
		c: int
		a := N + 1
		for &vi in v {
			c += vi * 10
			vi = c % a
			c /= a
			a -= 1
		}
		fmt.printf("%c", c + '0', flush = false)
		col += 1; if col % 5 == 0 {
			fmt.printf("%c", ' ' if col % 50 != 0 else '\n', flush = false)
		}
	}
	fmt.print("\n\n")
}
