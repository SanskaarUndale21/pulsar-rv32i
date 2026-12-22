# Lesson 8: Testing hardware and reading waveforms

A software bug can be patched. A mistake in a manufactured chip can cost months and a great deal of money. Even on an FPGA, a rebuild takes minutes and you cannot easily see inside. So hardware is tested in **simulation** first.

## Test benches

A **test bench** is Verilog that surrounds the design: it makes the clock, applies reset, loads a program and checks the result. `sim/tb_soc.v` also listens to the UART wire and turns the bits back into text.

## Layers of tests

1. **Official tests.** 41 small programs from the RISC-V project, roughly one per instruction.
2. **Directed tests.** Written for this pipeline's risky spots, such as a load followed at once by an instruction using it.
3. **Real programs.** C code whose answers were computed separately.

## Can your tests fail?

A test that cannot fail is worthless. We broke one instruction deliberately (arithmetic right shift) and confirmed that only the three programs using it failed. Later, a new directed test found a real bug: an instruction right behind `EBREAK` still executed. The 41 official tests had not noticed.

## Reading a waveform

![waveform](../docs/images/core_waveform.png)

Time runs left to right, one signal per row. Work backwards from the symptom: find the first cycle where a value is wrong, then look at what fed it in the cycle before.

To explore your own, open `build/bench.vcd` in GTKWave after `make plots`.

Next: [Performance](09-performance.md)
