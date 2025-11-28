`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 26.11.2025 13:31:11
// Design Name: 
// Module Name: fpu_module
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
module fp_core32(
  input         clk, rst, start,
  input  [2:0]  op,       // 000 add, 001 sub, 010 mul, 011 div
  input  [31:0] a, b,
  output [31:0] result,
  output [4:0]  flags,    // {NV, DZ, OF, UF, NX}
  output        valid_out
);
  // Desempaquetado
  wire sa = a[31], sb = b[31];
  wire [7:0] ea = a[30:23], eb = b[30:23];
  wire [22:0] fa = a[22:0], fb = b[22:0];

  // Predicados
  wire a_is_nan = (ea==8'hFF) && (fa!=0);
  wire b_is_nan = (eb==8'hFF) && (fb!=0);
  wire a_is_inf = (ea==8'hFF) && (fa==0);
  wire b_is_inf = (eb==8'hFF) && (fb==0);
  wire a_is_zero= (ea==8'h00) && (fa==0);
  wire b_is_zero= (eb==8'h00) && (fb==0);

  // 1. DETECCION CASOS ESPECIALES
  reg [31:0] special_res_comb;
  reg [4:0]  special_flags_comb;
  reg        take_special;

  always @* begin
    take_special       = 1'b0;
    special_res_comb   = 32'h7FC0_0000; 
    special_flags_comb = 5'b00000;

    if (a_is_nan || b_is_nan) begin // Si ambos son NAN
      take_special = 1'b1; special_flags_comb = 5'b10000; 
    end
    else if (op==3'b011 && b_is_zero) begin // Si es division y b es 0 
      take_special = 1'b1; special_res_comb = {sa^sb, 8'hFF, 23'd0}; special_flags_comb = 5'b01000;
    end
    else if ((a_is_inf && b_is_zero) || (a_is_zero && b_is_inf)) begin // a = inf b = 0, o viceversa = NAN
      if (op==3'b010) begin take_special = 1'b1; special_flags_comb = 5'b10000; end
    end
    else if (a_is_inf || b_is_inf) begin // si a = inf || b = inf
      if (op==3'b010) begin // se resta
        take_special = 1'b1; special_res_comb = {sa^sb, 8'hFF, 23'd0};
      end
      else if (op==3'b000 || op==3'b001) begin 
        if (a_is_inf && b_is_inf && (sa ^ sb) == (op==3'b001 ? 1'b0 : 1'b1)) begin
          take_special = 1'b1; special_flags_comb = 5'b10000;
        end else begin
          take_special = 1'b1; special_res_comb = a_is_inf ? {sa,8'hFF,23'd0} : {sb,8'hFF,23'd0};
        end
      end
    end
  end

  // =========================================================
  // MEMORIA DE OPERACION (NUEVO)
  // =========================================================
  // Necesitamos guardar qué operación estamos haciendo, porque 'op'
  // puede cambiar (ir a 0) mientras la FPU calcula.
  reg [2:0] op_stored;
  
  always @(posedge clk or posedge rst) begin
      if (rst) begin
          op_stored <= 3'b0;
      end else if (start) begin
          op_stored <= op; // Guardamos la operación al inicio
      end
  end

  // 2. REGISTRO ESPECIAL
  reg [31:0] special_res_reg;
  reg [4:0]  special_flags_reg;
  reg        special_valid_reg;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      special_valid_reg <= 1'b0;
      special_res_reg   <= 32'd0;
      special_flags_reg <= 5'd0;
    end else if (start && take_special) begin
      special_valid_reg <= 1'b1;
      special_res_reg   <= special_res_comb;
      special_flags_reg <= special_flags_comb;
    end else begin
      special_valid_reg <= 1'b0;
    end
  end

  // 3. MODULOS NORMALES
  wire [31:0] add_res, sub_res, mul_res, div_res, max_res, min_res;
  wire [4:0]  add_flg, sub_flg, mul_flg, div_flg, max_flag, min_flag;
  wire        add_v,   sub_v,   mul_v,   div_v, max_v, min_v;

  wire start_normal = start & ~take_special;

  fp_addsub_rne u_add (.clk(clk),.rst(rst),.start(start_normal),.sub(1'b0), .a(a),.b(b),.y(add_res),.flags(add_flg),.valid(add_v));
  fp_addsub_rne u_sub (.clk(clk),.rst(rst),.start(start_normal),.sub(1'b1), .a(a),.b(b),.y(sub_res),.flags(sub_flg),.valid(sub_v));
  fp_mul_rne    u_mul (.clk(clk),.rst(rst),.start(start_normal),           .a(a),.b(b),.y(mul_res),.flags(mul_flg),.valid(mul_v));
  fp_div_rne    u_div (.clk(clk),.rst(rst),.start(start_normal),           .a(a),.b(b),.y(div_res),.flags(div_flg),.valid(div_v));
  fpu_max    u_max (.clk(clk),.rst(rst),.start(start_normal),           .a(a),.b(b),.y(max_res),.flags(max_flag),.valid(max_v));
  fpu_min    u_min (.clk(clk),.rst(rst),.start(start_normal),           .a(a),.b(b),.y(min_res),.flags(min_flag),.valid(min_v));

  // 4. MUX SALIDA
  reg [31:0] y_r;
  reg [4:0]  f_r;
  reg        v_r;

  always @* begin
    if (special_valid_reg) begin
        y_r = special_res_reg; f_r = special_flags_reg; v_r = 1'b1;
    end else begin
        // CORRECCION: Usamos 'op_stored' en lugar de 'op' directo
        // para evitar errores si 'op' cambia durante el cálculo.
        case (op_stored)
          3'b000: begin y_r = add_res; f_r = add_flg; v_r = add_v; end
          3'b001: begin y_r = sub_res; f_r = sub_flg; v_r = sub_v; end
          3'b010: begin y_r = mul_res; f_r = mul_flg; v_r = mul_v; end
          3'b011: begin y_r = div_res; f_r = div_flg; v_r = div_v; end
          3'b100: begin y_r = min_res; f_r = min_flag; v_r = min_v; end
          3'b101: begin y_r = max_res; f_r = max_flag; v_r = max_v; end
          default: begin y_r=32'd0; f_r=5'd0; v_r=1'b0; end
        endcase
    end
  end

  assign result    = y_r;
  assign flags     = f_r;
  assign valid_out = v_r;

  // ===== DEBUGGING BLOCK (Solo simulación) =====
  always @(posedge clk) begin
      // Solo imprimir si hay un start o si esperamos un valid
      if (start || valid_out || add_v || sub_v || mul_v || div_v) begin
          $display("[FPU_CORE] Time=%0t | Rst=%b | StartIn=%b | OpIn=%b | OpStored=%b", $time, rst, start, op, op_stored);
          $display("           TakeSpecial=%b | ValidOut=%b", take_special, valid_out);
          $display("           SubMods Valid: Add=%b Sub=%b Mul=%b Div=%b", add_v, sub_v, mul_v, div_v);
      end
  end
  // =============================================

endmodule