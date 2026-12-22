/*
 * Terasic DE0-CV (Cyclone V 5CEBA4F23C7) top level for the Pulsar SoC
 *   CLOCK_50      50 MHz system clock
 *   RESET_N       board reset button
 *   KEY[3:0]      push buttons (active low on the board, inverted here)
 *   SW[9:0]       slide switches        LEDR[9:0]  red LEDs
 *   HEX0..HEX5    7-segment displays    GPIO_0[0]  UART TX, 115200 8N1 (3.3 V)
 */
`default_nettype none
module de0cv_top (
    input  wire       CLOCK_50,
    input  wire       RESET_N,
    input  wire [3:0] KEY,
    input  wire [9:0] SW,
    output wire [9:0] LEDR,
    output wire [6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5,
    inout  wire [35:0] GPIO_0
);
    // synchronise the asynchronous reset button
    reg [2:0] rst_sync = 3'b111;
    always @(posedge CLOCK_50) rst_sync <= {rst_sync[1:0], ~RESET_N};
    wire rst = rst_sync[2];

    wire [23:0] hex;
    wire        txd;

    pulsar_soc #(.IMEM_HEX("imem.hex"), .CLK_HZ(50_000_000), .BAUD(115_200)) soc (
        .clk(CLOCK_50), .rst(rst), .sw(SW), .key(~KEY),
        .ledr(LEDR), .hex(hex), .uart_txd(txd), .halt(), .tohost(), .tohost_valid());

    hex7seg h0 (.d(hex[3:0]),   .seg(HEX0));
    hex7seg h1 (.d(hex[7:4]),   .seg(HEX1));
    hex7seg h2 (.d(hex[11:8]),  .seg(HEX2));
    hex7seg h3 (.d(hex[15:12]), .seg(HEX3));
    hex7seg h4 (.d(hex[19:16]), .seg(HEX4));
    hex7seg h5 (.d(hex[23:20]), .seg(HEX5));

    assign GPIO_0[0]    = txd;
    assign GPIO_0[35:1] = {35{1'bz}};
endmodule
