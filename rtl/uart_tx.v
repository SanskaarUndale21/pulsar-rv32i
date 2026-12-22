// 8N1 UART transmitter. Write `data` with `start` high for one cycle while !busy.
`default_nettype none
module uart_tx #(
    parameter CLK_HZ = 50_000_000,
    parameter BAUD   = 115_200
) (
    input  wire       clk,
    input  wire       rst,
    input  wire       start,
    input  wire [7:0] data,
    output reg        tx,
    output wire       busy
);
    localparam integer DIV  = CLK_HZ / BAUD;
    localparam integer CW   = $clog2(DIV);
    localparam integer LAST_I = DIV - 1;
    localparam [CW-1:0] LAST = LAST_I[CW-1:0];
    reg [CW-1:0] cnt;
    reg [3:0] bitn;          // 0 = idle, 1..10 = start, 8 data, stop
    reg [9:0] frame;
    assign busy = (bitn != 0);

    always @(posedge clk) begin
        if (rst) begin
            tx <= 1'b1; bitn <= 0; cnt <= 0;
        end else if (bitn == 0) begin
            if (start) begin
                frame <= {1'b1, data, 1'b0};      // stop, data (LSB first), start
                bitn  <= 4'd1;
                cnt   <= 0;
                tx    <= 1'b0;
            end
        end else if (cnt == LAST) begin
            cnt <= 0;
            if (bitn == 4'd10) begin
                bitn <= 0;
                tx   <= 1'b1;
            end else begin
                tx   <= frame[bitn];
                bitn <= bitn + 1'b1;
            end
        end else begin
            cnt <= cnt + 1'b1;
        end
    end
endmodule
