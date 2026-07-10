package tokenizer

Span :: struct {
	start: int, // inclusive
	end:   int, // exclusive
}

@(private)
MAX_INT :: (1 << (size_of(int) - 1)) - 1

EOF :: Span{MAX_INT, MAX_INT}

span_combine :: proc(vs: ..Span) -> Span {
	ensure(len(vs) > 0)
	res := vs[1]
	for v in vs[1:] {
		res.end = max(res.end, v.end)
		res.start = min(res.start, v.start)
	}
	return res
}
