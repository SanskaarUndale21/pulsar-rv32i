/* Minimal riscv-tests environment for the Pulsar SoC (no CSRs, no traps).
 * Pass/fail is reported by writing to the TOHOST register at 0x80000020:
 *   1                  = all tests in the file passed
 *   (TESTNUM << 1) | 1 = test number TESTNUM failed            */
#ifndef PULSAR_RISCV_TEST_H
#define PULSAR_RISCV_TEST_H

#define RVTEST_RV32U
#define RVTEST_RV64U
#define TESTNUM gp

#define RVTEST_CODE_BEGIN       \
    .section .text.init;        \
    .align 4;                   \
    .globl _start;              \
_start:                         \
    li TESTNUM, 0;

#define RVTEST_PASS             \
    li t0, 0x80000020;          \
    li t1, 1;                   \
    sw t1, 0(t0);               \
    ebreak;                     \
1:  j 1b;

#define RVTEST_FAIL             \
    li t0, 0x80000020;          \
    slli t1, TESTNUM, 1;        \
    ori t1, t1, 1;              \
    sw t1, 0(t0);               \
    ebreak;                     \
1:  j 1b;

#define RVTEST_CODE_END unimp

#define RVTEST_DATA_BEGIN .data; .align 4;
#define RVTEST_DATA_END
#endif
