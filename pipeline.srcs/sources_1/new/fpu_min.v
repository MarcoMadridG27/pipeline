`timescale 1ns / 1ps

module fpu_min(
  input         clk, rst, start,
  input  [31:0] a, b,
  output reg [31:0] y,
  output reg [4:0]  flags, // <--- PUERTO AGREGADO
  output reg        valid
);

  // 1. Desempaquetar
  wire sa = a[31];
  wire sb = b[31];
  wire [30:0] mag_a = a[30:0]; 
  wire [30:0] mag_b = b[30:0];

  wire a_is_nan = (a[30:23] == 8'hFF) && (a[22:0] != 0);
  wire b_is_nan = (b[30:23] == 8'hFF) && (b[22:0] != 0);

  // Lógica de comparación para MIN
  wire mag_a_lt_b = (mag_a < mag_b); 
  wire mag_a_gt_b = (mag_a > mag_b);
  
  reg a_is_smaller;
  // Flag de Operación Inválida si hay NaNs (Opcional, aquí lo calculamos)
  wire invalid_op = a_is_nan | b_is_nan; 

  always @(*) begin
    if (a_is_nan) a_is_smaller = 1'b0; 
    else if (b_is_nan) a_is_smaller = 1'b1;
    else begin
      if (sa != sb) a_is_smaller = sa; // Si signos distintos, el negativo (1) es menor
      else begin
        if (sa == 1'b0) a_is_smaller = mag_a_lt_b; // Positivos: gana menor magnitud
        else a_is_smaller = mag_a_gt_b;            // Negativos: gana mayor magnitud
      end
    end
  end

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      y <= 32'd0;
      flags <= 5'd0;       // Reset flags
      valid <= 1'b0;
    end else if (start) begin
      y <= a_is_smaller ? a : b;
      // Flags: {NV, DZ, OF, UF, NX}
      // Max/Min no genera OF/UF. Podría generar NV (Invalid) si hay NaNs.
      // Aquí ponemos bit 4 (NV) si hay NaN, el resto 0.
      flags <= {invalid_op, 4'b0000}; 
      valid <= 1'b1;
    end else begin
      valid <= 1'b0;
    end
  end

endmodule