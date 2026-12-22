# Verification

| Layer | What it checks | Command |
|---|---|---|
| Lint | Widths, latches, undriven nets | `make lint` |
| Official riscv-tests | 41 rv32ui programs, one per instruction or group | `make test` |
| Directed tests | 9 hazard cases and precise halt | `make test` |
| C benchmark | Five kernels with known answers | `make sim PROG=bench` |
| Second simulator | The same benchmark in ModelSim | `make modelsim` |
| Synthesis and timing | Full place-and-route for the DE0-CV | `make fpga` |

## Official tests

`tests/run_riscv_tests.sh` fetches a pinned revision of [riscv-tests](https://github.com/riscv-software-src/riscv-tests), builds each rv32ui program with a small environment (`tests/env/riscv_test.h`) and runs it on the full SoC. Two programs are skipped: `fence_i` needs a writable instruction memory and `ma_data` needs misaligned access.

These programs check instruction behaviour. They are not the RISC-V International certification suite.

## Does the test bench catch bugs?

Two checks that it does:

1. **Injected bug.** Changing SRA to a logical shift makes exactly three programs fail: `sra`, `srai`, and `lui` (whose test uses `srai` to check its result). The other 38 still pass.
2. **Real bug.** `halt_precise` failed on an earlier version of the core: a store directly behind `EBREAK` still wrote to memory.

## Benchmark answers

The program compares each result with a constant. The CRC-32, matrix and sort values were computed independently in Python (`zlib.crc32` for the CRC).

Icarus Verilog and ModelSim reported identical cycle and instruction counts for every kernel.

## Not verified

The bitstream builds and meets timing, but it has not been tested on a physical board.
