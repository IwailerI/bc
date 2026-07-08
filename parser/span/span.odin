package span

Span :: struct {
	start: int, // inclusive
	end:   int, // exclusive
}

WithSpan :: struct($T: typeid) {
	span: Span,
	data: T,
}

@(private)
MAX_INT :: (1 << (size_of(int) - 1)) - 1

EOF :: Span{MAX_INT, MAX_INT}

combine :: proc(lhs: Span, rhs: Span) -> Span {
	return {min(lhs.start, rhs.start), max(lhs.end, rhs.end)}
}
