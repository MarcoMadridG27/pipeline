`timescale 1ns / 1ps

module dff6_datapath (
    input clk, reset, clr,
    input [31:0] d0,
    input [31:0] d1,
    input [31:0] d2,
    input [4:0] d3,
    input [4:0] d4,
    input [4:0] d5,
    input [31:0] d6,
    input [31:0] d7,
    output reg [31:0] q0,
    output reg [31:0] q1,
    output reg [31:0] q2,
    output reg [4:0] q3,
    output reg [4:0] q4,
    output reg [4:0] q5,
    output reg [31:0] q6,
    output reg [31:0] q7
);

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            q0 <= 32'b0;
            q1 <= 32'b0;
            q2 <= 32'b0;
            q3 <= 5'b0;
            q4 <= 5'b0;
            q5 <= 5'b0;
            q6 <= 32'b0;
            q7 <= 32'b0;
        end else if (clr) begin
            q0 <= 32'b0;
            q1 <= 32'b0;
            q2 <= 32'b0;
            q3 <= 5'b0;
            q4 <= 5'b0;
            q5 <= 5'b0;
            q6 <= 32'b0;
            q7 <= 32'b0;
        end else begin
            q0 <= d0;
            q1 <= d1;
            q2 <= d2;
            q3 <= d3;
            q4 <= d4;
            q5 <= d5;
            q6 <= d6;
            q7 <= d7;
        end
    end
endmodule