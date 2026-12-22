/*
 * Pulsar SoC testbench
 *   +imem=<file> +dmem=<file>   program images (defaults imem.hex / dmem.hex)
 *   +trace=<file>               per-cycle pipeline trace CSV
 *   +vcd=<file>                 waveform dump
 *   +max_cycles=<n>             timeout
 * The UART line is decoded back into characters and printed. The run ends when
 * the program writes TOHOST: 1 = PASS, (n<<1)|1 = FAIL / exit code n.
 */
`timescale 1ns / 1ps
`default_nettype none
module tb_soc;
    reg clk = 0, rst = 1;
    always #10 clk = ~clk;                            // 50 MHz

    wire [9:0] ledr;
    wire [23:0] hex;
    wire txd, halt, tohost_valid;
    wire [31:0] tohost;

    // fast UART in simulation: 50 MHz / 5 Mbaud = 10 clocks per bit
    pulsar_soc #(.IMEM_HEX(""), .DMEM_HEX0(""), .DMEM_HEX1(""), .DMEM_HEX2(""), .DMEM_HEX3(""),
                 .BAUD(5_000_000)) dut (
        .clk(clk), .rst(rst), .sw(10'h2A5), .key(4'b0000),
        .ledr(ledr), .hex(hex), .uart_txd(txd), .halt(halt),
        .tohost(tohost), .tohost_valid(tohost_valid));

    // ---------------------------------------------------------------- program load
    reg [1023:0] imem_file, dmem_file, trace_file, vcd_file;
    integer max_cycles, cycles, tf, wi;
    reg [31:0] dimg [0:4095];
    reg tracing;
    initial begin
        if (!$value$plusargs("imem=%s", imem_file)) imem_file = "imem.hex";
        if (!$value$plusargs("dmem=%s", dmem_file)) dmem_file = "dmem.hex";
        if (!$value$plusargs("max_cycles=%d", max_cycles)) max_cycles = 2_000_000;
        $readmemh(imem_file, dut.imem);
        $readmemh(dmem_file, dimg);              // 32-bit words -> four byte lanes
        for (wi = 0; wi < 4096; wi = wi + 1) begin
            dut.dmem0[wi] = dimg[wi][7:0];
            dut.dmem1[wi] = dimg[wi][15:8];
            dut.dmem2[wi] = dimg[wi][23:16];
            dut.dmem3[wi] = dimg[wi][31:24];
        end
        tracing = $value$plusargs("trace=%s", trace_file);
        if (tracing) begin
            tf = $fopen(trace_file, "w");
            $fwrite(tf, "cycle,id_valid,id_pc,ex_valid,ex_pc,mem_valid,mem_pc,wb_valid,wb_pc,stall,flush,fwd_a,fwd_b\n");
        end
        if ($value$plusargs("vcd=%s", vcd_file)) begin
            $dumpfile(vcd_file);
            $dumpvars(0, tb_soc);
        end
        repeat (4) @(posedge clk);
        rst = 0;
    end

    // ---------------------------------------------------------------- UART receiver
    localparam BIT = 10;
    integer k;
    reg [7:0] ch;
    initial begin
        forever begin
            @(negedge txd);
            if (!rst) begin
                repeat (BIT / 2) @(posedge clk);          // middle of the start bit
                for (k = 0; k < 8; k = k + 1) begin
                    repeat (BIT) @(posedge clk);
                    ch[k] = txd;
                end
                repeat (BIT) @(posedge clk);              // stop bit
                if (ch != 8'h0d) $write("%c", ch);
            end
        end
    end

    // ---------------------------------------------------------------- monitor
    initial cycles = 0;
    always @(posedge clk) if (!rst) begin
        cycles = cycles + 1;
        if (tracing)
            $fwrite(tf, "%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d\n", cycles,
                    dut.core.dbg_valid[0], dut.core.dbg_pc_id, dut.core.dbg_valid[1], dut.core.dbg_pc_ex,
                    dut.core.dbg_valid[2], dut.core.dbg_pc_mem, dut.core.dbg_valid[3], dut.core.dbg_pc_wb,
                    dut.core.dbg_stall, dut.core.dbg_flush, dut.core.dbg_fwd_a, dut.core.dbg_fwd_b);
        if (tohost_valid) begin
            repeat (200) @(posedge clk);                  // let the UART drain
            if (tohost == 1)
                $display("\n*** PASS *** cycles=%0d instret=%0d", dut.cycle, dut.instret);
            else
                $display("\n*** FAIL *** tohost=%0d (test/exit code %0d) cycles=%0d", tohost, tohost >> 1, dut.cycle);
            if (tracing) $fclose(tf);
            $finish;
        end
        if (cycles >= max_cycles) begin
            $display("\n*** TIMEOUT *** after %0d cycles, pc_id=%h", cycles, dut.core.dbg_pc_id);
            $finish;
        end
    end
endmodule
