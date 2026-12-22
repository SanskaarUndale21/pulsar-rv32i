/*
 * Pulsar SoC: core + 16 KB instruction RAM + 16 KB data RAM + memory-mapped I/O
 *
 *   0x0000_0000  IMEM  16 KB  (program, initialised from imem.hex)
 *   0x0001_0000  DMEM  16 KB  (data/stack, initialised from dmem_b0..b3.hex byte lanes)
 *   0x8000_0000  MMIO
 *       +0x00 LEDR     (rw)  10 red LEDs
 *       +0x04 HEX      (rw)  24 bits = 6 hex digits on the 7-segment displays
 *       +0x08 SW       (r)   10 slide switches
 *       +0x0C KEY      (r)   push buttons (1 = pressed)
 *       +0x10 UART_TX  (w)   send a byte
 *       +0x14 UART_ST  (r)   bit0 = transmitter busy
 *       +0x18 CYCLE    (r)   clock cycles since reset
 *       +0x1C INSTRET  (r)   instructions retired since reset
 *       +0x20 TOHOST   (w)   simulation: test result / exit code
 */
`default_nettype none

module pulsar_soc #(
    parameter IMEM_HEX = "imem.hex",
    parameter DMEM_HEX0 = "dmem_b0.hex",   // byte lanes of the data image
    parameter DMEM_HEX1 = "dmem_b1.hex",
    parameter DMEM_HEX2 = "dmem_b2.hex",
    parameter DMEM_HEX3 = "dmem_b3.hex",
    parameter CLK_HZ   = 50_000_000,
    parameter BAUD     = 115_200
) (
    input  wire        clk,
    input  wire        rst,
    input  wire [9:0]  sw,
    input  wire [3:0]  key,
    output reg  [9:0]  ledr,
    output reg  [23:0] hex,
    output wire        uart_txd,
    output wire        halt,
    output reg  [31:0] tohost,
    output reg         tohost_valid
);
    localparam WORDS = 4096;      // 16 KB each

    wire [31:0] imem_addr, imem_rdata;
    wire [31:0] dmem_addr, dmem_wdata, dmem_rdata;
    wire [3:0]  dmem_wstrb;
    wire        dmem_re, retire;

    pulsar_core core (
        .clk(clk), .rst(rst),
        .imem_addr(imem_addr), .imem_rdata(imem_rdata),
        .dmem_addr(dmem_addr), .dmem_wdata(dmem_wdata), .dmem_wstrb(dmem_wstrb),
        .dmem_re(dmem_re), .dmem_rdata(dmem_rdata),
        .halt(halt), .retire(retire),
        .dbg_pc_id(), .dbg_pc_ex(), .dbg_pc_mem(), .dbg_pc_wb(), .dbg_valid(),
        .dbg_stall(), .dbg_flush(), .dbg_fwd_a(), .dbg_fwd_b()
    );

    // ------------------------------------------------------------ instruction RAM
    reg [31:0] imem [0:WORDS-1];
    reg [31:0] imem_q;
    initial if (IMEM_HEX != "") $readmemh(IMEM_HEX, imem);
    always @(posedge clk) imem_q <= imem[imem_addr[13:2]];
    assign imem_rdata = imem_q;

    // ------------------------------------------------------------ data RAM
    // Four 8-bit lanes, one write enable each: maps cleanly onto FPGA block RAM.
    wire is_dmem = (dmem_addr[31:16] == 16'h0001);
    wire is_mmio = dmem_addr[31];
    wire [11:0] dw = dmem_addr[13:2];
    reg [7:0] dmem0 [0:WORDS-1];
    reg [7:0] dmem1 [0:WORDS-1];
    reg [7:0] dmem2 [0:WORDS-1];
    reg [7:0] dmem3 [0:WORDS-1];
    reg [7:0] dq0, dq1, dq2, dq3;
    initial begin
        if (DMEM_HEX0 != "") $readmemh(DMEM_HEX0, dmem0);
        if (DMEM_HEX1 != "") $readmemh(DMEM_HEX1, dmem1);
        if (DMEM_HEX2 != "") $readmemh(DMEM_HEX2, dmem2);
        if (DMEM_HEX3 != "") $readmemh(DMEM_HEX3, dmem3);
    end
    always @(posedge clk) begin
        if (is_dmem && dmem_wstrb[0]) dmem0[dw] <= dmem_wdata[7:0];
        dq0 <= dmem0[dw];
    end
    always @(posedge clk) begin
        if (is_dmem && dmem_wstrb[1]) dmem1[dw] <= dmem_wdata[15:8];
        dq1 <= dmem1[dw];
    end
    always @(posedge clk) begin
        if (is_dmem && dmem_wstrb[2]) dmem2[dw] <= dmem_wdata[23:16];
        dq2 <= dmem2[dw];
    end
    always @(posedge clk) begin
        if (is_dmem && dmem_wstrb[3]) dmem3[dw] <= dmem_wdata[31:24];
        dq3 <= dmem3[dw];
    end
    wire [31:0] dmem_q = {dq3, dq2, dq1, dq0};

    // ------------------------------------------------------------ MMIO
    reg [31:0] cycle, instret;
    reg [31:0] mmio_q;
    reg        sel_mmio;
    wire       uart_busy;
    wire       mmio_we = is_mmio && (dmem_wstrb != 4'b0000);
    wire [5:0] reg_off = dmem_addr[7:2];
    wire       uart_start = mmio_we && reg_off == 6'h04 && !uart_busy;

    uart_tx #(.CLK_HZ(CLK_HZ), .BAUD(BAUD)) u_uart (
        .clk(clk), .rst(rst), .start(uart_start), .data(dmem_wdata[7:0]),
        .tx(uart_txd), .busy(uart_busy)
    );

    always @(posedge clk) begin
        if (rst) begin
            ledr <= 10'd0; hex <= 24'd0; cycle <= 32'd0; instret <= 32'd0;
            tohost <= 32'd0; tohost_valid <= 1'b0;
        end else begin
            cycle <= cycle + 1'b1;
            if (retire) instret <= instret + 1'b1;
            if (mmio_we) begin
                case (reg_off)
                    6'h00: ledr <= dmem_wdata[9:0];
                    6'h01: hex  <= dmem_wdata[23:0];
                    6'h08: begin tohost <= dmem_wdata; tohost_valid <= 1'b1; end
                    default: ;
                endcase
            end
        end
        sel_mmio <= is_mmio;
        case (reg_off)
            6'h00: mmio_q <= {22'd0, ledr};
            6'h01: mmio_q <= {8'd0, hex};
            6'h02: mmio_q <= {22'd0, sw};
            6'h03: mmio_q <= {28'd0, key};
            6'h05: mmio_q <= {31'd0, uart_busy};
            6'h06: mmio_q <= cycle;
            6'h07: mmio_q <= instret;
            default: mmio_q <= 32'd0;
        endcase
    end

    assign dmem_rdata = sel_mmio ? mmio_q : dmem_q;

    wire _unused = &{dmem_re, imem_addr[31:14], imem_addr[1:0], 1'b0};
endmodule
