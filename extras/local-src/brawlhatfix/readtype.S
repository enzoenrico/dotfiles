.globl _read_with_type
_read_with_type:
    pushq %rbp
    movq %rsp, %rbp
    pushq %r15
    movq %rsi, %r15
    call *_brawlhat_call(%rip)
    popq %r15
    popq %rbp
    ret
