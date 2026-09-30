package testutil

import "core:log"
import "core:slice"
import "core:strings"

eq :: proc(got, want: string, comment_prefix := "") {
	s := line_diff(got, want, comment_prefix = comment_prefix)

	if s != "" {
		log.errorf("diff:\n%s", s)
	}

	delete(s)
}

line_diff :: proc(
	got, want: string,
	prefix := "[  ",
	prefix_missing := "[\x1b[32m+ ",
	prefix_extra := "[\x1b[31m- ",
	suffix := "\x1b[0m",
	comment_prefix := "",
	ignore_whitespace := true,
) -> string {
	g := strings.split_lines(got)
	w := strings.split_lines(want)
	defer delete(g)
	defer delete(w)

	if ignore_whitespace {
		g = normalize_lines(g, comment_prefix)
		w = normalize_lines(w, comment_prefix)
	}

	if slice.equal(g, w) {
		return ""
	}

	// LCS table. dp[i*(nw+1)+j] = LCS length of
	// g[i:] and w[j:].
	ng := len(g)
	nw := len(w)
	dp := make([]int, (ng + 1) * (nw + 1))
	defer delete(dp)

	for i := ng - 1; i >= 0; i -= 1 {
		for j := nw - 1; j >= 0; j -= 1 {
			if g[i] == w[j] {
				dp[i * (nw + 1) + j] = 1 + dp[(i + 1) * (nw + 1) + (j + 1)]
			} else {
				a := dp[(i + 1) * (nw + 1) + j]
				b := dp[i * (nw + 1) + (j + 1)]
				if a > b {
					dp[i * (nw + 1) + j] = a
				} else {
					dp[i * (nw + 1) + j] = b
				}
			}
		}
	}

	sb := strings.builder_make()
	defer strings.builder_destroy(&sb)

	i, j := 0, 0
	for i < ng && j < nw {
		if g[i] == w[j] {
			strings.write_string(&sb, prefix)
			strings.write_string(&sb, g[i])
			strings.write_string(&sb, suffix)
			strings.write_byte(&sb, '\n')
			i += 1
			j += 1
		} else {
			// Prefer consuming from `got` on ties. This makes the
			// output deterministic.
			a := dp[(i + 1) * (nw + 1) + j]
			b := dp[i * (nw + 1) + (j + 1)]

			if a >= b {
				strings.write_string(&sb, prefix_extra)
				strings.write_string(&sb, g[i])
				strings.write_string(&sb, suffix)
				strings.write_byte(&sb, '\n')
				i += 1
			} else {
				strings.write_string(&sb, prefix_missing)
				strings.write_string(&sb, w[j])
				strings.write_string(&sb, suffix)
				strings.write_byte(&sb, '\n')
				j += 1
			}
		}
	}

	for i < ng {
		strings.write_string(&sb, prefix_extra)
		strings.write_string(&sb, g[i])
		strings.write_string(&sb, suffix)
		strings.write_byte(&sb, '\n')
		i += 1
	}

	for j < nw {
		strings.write_string(&sb, prefix_missing)
		strings.write_string(&sb, w[j])
		strings.write_string(&sb, suffix)
		strings.write_byte(&sb, '\n')
		j += 1
	}

	return strings.to_string(sb)
}

@(private)
normalize_lines :: proc(l: []string, comment_prefix := "") -> []string {
	for &elem in l {
		elem = strings.trim_space(elem)
	}

	n := 0
	for i := 0; i < len(l); i += 1 {
		if l[i] == "" || (comment_prefix != "" && strings.has_prefix(l[i], comment_prefix)) {
			continue
		}
		l[n] = l[i]
		n += 1

	}

	return l[:n]
}
