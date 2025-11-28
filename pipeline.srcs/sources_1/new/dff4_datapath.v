`timescale 1ns / 1ps

module dff4_datapath (
    input clk, reset, en,
    input [31:0] d,
    output reg [31:0] q
);

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            q <= 32'b0;
        end else if (en) begin
            q <= d;
        end
        // else mantiene valor anterior (stall)
    end
endmodule
