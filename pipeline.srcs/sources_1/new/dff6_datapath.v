`timescale 1ns / 1ps

module dff6_datapath (
    input clk, reset, clr,
    input [31:0] d0, // ALUResultE
    input [31:0] d1, // WriteDataE
    input [4:0]  d2, // RdE
    input [31:0] d3, // PCPlus4E
    input [31:0] d4, // InstrE
    input        d5, // FPUStartE
    
    output reg [31:0] q0,
    output reg [31:0] q1,
    output reg [4:0]  q2,
    output reg [31:0] q3,
    output reg [31:0] q4,
    output reg        q5
);

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            q0 <= 32'b0; q1 <= 32'b0; q2 <= 5'b0; q3 <= 32'b0; q4 <= 32'b0; q5 <= 1'b0;
        end else if (clr) begin
            q0 <= 32'b0; q1 <= 32'b0; q2 <= 5'b0; q3 <= 32'b0; q4 <= 32'b0; q5 <= 1'b0;
        end else begin
            q0 <= d0; q1 <= d1; q2 <= d2; q3 <= d3; q4 <= d4; q5 <= d5;
        end
    end
endmodule