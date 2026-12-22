// Checks that no instruction after EBREAK changes architectural state.
`timescale 1ns / 1ps
`default_nettype none
module tb_halt;
    reg clk = 0, rst = 1;
    always #10 clk = ~clk;
    wire [9:0] ledr;
    wire halt;
    reg [1023:0] f;
    pulsar_soc #(.IMEM_HEX(""), .DMEM_HEX0(""), .DMEM_HEX1(""), .DMEM_HEX2(""), .DMEM_HEX3("")) dut (
        .clk(clk), .rst(rst), .sw(10'd0), .key(4'd0), .ledr(ledr), .hex(), .uart_txd(),
        .halt(halt), .tohost(), .tohost_valid());
    initial begin
        if (!$value$plusargs("imem=%s", f)) $finish;
        $readmemh(f, dut.imem);
        repeat (4) @(posedge clk);
        #1 rst = 0;
        repeat (60) @(posedge clk);
        if (halt && ledr == 10'h155) $display("*** PASS *** halted, LEDR=%h", ledr);
        else                         $display("*** FAIL *** halt=%b LEDR=%h", halt, ledr);
        $finish;
    end
endmodule
