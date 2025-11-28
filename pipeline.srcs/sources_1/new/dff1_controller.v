`timescale 1ns / 1ps

module dff1_controller (
    input clk, reset,
    input clr,              // Clear síncrono (FlushE)
    input en,               // ENABLE (Nuevo: Para StallE)
    input [0:0] d0, d2, d3, d4, d6,
    input [1:0] d1,
    input [2:0] d5,
    
    input       d7, // FPUStartD
    input [2:0] d8, // FPUControlD
    output reg [0:0] q0, q2, q3, q4, q6,
    output reg [1:0] q1,
    output reg [2:0] q5,
    // NUEVOS OUTPUTS FPU
    output reg       q7, // FPUStartE
    output reg [2:0] q8  // FPUControlE
);
    always @(posedge clk or posedge reset) begin  // ✅ Solo reset asíncrono
        if (reset) begin
            q0 <= 0; q1 <= 0; q2 <= 0; q3 <= 0; q4 <= 0; q5 <= 0; q6 <= 0; q7 <= 0; q8 <= 0;
        end 
        else if (clr) begin               // Flush tiene prioridad sobre Enable
            q0 <= 0; q1 <= 0; q2 <= 0; q3 <= 0; q4 <= 0; q5 <= 0; q6 <= 0; q7 <= 0; q8 <= 0;
        end
        else if (en) begin                // Solo actualiza si Enable es 1
            q0 <= d0; q1 <= d1; q2 <= d2; q3 <= d3; q4 <= d4; q5 <= d5; q6 <= d6; q7 <= d7; q8 <= d8;
        end
    end
endmodule