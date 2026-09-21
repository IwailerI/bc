section .text
global magic_call_from_odin

magic_call_from_odin:
    ; RDI = new stack
    ; RSI = function

    ; Save caller's RSP at [new_stack]
    mov [rdi], rsp

    ; Switch stacks
    mov rsp, rdi

    ; Save C callee-saved registers
    push rbx
    push rbp
    push r12
    push r13
    push r14
    push r15

    ; Call custom function
    call rsi

    ; Restore registers
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx

    ; Restore caller's RSP
    mov rsp, [rsp]

    ret

section .note.GNU-stack noalloc noexec nowrite progbits
