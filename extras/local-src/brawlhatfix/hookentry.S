.globl _hooked_get
_hooked_get:
    pushq %rbp
    movq %rsp, %rbp
    pushq %r15
    pushq %rbx
    movq %rdi, %rbx
    movq %r15, %rsi
    call _hatfix_from_value
    popq %rbx
    popq %r15
    popq %rbp
    ret
