# Nothing after EBREAK may execute: the store right behind it must not reach memory.
    .section .text.init
    .globl _start
_start:
    li    t0, 0x80000000
    li    t1, 0x155
    sw    t1, 0(t0)        # LEDR = 0x155
    li    t2, 0x2AA
    ebreak
    sw    t2, 0(t0)        # must be squashed
    sw    t2, 0(t0)
1:  j     1b
