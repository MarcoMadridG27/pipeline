`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 26.11.2025 12:03:29
// Design Name: 
// Module Name: fpu_modules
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



// ============================================================================
// FILE: fpu_modules.v
// ============================================================================
module fp_addsub_rne(
  input         clk, rst, start,
  input         sub,            // 0=ADD, 1=SUB  (y = a + (-1)^sub b)
  input  [31:0] a, b,
  output reg [31:0] y,
  output reg [4:0]  flags,      // {NV,DZ,OF,UF,NX}
  output reg        valid
);
  // Unpack
  wire sa=a[31]; wire [7:0] ea=a[30:23]; wire [22:0] fa=a[22:0];
  wire sb=b[31]; wire [7:0] eb=b[30:23]; wire [22:0] fb=b[22:0];

  // Efectivo signo de B en suma/resta
  wire sb_eff = sb ^ sub;

  // Añadir bit implícito (1 para normales, 0 para subnormales)
  wire a_den = (ea==8'd0);
  wire b_den = (eb==8'd0);
  wire [24:0] ma0 = {~a_den, fa, 1'b0}; // 1.mantisa + bit extra
  wire [24:0] mb0 = {~b_den, fb, 1'b0};

  // Alinear al mayor exponente
  wire [7:0] e_max = (ea>=eb)? ea : eb;
  wire [7:0] da = e_max - ea;
  wire [7:0] db = e_max - eb;

  wire [49:0] ma_sh = {ma0, 25'd0} >> da;
  wire [49:0] mb_sh = {mb0, 25'd0} >> db;

  // Suma/resta según signos efectivos
  wire same_sign = (sa == sb_eff);
  wire [50:0] sum_raw = same_sign ? ({1'b0,ma_sh} + {1'b0,mb_sh})
                                   : (ma_sh >= mb_sh ? ({1'b0,ma_sh} - {1'b0,mb_sh})
                                                     : ({1'b0,mb_sh} - {1'b0,ma_sh}));

  // Signo del resultado
  wire sign_out = same_sign ? sa : (ma_sh >= mb_sh ? sa : sb_eff);

  // Normalización usando priority encoder simplificado
  wire [7:0]  exp_norm;
  wire [26:0] mant_norm;
  
  // Detectar la posición del bit más significativo
  assign exp_norm = sum_raw[50] ? (e_max + 8'd1) :
                    sum_raw[49] ? e_max :
                    sum_raw[48] ? (e_max - 8'd1) :
                    sum_raw[47] ? (e_max - 8'd2) :
                    sum_raw[46] ? (e_max - 8'd3) :
                    sum_raw[45] ? (e_max - 8'd4) :
                    sum_raw[44] ? (e_max - 8'd5) :
                    sum_raw[43] ? (e_max - 8'd6) :
                    sum_raw[42] ? (e_max - 8'd7) :
                    sum_raw[41] ? (e_max - 8'd8) :
                    sum_raw[40] ? (e_max - 8'd9) :
                    sum_raw[39] ? (e_max - 8'd10) :
                    sum_raw[38] ? (e_max - 8'd11) :
                    sum_raw[37] ? (e_max - 8'd12) :
                    sum_raw[36] ? (e_max - 8'd13) :
                    sum_raw[35] ? (e_max - 8'd14) :
                    sum_raw[34] ? (e_max - 8'd15) :
                    sum_raw[33] ? (e_max - 8'd16) :
                    sum_raw[32] ? (e_max - 8'd17) :
                    sum_raw[31] ? (e_max - 8'd18) :
                    sum_raw[30] ? (e_max - 8'd19) :
                    sum_raw[29] ? (e_max - 8'd20) :
                    sum_raw[28] ? (e_max - 8'd21) :
                    sum_raw[27] ? (e_max - 8'd22) :
                    sum_raw[26] ? (e_max - 8'd23) :
                    sum_raw[25] ? (e_max - 8'd24) :
                    sum_raw[24] ? (e_max - 8'd25) : 8'd0;

  assign mant_norm = sum_raw[50] ? sum_raw[50:24] :
                     sum_raw[49] ? sum_raw[49:23] :
                     sum_raw[48] ? sum_raw[48:22] :
                     sum_raw[47] ? sum_raw[47:21] :
                     sum_raw[46] ? sum_raw[46:20] :
                     sum_raw[45] ? sum_raw[45:19] :
                     sum_raw[44] ? sum_raw[44:18] :
                     sum_raw[43] ? sum_raw[43:17] :
                     sum_raw[42] ? sum_raw[42:16] :
                     sum_raw[41] ? sum_raw[41:15] :
                     sum_raw[40] ? sum_raw[40:14] :
                     sum_raw[39] ? sum_raw[39:13] :
                     sum_raw[38] ? sum_raw[38:12] :
                     sum_raw[37] ? sum_raw[37:11] :
                     sum_raw[36] ? sum_raw[36:10] :
                     sum_raw[35] ? sum_raw[35:9] :
                     sum_raw[34] ? sum_raw[34:8] :
                     sum_raw[33] ? sum_raw[33:7] :
                     sum_raw[32] ? sum_raw[32:6] :
                     sum_raw[31] ? sum_raw[31:5] :
                     sum_raw[30] ? sum_raw[30:4] :
                     sum_raw[29] ? sum_raw[29:3] :
                     sum_raw[28] ? sum_raw[28:2] :
                     sum_raw[27] ? sum_raw[27:1] :
                     sum_raw[26] ? sum_raw[26:0] :
                     sum_raw[25] ? {sum_raw[25:0], 1'b0} :
                     sum_raw[24] ? {sum_raw[24:0], 2'b0} : 27'd0;

  // Round to nearest even
  wire [23:0] mant = mant_norm[26:3];   // Mantisa de 24 bits
  wire        G    = mant_norm[2];       // Guard
  wire        R    = mant_norm[1];       // Round
  wire        S    = mant_norm[0];       // Sticky
  wire        tie  = G & ~R & ~S;
  wire        incr = (G & (R|S)) | (tie & mant[0]);

  wire [24:0] mant_rounded = {1'b0, mant} + (incr ? 25'd1 : 25'd0);

  // Si el redondeo causa overflow en la mantisa
  wire [7:0]  exp_final = mant_rounded[24] ? (exp_norm + 8'd1) : exp_norm;
  wire [22:0] frac_final = mant_rounded[24] ? mant_rounded[23:1] : mant_rounded[22:0];

  // Flags
  wire NV = 1'b0;
  wire DZ = 1'b0;
  wire OF = (exp_final >= 8'hFF);
  wire UF = (exp_final == 8'h00) && (|frac_final);
  wire NX = (G|R|S) | OF | UF;

  // Empaquetar resultado
  wire [31:0] pack = { sign_out, exp_final, frac_final };

  // Registro de salida
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      y <= 32'd0;
      flags <= 5'd0;
      valid <= 1'b0;
    end else if (start) begin
      y <= pack;
      flags <= {NV, DZ, OF, UF, NX};
      valid <= 1'b1;
    end else begin
      valid <= 1'b0;
    end
  end
  
endmodule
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

  // Predicados estándar
  wire a_is_nan = (ea==8'hFF) && (fa!=0);
  wire b_is_nan = (eb==8'hFF) && (fb!=0);
  wire a_is_inf = (ea==8'hFF) && (fa==0);
  wire b_is_inf = (eb==8'hFF) && (fb==0);
  wire a_is_zero= (ea==8'h00) && (fa==0);
  wire b_is_zero= (eb==8'h00) && (fb==0);

  // Caso especial prioritario: NaN
  reg [31:0] special_res;
  reg [4:0]  special_flags;
  reg        take_special;

  always @* begin
    take_special  = 1'b0;
    special_res   = 32'h7FC0_0000; // QNaN canon
    special_flags = 5'b00000;

    if (a_is_nan || b_is_nan) begin
      take_special  = 1'b1;
      special_flags = 5'b10000; // NV por operación inválida con NaN quiet? (depende del caso)
    end
    else if (op==3'b011 && b_is_zero) begin
      // DIV y b=0  -> ±Inf, flag DZ
      take_special  = 1'b1;
      special_res   = {sa^sb, 8'hFF, 23'd0};
      special_flags = 5'b01000; // DZ
    end
    else if ((a_is_inf && b_is_zero) || (a_is_zero && b_is_inf)) begin
      // 0 * Inf, Inf * 0 -> NaN, NV
      if (op==3'b010) begin
        take_special  = 1'b1;
        special_res   = 32'h7FC0_0000;
        special_flags = 5'b10000; // NV
      end
    end
    else if (a_is_inf || b_is_inf) begin
      // add/sub/mul con infinito (salvo casos ya tratados)
      if (op==3'b010) begin // MUL
        take_special = 1'b1;
        special_res  = {sa^sb, 8'hFF, 23'd0};
      end
      else if (op==3'b000 || op==3'b001) begin // ADD/SUB
        // inf ± finito = inf, inf + (-inf) = NaN (NV)
        if (a_is_inf && b_is_inf && (sa ^ sb) == (op==3'b001 ? 1'b0 : 1'b1)) begin
          take_special  = 1'b1;
          special_res   = 32'h7FC00000; // inf - inf -> NaN
          special_flags = 5'b10000;
        end else begin
          take_special = 1'b1;
          special_res  = a_is_inf ? {sa,8'hFF,23'd0} : {sb,8'hFF,23'd0};
        end
      end
    end
  end

  // Operadores "normales"
  wire [31:0] add_res;  wire [4:0] add_flg;  wire add_v;
  wire [31:0] sub_res;  wire [4:0] sub_flg;  wire sub_v;
  wire [31:0] mul_res;  wire [4:0] mul_flg;  wire mul_v;
  wire [31:0] div_res;  wire [4:0] div_flg;  wire div_v;

  // Round mode fijo: nearest-even (RNE)
  fp_addsub_rne u_add (.clk(clk),.rst(rst),.start(start & ~take_special),.sub(1'b0),
                       .a(a),.b(b),.y(add_res),.flags(add_flg),.valid(add_v));
  fp_addsub_rne u_sub (.clk(clk),.rst(rst),.start(start & ~take_special),.sub(1'b1),
                       .a(a),.b(b),.y(sub_res),.flags(sub_flg),.valid(sub_v));
  fp_mul_rne    u_mul (.clk(clk),.rst(rst),.start(start & ~take_special),
                       .a(a),.b(b),.y(mul_res),.flags(mul_flg),.valid(mul_v));
  fp_div_rne    u_div (.clk(clk),.rst(rst),.start(start & ~take_special),
                       .a(a),.b(b),.y(div_res),.flags(div_flg),.valid(div_v));

  reg [31:0] y_r;
  reg [4:0]  f_r;
  reg        v_r;

  always @* begin
    if (take_special) begin
      y_r = special_res;
      f_r = special_flags;
      v_r = start; // listo inmediato (1 ciclo) si así lo deseas
    end else begin
      case (op)
        3'b000: begin y_r = add_res; f_r = add_flg; v_r = add_v; end
        3'b001: begin y_r = sub_res; f_r = sub_flg; v_r = sub_v; end
        3'b010: begin y_r = mul_res; f_r = mul_flg; v_r = mul_v; end
        3'b011: begin y_r = div_res; f_r = div_flg; v_r = div_v; end
        default: begin y_r=32'd0; f_r=5'd0; v_r=1'b1; end
      endcase
    end
  end

  assign result    = y_r;
  assign flags     = f_r;
  assign valid_out = v_r;

endmodule
module fp_div_rne(
  input clk, rst, start,
  input [31:0] a, b,
  output reg [31:0] y,
  output reg [4:0]  flags,    // {NV,DZ,OF,UF,NX}
  output reg        valid
);
  // Unpack
  wire sa=a[31]; wire [7:0] ea=a[30:23]; wire [22:0] fa=a[22:0];
  wire sb=b[31]; wire [7:0] eb=b[30:23]; wire [22:0] fb=b[22:0];

  // Denormales y mantisas con bit implícito (24 bits: 1.f)
  wire a_den = (ea==8'd0);
  wire b_den = (eb==8'd0);
  wire [23:0] ma = {~a_den, fa};
  wire [23:0] mb = {~b_den, fb};

  // Signo
  wire s = sa ^ sb;

  // Casos especiales básicos (div/0 se suele manejar arriba en fp_core32,
  // pero dejamos DZ defensivo aquí por si se llama directo).
  wire dz_local = ( (b_den && (fb==0)) );  // b == 0.0

  // Exponente base (con bias): (ea - eb + 127)
  // NOTA: esto ya está "biaseado" al formato final, y luego ajustamos por normalización/round
  wire signed [10:0] e_base = $signed({3'b0,ea}) - $signed({3'b0,eb}) + 11'sd127;

  // División fija:
  // Escalamos el dividendo para obtener de una sola vez 24 bits de mantisa + 3 GRS (=27 bits)
  // rango esperado de ma/mb ? [0.5, 2). Con <<26:
  //   - si ma/mb ? 1.0 -> cociente ? 2^26 (bit 26 = 1)
  //   - si ma/mb < 1.0 -> cociente ~ [2^25 .. <2^26) (bit 26 = 0) ? normalizar +1 bit
  //   - ma/mb no llega a 2.0 (porque mantisas ? [1,2)), así que no hay overflow por arriba
  wire [49:0] dividend = {ma, 26'd0};    // 24+26=50 bits
  wire [23:0] divisor  = mb;             // 24 bits (¡sin desplazar!)
  wire [49:0] q_full   = dividend / divisor;
  wire [23:0] r_full   = dividend % divisor;

  // Tomamos solo los 27 bits de interés (24 mant + 3 GRS)
  wire [26:0] q27 = q_full[26:0];

  // ¿Cociente tiene 1.xxxxxx (bit26=1) o 0.xxxxxx (bit26=0)?
  wire lead = q27[26];

  // Normalización:
  //  - lead=1 ? ya está en [1.0, 2.0). Mantisa+GRS = q27[26:0]
  //  - lead=0 ? está en [0.5, 1.0). Desplazar 1 a la izq y DECREMENTAR exponente
  wire [26:0] norm27   = lead ? q27           : {q27[25:0], 1'b0};
  wire signed [10:0] e_norm = lead ? e_base   : (e_base - 11'sd1);

  // Extraer mantisa(24) + GRS(3)
  wire [23:0] mant = norm27[26:3];  // [1].[22:0]
  wire        G    = norm27[2];
  wire        R    = norm27[1];
  wire        S    = norm27[0] | (|r_full); // residuo también indica inexacto
  // Round-to-nearest-even
  wire tie  = G & ~R & ~S;
  wire incr = (G & (R|S)) | (tie & mant[0]);
  wire [23:0] mant_r = mant + (incr ? 24'd1 : 24'd0);

  // Si se desborda la mantisa (10.xxxx), desplazamos y subimos exponente SOLO si aún no lo habíamos hecho
  reg [22:0] frac;
  reg signed [10:0] e_adj;
  always @* begin
    if (mant_r[23] && ~lead) begin
      // Caso 0.xxxxx que redondeó a 1.xxxxx ? se normaliza ahora
      frac  = mant_r[22:0];
      e_adj = e_norm + 11'sd1;
    end else if (mant_r[23] && lead) begin
      // Si ya estaba normalizado (lead=1), no volver a subir exponente
      frac  = mant_r[22:0];
      e_adj = e_norm;
    end else begin
      frac  = mant_r[22:0];
      e_adj = e_norm;
    end
  end

  // Saturación de exponente al empaquetar
  wire overflow  = (e_adj >  11'sd254); // 254 es el máx válido antes de 255 (Inf/NaN)
  wire underflow = (e_adj <= 11'sd0);

  wire [7:0] e_out = overflow  ? 8'hFF :
                     underflow ? 8'h00 :
                     e_adj[7:0];

  // Flags IEEE-754 mínimas
  wire NV = 1'b0;
  wire DZ = dz_local;
  wire OF = overflow;
  wire UF = underflow & (|mant); // si hay algo de mantisa, fue underflow con pérdida
  wire NX = (G|R|S) | OF | UF;

  // Registro de salida
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      y     <= 32'd0;
      flags <= 5'd0;
      valid <= 1'b0;
    end else if (start) begin
      // Si DZ, devolver ±Inf (lo normal es manejarlo arriba; aquí nos limitamos a setear flags)
      y     <= {s, e_out, frac};
      flags <= {NV, DZ, OF, UF, NX};
      valid <= 1'b1;
    end else begin
      valid <= 1'b0;
    end
  end
endmodule
module fp_mul_rne(
  input clk, rst, start,
  input [31:0] a, b,
  output reg [31:0] y,
  output reg [4:0]  flags,    // {NV,DZ,OF,UF,NX}
  output reg        valid
);
  // Unpack IEEE-754 single precision
  wire sa=a[31]; wire [7:0] ea=a[30:23]; wire [22:0] fa=a[22:0];
  wire sb=b[31]; wire [7:0] eb=b[30:23]; wire [22:0] fb=b[22:0];

  wire a_den=(ea==8'd0), b_den=(eb==8'd0);
  
  // Mantisa completa: 1.fraction (24 bits)
  wire [23:0] ma = {~a_den, fa};  
  wire [23:0] mb = {~b_den, fb};
  
  wire s = sa ^ sb;

  // Producto: 24 × 24 = 48 bits
  wire [47:0] prod = ma * mb;

  // El producto está en el rango [1.0, 4.0) en formato de punto fijo
  // prod[47:46] contienen la parte entera (00, 01, 10, o 11)
  // Si prod[47]=1, el resultado es ?2.0, formato: 1X.FFFF...
  // Si prod[47]=0 y prod[46]=1, resultado en [1.0,2.0), formato: 01.FFFF...
  
  wire lead = prod[47];
  
  // Exponente sin bias: (ea-127) + (eb-127) = ea+eb-254
  wire [8:0] exp_raw = {1'b0, ea} + {1'b0, eb} - 9'd254;
  
  // Normalizar: si lead=1, incrementar exponente (shift der implícito)
  wire [8:0] exp_normalized = lead ? (exp_raw + 9'd1) : exp_raw;
  
  // Extraer mantisa: necesitamos los 24 bits DESPUÉS del bit implícito
  // Si lead=1: prod = 1X.FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF (48 bits)
  //            bit implícito está en prod[47]
  //            mantisa de 23 bits está en prod[46:24]
  // Si lead=0: prod = 01.FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
  //            bit implícito está en prod[46]  
  //            mantisa de 23 bits está en prod[45:23]
  
  wire [22:0] mantissa_23 = lead ? prod[46:24] : prod[45:23];
  wire [23:0] round_bits  = lead ? prod[23:0]  : prod[22:0];
  
  // Guard, Round, Sticky para redondeo
  wire G = lead ? prod[23] : prod[22];
  wire R = lead ? prod[22] : prod[21];
  wire S = lead ? (|prod[21:0]) : (|prod[20:0]);
  
  // Round to nearest, ties to even
  wire lsb = mantissa_23[0];
  wire round_up = G & (R | S | lsb);
  
  wire [23:0] mantissa_rounded = {1'b0, mantissa_23} + (round_up ? 24'd1 : 24'd0);
  
  // Si el redondeo causa carry out, incrementar exponente
  wire carry_out = mantissa_rounded[23];
  wire [8:0] exp_final = carry_out ? (exp_normalized + 9'd1) : exp_normalized;
  
  // Fracción final (23 bits, sin bit implícito)
  wire [22:0] frac_final = carry_out ? mantissa_rounded[22:0] : mantissa_rounded[22:0];
  
  // Agregar bias de 127
  wire [8:0] exp_biased = exp_final + 9'd127;
  
  // Detectar overflow/underflow
  wire overflow  = (exp_biased >= 9'd255);
  wire underflow = (exp_biased <= 9'd0);
  
  wire [7:0] exp_out = overflow  ? 8'hFF :
                       underflow ? 8'h00 : 
                       exp_biased[7:0];

  wire NV = 1'b0;
  wire DZ = 1'b0;
  wire OF = overflow;
  wire UF = underflow && (|mantissa_23);
  wire NX = (G|R|S) || OF || UF;

  always @(posedge clk or posedge rst) begin
    if (rst) begin 
      y     <= 32'd0;
      flags <= 5'd0;
      valid <= 1'b0;
    end
    else if (start) begin
      y     <= {s, exp_out, frac_final};
      flags <= {NV, DZ, OF, UF, NX};
      valid <= 1'b1;
    end 
    else begin
      valid <= 1'b0;
    end
  end
  
endmodule

module matmul_unit(
    input clk, reset,
    input [2:0] cmd,
    input enable,
    input [31:0] data_in,
    
    output reg mem_we,
    output reg [31:0] mem_addr,
    output reg [31:0] mem_wdata,
    input [31:0] mem_rdata,
    
    output reg busy
);
    reg [31:0] base_a, base_b, base_c;
    reg [31:0] acc;
    reg [2:0] i, j, k;
    reg [31:0] val_a;
    
    reg fpu_start;
    reg [2:0] fpu_op;
    reg [31:0] fpu_a, fpu_b;
    wire [31:0] fpu_res;
    wire fpu_valid;
    
    fp_core32 fpu(
        .clk(clk), .rst(reset), .start(fpu_start), .op(fpu_op),
        .a(fpu_a), .b(fpu_b), .result(fpu_res), .valid_out(fpu_valid), .flags()
    );
    
    localparam S_IDLE=0, S_READ_A=1, S_READ_B=2, S_MUL=3, S_WAIT_MUL=4, S_ADD=5, S_WAIT_ADD=6, S_WRITE=7, S_NEXT=8;
    reg [3:0] state;
    
    always @(posedge clk or posedge reset) begin
        if(reset) begin
            state <= S_IDLE;
            busy <= 0;
            mem_we <= 0;
            fpu_start <= 0;
            i<=0; j<=0; k<=0;
        end else begin
            case(state)
                S_IDLE: begin
                    busy <= 0;
                    mem_we <= 0;
                    if(enable) begin
                        case(cmd)
                            3'b000: base_a <= data_in;
                            3'b001: base_b <= data_in;
                            3'b010: base_c <= data_in;
                            3'b011: begin
                                state <= S_READ_A;
                                busy <= 1;
                                i<=0; j<=0; k<=0;
                                acc <= 0;
                            end
                        endcase
                    end
                end
                S_READ_A: begin
                    mem_addr <= base_a + ((i*4 + k)<<2);
                    mem_we <= 0;
                    state <= S_READ_B;
                end
                S_READ_B: begin
                    val_a <= mem_rdata;
                    mem_addr <= base_b + ((k*4 + j)<<2);
                    state <= S_MUL;
                end
                S_MUL: begin
                    fpu_a <= val_a;
                    fpu_b <= mem_rdata;
                    fpu_op <= 3'b010; // MUL
                    fpu_start <= 1;
                    state <= S_WAIT_MUL;
                end
                S_WAIT_MUL: begin
                    fpu_start <= 0;
                    if(fpu_valid) begin
                        fpu_a <= acc;
                        fpu_b <= fpu_res;
                        fpu_op <= 3'b000; // ADD
                        fpu_start <= 1;
                        state <= S_WAIT_ADD;
                    end
                end
                S_WAIT_ADD: begin
                    fpu_start <= 0;
                    if(fpu_valid) begin
                        acc <= fpu_res;
                        k <= k + 1;
                        if(k == 4) begin // Loop k 0..3
                            state <= S_WRITE;
                        end else begin
                            state <= S_READ_A;
                        end
                    end
                end
                S_WRITE: begin
                    mem_addr <= base_c + ((i*4 + j)<<2);
                    mem_wdata <= acc;
                    mem_we <= 1;
                    state <= S_NEXT;
                end
                S_NEXT: begin
                    mem_we <= 0;
                    acc <= 0;
                    k <= 0;
                    j <= j + 1;
                    if(j == 4) begin
                        j <= 0;
                        i <= i + 1;
                        if(i == 4) begin
                            state <= S_IDLE;
                            busy <= 0;
                        end else begin
                            state <= S_READ_A;
                        end
                    end else begin
                        state <= S_READ_A;
                    end
                end
            endcase
        end
    end
endmodule