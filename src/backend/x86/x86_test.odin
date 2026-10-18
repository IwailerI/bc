package x86

import "core:fmt"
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
		delete(s.rip_relative_globals)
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

	if len(relocs) > 0 {
		fmt.sbprintfln(sb, "\n====== RELOCATIONS ======")
		for reloc in relocs {
			fmt.sbprintfln(sb, "%w", reloc)
		}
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
		; function prologue:
		sub rsp, 0x10
		mov rax, rsp
		mov r9, rax
		add rax, 8
		mov r8, rax
		mov.q [rsp + 0x8], 0
		mov.q [rsp], 0
		mov.q [r8], rdi
		mov.q [r9], rsi

		; load args
		mov.q rdi, [r8]
		mov.q rsi, [r9]

		; add
		add rdi, rsi

		; return rdi
		mov rax, rdi
		add rsp, 0x10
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
		sub rsp, 8
		mov rax, rsp
		mov rsi, rax
		mov.q [rsp], 0
		mov.q [rsi], rdi
		mov.q rdi, [rsi]
		movabs rsi, 1
		add rdi, rsi
		mov rax, rdi
		add rsp, 8
		ret

		; func plus1(x)
		sub rsp, 8
		mov rax, rsp
		mov rsi, rax
		mov.q [rsp], 0
		mov.q [rsi], rdi
		mov.q rdi, [rip - 0x52]
		mov.q rsi, [rsi]
		mov rax, rdi
		mov.q [rsp - 0x8], rax
		mov rax, rsi
		mov.q [rsp - 0x10], rax
		mov.q rdi, [rsp - 0x10]
		sub rsp, 0x10
		call.q [rsp + 0x8]
		add rsp, 0x10
		mov rdi, rax
		mov rax, rdi
		add rsp, 8
		ret
		`,
	)
}

@(test)
test_compile_abs :: proc(t: ^testing.T) {
	do_test_compile_func(t, `
		abs(x) {
			if (x < 0) {
				return -x;
			}
			return x;
		}
		`, `
		`)
}
