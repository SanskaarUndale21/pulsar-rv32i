# Lesson 5: Hazards: stalls, forwarding, flushes

Overlapping instructions causes three problems.

## 1. The value is not written yet

```
addi a0, a0, 1
add  a1, a0, a0     # needs the new a0
```

When `add` reaches EX, the new `a0` has been computed but not yet written to the register file. Waiting would waste cycles. **Forwarding** sends the result straight from a later stage back to the ALU input. If both MEM and WB hold a value for the same register, MEM wins because it is newer.

## 2. The value does not exist yet

```
lw   a5, 0(a4)
andi a5, a5, 1      # needs the loaded value
```

A load only has its data in MEM, which is one cycle too late to forward to the next instruction. The processor has to **stall**: hold `andi` in ID for one cycle and send a gap (a **bubble**) down the pipeline. After that, forwarding works.

## 3. We fetched the wrong instruction

A branch is decided in EX. By then the next instruction in memory has already been fetched. If the branch is taken, that instruction must be **squashed** before it does anything. Here it costs one cycle.

## All three, in signals

![waveform](../docs/images/core_waveform.png)

Find the pulse on `load-use stall`. In the very next cycle `forward A` shows 2, meaning the value came from MEM. The `retire` line drops wherever a bubble or squashed instruction reaches the end.

**See it in the code:** `fwd_a`, `stall` and `redirect` in `rtl/pulsar_core.v`. `tests/directed/hazards.S` has nine small programs, each of which breaks if one of these mechanisms is wrong.

Next: [Memory and I/O](06-memory-and-io.md)
