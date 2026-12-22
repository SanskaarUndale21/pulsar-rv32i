# Lesson 2: Verilog and FPGAs

## Verilog describes hardware

Verilog looks like a programming language, but it describes circuits that all exist at the same time. Nothing runs line by line.

```verilog
module counter (input wire clk, input wire rst, output reg [7:0] count);
    always @(posedge clk)
        if (rst) count <= 8'd0;
        else     count <= count + 8'd1;
endmodule
```

This is eight flip-flops, an adder and a multiplexer. `<=` means "update at the clock edge", so every register written this way changes together. `8'd1` means an 8-bit number, written in decimal, with value 1.

## What an FPGA is

An **FPGA** is a chip full of generic building blocks that can be wired together after manufacture:

- **Logic blocks** (ALMs on the Cyclone V), small tables that can act as any gate
- **Flip-flops**
- **Block RAM**, ready-made 10 Kbit memories
- **DSP blocks**, ready-made multipliers
- **Programmable wiring** connecting everything

The design tool, Quartus here, does the following:

1. **Synthesis:** turn Verilog into logic blocks and flip-flops
2. **Place and route:** decide where each one goes and how to wire them
3. **Timing analysis:** check that every path settles within one clock period
4. **Assembly:** produce the bitstream that configures the chip

## Style matters

The tool recognises memories by the way they are written. In this project, a data memory written as one 32-bit array with partial writes was not recognised, and Quartus tried to build it from about 131,000 flip-flops. Rewriting it as four 8-bit memories fixed it. The behaviour was the same but the hardware was completely different.

**See it in the code:** `rtl/uart_tx.v` is a good first module to read. `rtl/pulsar_soc.v` holds the memories.

Next: [What a processor does](03-risc-v.md)
