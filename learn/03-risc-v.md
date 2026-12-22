# Lesson 3: What a processor does: RISC-V

A processor repeats one loop forever: **fetch** an instruction, **decode** it, **execute** it, move on to the next.

The set of instructions it understands is its **instruction set architecture** (ISA). x86 and ARM are ISAs owned by companies. **RISC-V** is an open one that anyone may implement. **RV32I** is its smallest 32-bit version, with about 40 instructions.

## Registers

RV32I has 32 registers of 32 bits, `x0` to `x31`. `x0` always reads as zero. The others have nicknames showing how they are used by convention: `sp` (stack pointer), `ra` (return address), `a0` to `a7` (function arguments), `t0` to `t6` (temporaries).

## The kinds of instruction

| Kind | Example | Meaning |
|---|---|---|
| Arithmetic | `add a0, a1, a2` | a0 = a1 + a2 |
| With a constant | `addi a0, a0, 1` | a0 = a0 + 1 |
| Load | `lw a0, 4(sp)` | a0 = memory at sp + 4 |
| Store | `sw a0, 4(sp)` | memory at sp + 4 = a0 |
| Branch | `beq a0, a1, target` | if equal, jump to target |
| Jump | `jal ra, target` | save the return address, then jump |

Only loads and stores touch memory. That simplicity is what the R (reduced) in RISC refers to.

## An instruction is just a number

`add a0, a1, a2` is stored as `0x00c58533`:

```
0000000  01100  01011  000   01010  0110011
funct7   rs2    rs1    funct3  rd   opcode
         a2     a1             a0
```

Decoding means slicing up those bits. The register numbers always sit in the same place, which lets the hardware read the registers while it is still working out what the instruction is.

**See it in the code:** find `opcode`, `rs1` and `funct3` in `rtl/pulsar_core.v`, then the large `case (opcode)`.

Next: [Pipelining](04-pipelining.md)
