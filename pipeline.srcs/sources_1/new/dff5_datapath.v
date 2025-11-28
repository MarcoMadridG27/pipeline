`timescale 1ns / 1ps

module dff5_datapath (
    input clk, reset, en, clr,
    input [31:0] d0,
    input [31:0] d1,
    input [31:0] d2,
    output reg [31:0] q0,
    output reg [31:0] q1,
    output reg [31:0] q2
);

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            q0 <= 32'b0;
            q1 <= 32'b0;
            q2 <= 32'b0;
        end else if (clr) begin
            q0 <= 32'b0;
            q1 <= 32'b0;
            q2 <= 32'b0;
        end else if (en) begin
            q0 <= d0;
            q1 <= d1;
            q2 <= d2;
        end
        // else mantiene valor anterior (stall)
    end
endmodule