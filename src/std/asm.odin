package std

// Currently OLS will crash when seeing asm.
// Because of this, assembly magic is its own file.

_param :: asm ($n: u32) -> (p1: i64) {
	mov p1, [%rsp - n]
}

_ret1 :: asm (v: i64) -> ! [v = %rax] {
	ret
}

_ret0 :: asm () -> ! {
	ret
}
