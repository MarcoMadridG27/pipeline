`timescale 1ns / 1ps

module dff5_datapath (
    input clk, reset, en, clr,
    input [31:0] d0, d1, d2,
    input [4:0]  d3, // RdD
    input [31:0] d4, d5,
    input [4:0]  d6, d7, // Rs1D, Rs2D
    input [31:0] d8, // InstrD
    
    output reg [31:0] q0, q1, q2,
    output reg [4:0]  q3,
    output reg [31:0] q4, q5,
    output reg [4:0]  q6, q7,
    output reg [31:0] q8
);

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            q0 <= 32'b0; q1 <= 32'b0; q2 <= 32'b0;
            q3 <= 5'b0;
            q4 <= 32'b0; q5 <= 32'b0;
            q6 <= 5'b0; q7 <= 5'b0;
            q8 <= 32'b0;
        end else if (clr) begin
            q0 <= 32'b0; q1 <= 32'b0; q2 <= 32'b0;
            q3 <= 5'b0;
            q4 <= 32'b0; q5 <= 32'b0;
            q6 <= 5'b0; q7 <= 5'b0;
            q8 <= 32'b0;
        end else if (en) begin
            q0 <= d0; q1 <= d1; q2 <= d2;
            q3 <= d3;
            q4 <= d4; q5 <= d5;
            q6 <= d6; q7 <= d7;
            q8 <= d8;
        end
    end
endmodule