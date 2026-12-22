# Pulsar RV32I

**A 5-stage pipelined RISC-V processor in Verilog, with its own system-on-chip, C toolchain setup and a bitstream build for the Terasic DE0-CV FPGA board.**

[![CI](https://github.com/SanskaarUndale21/pulsar-rv32i/actions/workflows/ci.yml/badge.svg)](https://github.com/SanskaarUndale21/pulsar-rv32i/actions/workflows/ci.yml)

![pipeline](docs/images/pipeline_diagram.png)

*Recorded from simulation. `jal` squashes the instruction behind it, and a load followed by an instruction that needs its value stalls for one cycle.*

## Results

| | |
|---|---|
| Official RISC-V tests (rv32ui) | **41 of 41 pass** (2 not applicable, see [verification](docs/verification.md)) |
| Average cycles per instruction | **1.19** over five benchmark kernels |
| Maximum clock on Cyclone V (5CEBA4F23C7) | **68 MHz** worst case; the board runs it at 50 MHz |
| FPGA resources | 1,667 ALMs (9%), 32 block RAMs, no DSP blocks |
| Simulators | Icarus Verilog and ModelSim agree on every cycle count |

The clock and resource figures come from Quartus Prime Lite 20.1 place-and-route. The bitstream has not yet been tried on a physical board.

## What is inside

- **Processor:** full RV32I integer instruction set except `FENCE.I`, forwarding from two stages, load-use stall, 1-cycle taken-branch penalty
- **System:** 16 KB instruction RAM, 16 KB data RAM, UART, LEDs, seven-segment displays, switches, buttons, cycle and instruction counters
- **Software:** start-up code, linker script, small I/O library, benchmark, board demo
- **Tools:** scripts that turn simulation traces into the pipeline diagrams and waveforms shown here

![soc](docs/images/soc_block_diagram.png)

## Quick start

```bash
sudo apt install iverilog verilator gcc-riscv64-unknown-elf python3-matplotlib
git clone https://github.com/SanskaarUndale21/pulsar-rv32i.git && cd pulsar-rv32i

make test               # official and directed tests
make sim PROG=bench     # run the C benchmark
make plots              # regenerate the figures
make fpga               # DE0-CV bitstream (needs Quartus Prime Lite)
```

## Benchmark

```
kernel               result      cycles     instret
fib(15) recursive    00000262    14738      13346
bubble sort 64       00fab5e3    18883      13721
crc32 1 KB           5d3de8ed    76816      67600
matmul 8x8 (sw *)    00002f40    69021      58376
sieve < 2000         0000012f    39657      31676
```

The program checks every result against a known answer.

![cpi](docs/images/cpi_breakdown.png)

## Documentation

- [Architecture and memory map](docs/architecture.md)
- [Verification](docs/verification.md)
- [Running on the DE0-CV](docs/fpga.md)
- **[Learn how a processor works, from zero](learn/README.md)**: ten short lessons, from logic gates to reading a timing report

## License

MIT. The official tests are downloaded from [riscv-tests](https://github.com/riscv-software-src/riscv-tests) and keep their own license.
