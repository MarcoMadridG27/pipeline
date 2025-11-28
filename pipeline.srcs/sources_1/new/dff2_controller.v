`timescale 1ns / 1ps


module dff2_controller (
    input clk, reset,
    input clr,
    input [0:0] d0,
    input [1:0] d1,
    input [0:0] d2,
    output reg [0:0] q0,
    output reg [1:0] q1,
    output reg [0:0] q2
);

always @(posedge clk or posedge reset) begin
        if (reset) begin
            q0 <= 0; q1 <= 0; q2 <= 0;
        end else if (clr) begin // Insertar burbuja en etapa Memory
            q0 <= 0; q1 <= 0; q2 <= 0;
        end else begin
            q0 <= d0; q1 <= d1; q2 <= d2;
        end
    end
endmodule