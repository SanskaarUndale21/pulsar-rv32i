# Lesson 1: Bits, gates and flip-flops

A computer represents everything with two voltage levels, called 0 and 1. One of these is a **bit**. Eight bits are a byte, and this processor works on 32 bits at a time.

## Gates

A **gate** computes one output bit from its inputs:

| a | b | AND | OR | XOR |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 0 |
| 0 | 1 | 0 | 1 | 1 |
| 1 | 0 | 0 | 1 | 1 |
| 1 | 1 | 1 | 1 | 0 |

Adding two bits is XOR for the sum and AND for the carry. Chain 32 of those together (with the carries) and you have a 32-bit adder. Circuits like this, whose output depends only on the present inputs, are **combinational**. Their outputs take a little time to settle, because signals travel through each gate in turn.

## Flip-flops and the clock

To remember something you need a **flip-flop**. It copies its input to its output only at the instant the **clock** goes from 0 to 1, and holds it until the next time. A group of 32 is a **register**.

Nearly every digital chip has this shape:

```
register -> combinational logic -> register -> combinational logic -> register
     ^                                 ^                                 ^
     +--------------- all driven by the same clock ----------------------+
```

At each clock edge the registers capture results, and the logic then has one clock period to compute the next ones. At 50 MHz the period is 20 nanoseconds. The slowest path between two registers, the **critical path**, sets the maximum clock speed.

**See it in the code:** in `rtl/pulsar_core.v`, `always @(*)` blocks are combinational logic (the ALU), and `always @(posedge clk)` blocks are registers.

Next: [Verilog and FPGAs](02-verilog-and-fpgas.md)
