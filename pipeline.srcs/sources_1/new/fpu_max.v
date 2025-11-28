`timescale 1ns / 1ps

module fpu_max(
  input         clk, rst, start,
  input  [31:0] a, b,
  output reg [31:0] y,
  output reg [4:0]  flags, // <--- PUERTO AGREGADO
  output reg        valid
);

  wire sa = a[31];
  wire sb = b[31];
  wire [30:0] mag_a = a[30:0]; 
  wire [30:0] mag_b = b[30:0];

  wire a_is_nan = (a[30:23] == 8'hFF) && (a[22:0] != 0);
  wire b_is_nan = (b[30:23] == 8'hFF) && (b[22:0] != 0);
  
  wire mag_a_gt_b = (mag_a > mag_b);
  wire invalid_op = a_is_nan | b_is_nan; 
  
  reg a_is_greater;

  always @(*) begin
    if (a_is_nan) a_is_greater = 1'b0; 
    else if (b_is_nan) a_is_greater = 1'b1;
    else begin
      if (sa != sb) a_is_greater = (sb == 1'b1); 
      else begin
        if (sa == 1'b0) a_is_greater = mag_a_gt_b;
        else a_is_greater = !mag_a_gt_b;
      end
    end
  end

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      y <= 32'd0;
      flags <= 5'd0;
      valid <= 1'b0;
    end else if (start) begin
      y <= a_is_greater ? a : b;
      // Flags: {NV, DZ, OF, UF, NX}
      flags <= {invalid_op, 4'b0000};
      valid <= 1'b1;
    end else begin
      valid <= 1'b0;
    end
  end

endmodule