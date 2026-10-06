package x86

import "core:log"
import "core:rexcode/isa/x86"
import "core:strings"
import "core:testing"
import "src:ast"
import "src:parser"
import "src:testutil"

import "src:ir"

tu_from_source :: proc(t: ^testing.T, src: string) -> ir.TranslationUnit {
	res, errs := parser.parse(src)
	for err in errs {
		log.error("parse error: %w", err)
	}

	testing.expect_value(t, len(errs), 0)
	delete(errs)

	defer {
		for v in res {
			ast.destroy(v)
		}
		delete(res)
	}

	return ir.new_from_ast(res)
}

do_test_compile_func :: proc(t: ^testing.T, src: string, want: string) {
	tu := tu_from_source(t, src)
	defer ir.unit_destroy(tu)

	{
		sb: strings.Builder
		defer strings.builder_destroy(&sb)

		ir.wprint(strings.to_stream(&sb), tu)
		log.debugf("====== IR ======\n%s", strings.to_string(sb))
	}

	s := CompilerState {
		unit = tu,
	}
	defer {
		delete(s.globals)
		delete(s.instr_buf)
		delete(s.label_buf)
	}
	compile_globals(&s)

	for func in tu.funcs {
		compile_func(&s, func)
	}

	{
		sb: strings.Builder
		defer strings.builder_destroy(&sb)
		print_instrs(t, &sb, s.instr_buf[:], s.label_buf[:])

		log.debugf("====== ASM ======\n%s", strings.to_string(sb))

		testutil.eq(strings.to_string(sb), want, comment_prefix = ";")
	}
}

@(test)
test_compile_add :: proc(t: ^testing.T) {
	do_test_compile_func(
		t,
		`
		add(a, b) {
			return a + b;
		}
		`,
		`
		; r8 := rsp-0x8 (slot 1)
		mov rax, rsp
		sub rax, 8
		mov r8, rax

		; r9 := rsp-0x10 (slot 2)
		sub rax, 8
		mov r9, rax

		; zero out slot 1
		mov.q [rsp - 0x8], 0

		; zero out slot 2
		mov.q [rsp - 0x10], 0

		; slot 1 = arg1
		mov.q [r8], rdi

		; slot 2 = arg2
		mov.q [r9], rsi

		; rdi = arg1
		mov.q rdi, [r8]

		; rsi = arg2
		mov.q rsi, [r9]

		; rdi += rsi
		add rdi, rsi

		; ret rsi
		mov rax, rdi
		ret
		`,
	)
}

@(test)
test_compile_funcs :: proc(t: ^testing.T) {
	do_test_compile_func(
		t,
		`
		suc(x) {
			return x + 1;
		}
		plus1(x) {
			return suc(x);
		}
		`,
		`
		; func suc(x)
		; rsi = rsp-0x8 (slot 1)
		mov rax, rsp
		sub rax, 8
		mov rsi, rax

		; zero out slot 1
		mov.q [rsp - 0x8], 0

		; slot 1 = x
		mov.q [rsi], rdi

		; rdi = x (from slot 1)
		mov.q rdi, [rsi]

		; rsi = 1
		movabs rsi, 1

		; rdi += rsi (rdi++)
		add rdi, rsi
		
		; return rdi
		mov rax, rdi
		ret

		; func plus1(x)
		; rsi = rsp - 8 (slot 1)
		mov rax, rsp
		sub rax, 8
		mov rsi, rax


		mov.q [rsp - 0x8], 0
		mov.q [rsi], rdi
		movabs rdi, 0
		mov.q rsi, [rsi]
		mov.q [rsp - 0x10], rsi
		mov.q [rsp - 0x18], rdi
		mov rax, rsi
		mov.q [rsp - 0x40], rax
		mov.q rdi, [rsp - 0x40]
		mov rax, rdi
		sub rsp, 0x20
		call rax
		add rsp, 0x20
		mov rdi, rax
		mov.q rsi, [rsp - 0x10]
		mov rax, rdi
		ret
		`,
	)
}

print_instrs :: proc(t: ^testing.T, sb: ^strings.Builder, instr: []x86.Instruction, labels: []x86.Label_Definition) {
	buf: []byte = make([dynamic]byte, x86.encode_max_code_size(instr[:]))[:]
	defer delete(buf)

	relocs: [dynamic]x86.Relocation
	errs: [dynamic]x86.Error

	defer delete(errs)
	defer delete(relocs)

	bc, ok := x86.encode(instr, labels, buf, &relocs, &errs)
	if !ok {
		log.errorf("print instrs: encode failed:")
		for err in errs {
			log.errorf("%w", err)
		}

		return
	}

	inst_out: [dynamic]x86.Instruction
	inst_info: [dynamic]x86.Instruction_Info
	labels_out: [dynamic]x86.Label_Definition

	defer {
		delete(inst_out)
		delete(inst_info)
		delete(labels_out)
	}

	bc, ok = x86.decode(buf[:bc], relocs[:], &inst_out, &inst_info, &labels_out, &errs)

	if !ok {
		log.errorf("print instrs: decode failed:")
		for err in errs {
			log.errorf("%w", err)
		}

		return
	}

	x86.sbprint(sb, inst_out[:], inst_info[:], labels_out[:])
}
