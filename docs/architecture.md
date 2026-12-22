# Architecture

![SoC](images/soc_block_diagram.png)

## Pipeline

| Stage | Work | Source (`rtl/pulsar_core.v`) |
|---|---|---|
| IF | Choose the next PC and present it to the instruction RAM | `imem_addr` |
| ID | Decode, build the immediate, read registers, detect load-use hazards | `decode`, `register file`, `stall` |
| EX | Pick forwarded operands, run the ALU, resolve branches, issue the memory access | `fwd_a/b`, `alu_y`, `redirect` |
| MEM | Receive load data, select the byte or halfword, sign-extend | `load_v`, `mem_result` |
| WB | Write the register file | `wb_*` |

The instruction RAM is synchronous, so its output register doubles as the IF/ID instruction register. `id_pc` tracks which address that word came from. To hold an instruction in ID during a stall, IF re-reads the same address.

## Hazards

**Data hazards.** EX takes its operands from the newest producer: MEM first, then WB, then the value read in ID. The register file also writes through, so a value written in WB is visible to ID in the same cycle.

**Load-use.** Load data only exists in MEM. If the instruction in ID needs the register that a load in EX is fetching, ID waits one cycle and a bubble enters EX.

**Control.** Branches and jumps resolve in EX. A taken one redirects fetch in the same cycle and squashes the single wrong-path instruction in ID. The cost is 1 cycle when taken, 0 when not taken.

![pipeline](images/pipeline_diagram.png)

![waveform](images/core_waveform.png)

## Halting

`ECALL` and `EBREAK` stop the core. No younger instruction may change state: `tests/directed/halt_precise.S` places a store right behind `EBREAK` and checks that it never lands. An earlier version of the core failed exactly this test.

## Memory map

| Address | Size | Contents |
|---|---|---|
| `0x0000_0000` | 16 KB | Instruction RAM (fetch only) |
| `0x0001_0000` | 16 KB | Data RAM: constants, globals, stack |
| `0x8000_0000` | | Memory-mapped I/O |

| Offset | Register | Access | Meaning |
|---|---|---|---|
| `0x00` | LEDR | rw | 10 LEDs |
| `0x04` | HEX | rw | Six hex digits |
| `0x08` | SW | r | 10 switches |
| `0x0C` | KEY | r | Buttons, 1 = pressed |
| `0x10` | UART_TX | w | Send one byte (ignored while busy) |
| `0x14` | UART_STATUS | r | Bit 0 = busy |
| `0x18` | CYCLE | r | Clock cycles since reset |
| `0x1C` | INSTRET | r | Instructions completed |
| `0x20` | TOHOST | w | Test result, used by simulation |

The data RAM is four separate 8-bit memories, one per byte lane. Written as a single 32-bit array with partial writes, Quartus 20.1 did not recognise it as RAM and tried to build it from flip-flops.

## Limits

- RV32I only: no M, A, F or C extensions. Multiplication is done in software.
- No CSRs, traps or interrupts. Performance counters are memory-mapped instead of being CSRs.
- `FENCE` is a no-op and `FENCE.I` is not supported (instruction RAM is not writable).
- Misaligned loads and stores are not supported.
- Accesses to unmapped addresses are not detected.
- Branches are predicted not-taken; there is no branch predictor.
