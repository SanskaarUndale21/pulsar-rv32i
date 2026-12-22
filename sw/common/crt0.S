# Pulsar startup: set the stack, clear .bss, run main(), report the exit code.
    .section .text.init
    .globl _start
_start:
    la    sp, __stack_top
    la    t0, __bss_start
    la    t1, __bss_end
1:  bgeu  t0, t1, 2f
    sw    zero, 0(t0)
    addi  t0, t0, 4
    j     1b
2:  call  main
    # exit code -> TOHOST as (code << 1) | 1, then stop
    slli  a0, a0, 1
    ori   a0, a0, 1
    li    t0, 0x80000020
    sw    a0, 0(t0)
    ebreak
3:  j     3b
