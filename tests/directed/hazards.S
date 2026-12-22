# Directed hazard checks: each case would fail if forwarding, stalling or flushing broke.
#define CHECK(n, reg, val) li gp, n; li t6, val; bne reg, t6, fail
    .section .text.init
    .globl _start
_start:
    la    s0, data
    # 1: back-to-back dependency (forward from MEM)
    li    a0, 5
    addi  a0, a0, 1
    addi  a0, a0, 1
    CHECK(1, a0, 7)
    # 2: two instructions apart (forward from WB)
    li    a1, 9
    nop
    addi  a2, a1, 1
    CHECK(2, a2, 10)
    # 3: newest value wins when MEM and WB both match
    li    a3, 1
    li    a3, 2
    addi  a4, a3, 0
    CHECK(3, a4, 2)
    # 4: load-use, both operands
    lw    a5, 0(s0)
    add   a6, a5, a5
    CHECK(4, a6, 0x22222222)
    # 5: load feeding store data
    lw    a5, 0(s0)
    sw    a5, 4(s0)
    lw    a7, 4(s0)
    CHECK(5, a7, 0x11111111)
    # 6: load feeding a taken branch, wrong path must be squashed
    li    s1, 0
    lw    a5, 0(s0)
    bnez  a5, 1f
    li    s1, 99
1:  CHECK(6, s1, 0)
    # 7: writes to x0 are never forwarded
    addi  x0, a5, 1
    add   s2, x0, x0
    CHECK(7, s2, 0)
    # 8: jalr target from the instruction just before it
    li    s3, 0
    la    t0, 2f
    jalr  ra, 0(t0)
    li    s3, 99
2:  CHECK(8, s3, 0)
    # 9: wrong-path store after a taken jump must not write
    j     3f
    sw    zero, 0(s0)
3:  lw    s4, 0(s0)
    CHECK(9, s4, 0x11111111)
    li    t0, 0x80000020
    li    t1, 1
    sw    t1, 0(t0)
    ebreak
fail:
    li    t0, 0x80000020
    slli  t1, gp, 1
    ori   t1, t1, 1
    sw    t1, 0(t0)
    ebreak
    .data
data: .word 0x11111111, 0
