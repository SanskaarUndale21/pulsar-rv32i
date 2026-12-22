# Lesson 9: Performance: CPI and clock speed

```
time = instructions x cycles per instruction x seconds per cycle
```

- **Instructions** depends on the program, the compiler and the ISA.
- **CPI** depends on the pipeline. The ideal here is 1.0.
- **Seconds per cycle** depends on the critical path.

## Where the cycles go

![cpi](../docs/images/cpi_breakdown.png)

About 80% of cycles complete an instruction. Taken branches and jumps cost far more than load-use stalls, so better branch handling would help this design most.

Bubble sort does worst. Its inner loop loads values and immediately compares them, which stalls, and then branches, which flushes.

## The critical path

The timing report names the slowest path in this design. It takes 14.3 ns, which limits the clock to 68 MHz:

```
data RAM output -> pick the byte -> forwarding mux -> ALU -> address decode -> data RAM write enable
```

In words: a loaded value is forwarded straight into the address calculation of the next memory access, all within one cycle.

## The trade-off

You could cut that path by adding a register after the byte selection. The clock could then run faster, but loaded values would arrive one cycle later, so load-use stalls would cost two cycles instead of one. Most processor design is choosing between options like these.

**Try it:** the counters are readable from C as `CYCLE` and `INSTRET`. Read them before and after a piece of code to measure it.

Next: [Exercises](10-exercises.md)
