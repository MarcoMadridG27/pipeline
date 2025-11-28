`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 14.11.2025 14:05:58
// Design Name: 
// Module Name: dff_a
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module dff4_datapath(
    input  wire        clk,
    input  wire        reset,
    input  wire        en,
    input  wire        clr,
    input  wire [31:0] d0,
    input  wire [31:0] d1,
    input  wire [31:0] d2,
    output reg  [31:0] q0,
    output reg  [31:0] q1,
    output reg  [31:0] q2
);

    always @(posedge clk or posedge reset or posedge clr) begin
        if (reset || clr) begin
            q0 <= 32'b0;
            q1 <= 32'b0;
            q2 <= 32'b0;
        end 
        else if (en) begin
            q0 <= d0;
            q1 <= d1;
            q2 <= d2;
        end
    end
endmodule

module dff5_datapath(
    input  wire        clk,
    input  wire        reset,
    input  wire        clr,      // ✅ Clear síncrono (FlushE)
    input  wire        en,       // ✅ Enable
    input  wire [31:0] d0, d1, d2, d4, d5, d8,
    input  wire [4:0]  d3, d6, d7,
    output reg  [31:0] q0, q1, q2, q4, q5, q8,
    output reg  [4:0]  q3, q6, q7
);
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            q0 <= 0; q1 <= 0; q2 <= 0; q3 <= 0; q4 <= 0; q5 <= 0; q6 <= 0; q7 <= 0; q8 <= 0;
        end 
        else if (clr) begin
            q0 <= 0; q1 <= 0; q2 <= 0; q3 <= 0; q4 <= 0; q5 <= 0; q6 <= 0; q7 <= 0; q8 <= 0;
        end
        else if (en) begin
            q0 <= d0; q1 <= d1; q2 <= d2; q3 <= d3; q4 <= d4; q5 <= d5; q6 <= d6; q7 <= d7; q8 <= d8;
        end
   
        // Si en=0: mantiene el valor (stall)
    end
endmodule
module dff6_datapath(
    input  wire        clk,
    
    input  wire        clr, // AGREGADO PARA FLUSH_M
    input  wire        reset,
    input  wire [31:0] d0,
    input  wire [31:0] d1,
    input  wire [4:0]  d2,
    input  wire [31:0] d3,
    input wire [31:0] d4,
    input  wire        d5, // FPUStartE (NUEVO)
    
    
    output reg  [31:0] q0,
    output reg  [31:0] q1,
    output reg  [4:0]  q2,
    output reg  [31:0] q3,
    output reg [31:0] q4,
    
    output reg         q5  // FPUStartM (NUEVO)
);
    always @(posedge clk or posedge reset) begin
        if (reset || clr) begin
            q0 <= 0; q1 <= 0; q2 <= 0; q3 <= 0; q4 <= 0; q5 <= 0;
        end else begin
            q0 <= d0; q1 <= d1; q2 <= d2; q3 <= d3; q4 <= d4; q5 <= d5;
        end
    end
endmodule

module dff7_datapath(
    input  wire        clk,
    input  wire        reset,
    input  wire [31:0] d0,
    input  wire [31:0] d1,
    input  wire [4:0]  d2,
    input  wire [31:0] d3,
        input  wire [31:0] d4,

    output reg  [31:0] q0,
    output reg  [31:0] q1,
    output reg  [4:0]  q2,
    output reg  [31:0] q3,
    output  reg [31:0] q4
);
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            q0 <= 0;
            q1 <= 0;
            q2 <= 0;
            q3 <= 0;
            q4 <= 0;
        end else begin
            q0 <= d0;
            q1 <= d1;
            q2 <= d2;
            q3 <= d3;
            q4 <= d4;
        end
    end
endmodule