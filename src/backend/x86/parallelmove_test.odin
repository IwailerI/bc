#+test
#+private file
package x86

import "core:debug/trace"
import "core:fmt"
import "core:log"
import "core:rexcode/isa/x86"
import "core:strings"
import "core:terminal/ansi"
import "core:testing"

import "src:ir"

// locals 1 .. 16 correspond to registers
RAX :: ir.Local(1)
RCX :: ir.Local(2)
RDX :: ir.Local(3)
RBX :: ir.Local(4)
RSP :: ir.Local(5)
RBP :: ir.Local(6)
RSI :: ir.Local(7)
RDI :: ir.Local(8)
R8 :: ir.Local(9)
R9 :: ir.Local(10)
R10 :: ir.Local(11)
R11 :: ir.Local(12)
R12 :: ir.Local(13)
R13 :: ir.Local(14)
R14 :: ir.Local(15)
R15 :: ir.Local(16)

do_test_parallel_move :: proc(t: ^testing.T, want: [x86.GPR64]ir.Operand) {
	context.assertion_failure_proc = trace.assertion_failure_proc

	Move :: struct {
		src: ir.Operand,
		dst: x86.GPR64,
	}
	Swap :: [2]x86.GPR64
	Operation :: union {
		Move,
		Swap,
	}
	State :: struct {
		regs: [x86.GPR64]ir.Operand,
		ops:  [dynamic]Operation,
	}

	emit_move :: proc(s: ^State, dst: x86.GPR64, src: ir.Operand) {
		append(&s.ops, Move{src = src, dst = dst})
		s.regs[dst] = src
	}

	emit_swap :: proc(s: ^State, a, b: x86.GPR64) {
		append(&s.ops, Swap{a, b})
		s.regs[a], s.regs[b] = s.regs[b], s.regs[a]
	}

	resolve :: proc(_: ^State, l: ir.Local) -> Slot {
		switch l {
		case 1 ..= 16: return x86.GPR64(l - 1)
		case: return StackSlot(l)
		}
	}

	state := State{}
	defer delete(state.ops)

	for reg in x86.GPR64 {
		state.regs[reg] = ir.Local(int(reg) + 1)
	}

	emit_parallel_move_generic(&state, want, emit_move, emit_swap, resolve)

	// erase all registers which must not be modified and were not modified
	for &val, reg in state.regs {
		local := val.(ir.Local) or_continue
		val_reg := resolve(nil, local).(x86.GPR64) or_continue

		if reg == val_reg && want[reg] == nil {
			val = nil
		}
	}

	sb: strings.Builder
	defer strings.builder_destroy(&sb)

	strings.write_byte(&sb, '\n')

	print_operand :: proc(sb: ^strings.Builder, op: ir.Operand) {
		RESET :: ansi.CSI + ansi.RESET + ansi.SGR
		switch val in op {
		case ir.Global:
			COL :: "\x1b[38;5;118m" // lime
			fmt.sbprintf(sb, "%s$%d%s", COL, val, RESET)

		case ir.Word:
			COL :: "\x1b[38;5;180m" // orange
			fmt.sbprintf(sb, "%s%d%s", COL, val, RESET)

		case ir.Local: switch val in resolve(nil, val) {
				case StackSlot:
					COL :: "\x1b[38;5;81m" // cyan
					fmt.sbprintf(sb, "%sstack(%%%d)%s", COL, val, RESET)
				case x86.GPR64:
					COL :: "\x1b[38;5;203m" // red
					fmt.sbprintf(sb, "%s%v%s", COL, val, RESET)
				}
		}
	}

	print_state :: proc(sb: ^strings.Builder, s: [x86.GPR64]ir.Operand) {
		for val, reg in s {
			if val == nil {
				continue
			}

			fmt.sbprintf(sb, "%3v = ", reg)
			print_operand(sb, val)
			fmt.sbprintln(sb)
		}
	}

	strings.write_string(&sb, "====== INPUT ======\n")
	print_state(&sb, want)

	strings.write_string(&sb, "====== GOT ======\n")
	print_state(&sb, state.regs)

	strings.write_string(&sb, "====== SEQUENCE ======\n")
	for op in state.ops {
		switch op in op {
		case Move:
			fmt.sbprintf(&sb, "%3s <-- ", op.dst)
			print_operand(&sb, op.src)
			fmt.sbprintln(&sb)
		case Swap: fmt.sbprintfln(&sb, "%3s <-> %3s", op.x, op.y)
		}
	}
	strings.write_string(&sb, "============\n")

	log.debug(strings.to_string(sb))

	testing.expect_value(t, state.regs, want)
}

@(test)
test_parallel_move_2cycle :: proc(t: ^testing.T) {
	do_test_parallel_move(t, #partial{.R8 = R9, .R9 = R8, .RAX = ir.Word(123), .RDX = ir.Global(456)})
}

@(test)
test_parallel_move_3cycle :: proc(t: ^testing.T) {
	do_test_parallel_move(t, #partial{.RDI = RSI, .RSI = RDX, .RDX = RDI, .R8 = ir.Local(100)})
}

@(test)
test_parallel_move_no_cycles :: proc(t: ^testing.T) {
	do_test_parallel_move(t, #partial{.RDI = RSI, .RSI = RDX, .RDX = ir.Word(123)})
}

@(test)
test_parallel_move_6cycle :: proc(t: ^testing.T) {
	do_test_parallel_move(t, #partial{.RDI = RSI, .RSI = RDX, .RDX = RCX, .RCX = R8, .R8 = R9, .R9 = RDI})
}

@(test)
test_parallel_move_2_2cycles :: proc(t: ^testing.T) {
	do_test_parallel_move(t, #partial{.R8 = R9, .R9 = R8, .RDI = RSI, .RSI = RDI})
}

@(test)
test_parallel_move_realistic :: proc(t: ^testing.T) {
	do_test_parallel_move(
		t,
		#partial{
			.RCX = ir.Local(27),
			.RDX = ir.Local(26),
			.RSI = ir.Local(25),
			.RDI = ir.Local(24),
			.R8 = ir.Local(29),
			.R9 = ir.Local(28),
		},
	)
}

@(test)
test_parallel_move_realistic2 :: proc(t: ^testing.T) {
	do_test_parallel_move(t, #partial{.RCX = RSI, .RDX = RBX, .RSI = RBP, .RDI = R9, .R8 = R11, .R9 = R13})
}
