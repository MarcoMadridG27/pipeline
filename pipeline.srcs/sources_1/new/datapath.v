`timescale 1ns / 1ps

module datapath(input  clk, reset,
                // fetch
                input  PCSrcE,
                output [31:0] PCF, // va para risc --> imem
                input  [31:0] InstrF, // viene de imem -> risc
                
                // decode 
                output [31:0] InstrD, // output para controller
                input  RegWriteW,
                input  [1:0]  ImmSrcD,
                
                // execute 
                input ALUSrcE,
                input  [2:0]  ALUControlE,
                output ZeroE, 
                // NUEVOS INPUTS FPU
                input FPUStartE,
                input [2:0] FPUControlE,
                
                
                // memoria
                output [31:0] ALUResultM, WriteDataM, 
                input  [31:0] ReadDataM, // input 
                
                // wb
                input  [1:0]  ResultSrcW,
                
                // forward
                input [1:0] ForwardAE, ForwardBE,
                
                /// salidas para forward 
                output [4:0] Rs1E, Rs2E,
                output [4:0] RdM,RdW,
                
                /// FLUSH 
                input FlushD, FlushE, FlushM,
                /// STALL
                input StallF,StallD,StallE,
                output [4:0] Rs1D,Rs2D, 
                output [4:0] RdE,
                 
                // salidas para hazard
                output FPUValid_out, 
                
                input MicroBusy, 
                input [4:0] MicroRs1, MicroRs2, MicroRd,
                input MicroAddrSel,
                input [31:0] MicroAddress,
                
                // Nuevos outputs para leer registros desde el controller
                output [31:0] RD1D_out, RD2D_out
                );  // input de controller          
  
  localparam WIDTH = 32; // Define a local parameter for bus width
 /// fetch
  wire [31:0] PCFNext, PCPlus4F;
  
    //  Control de stall
     
  // decode
  wire [31:0] ImmExtD; 
  wire [31:0] RD1D;
  wire [31:0] RD2D;
  wire [31:0] PCD;
  wire [4:0] RdD;
  wire [31:0] PCPlus4D;
  
  
  // execute
  wire [31:0] SrcAE, SrcBE; 
  wire [31:0] RD1E, RD2E;
  wire [31:0] ALUResultE; 
   wire [31:0] WriteDataE;
   wire [31:0] PCE;
   wire [31:0] ImmExtE;

   wire [31:0] PCPlus4E;
   wire [31:0] PCTargetE;
   wire [31:0] InstrE; // Necesario recibirlo de dff5
  
  // memoria  
   //wire [4:0] RdM;
   wire [31:0] PCPlus4M;
   wire [31:0] ALUResultM_raw;
   wire FPUStartM;
   wire [31:0] InstrM;
   
   // wb
   wire [31:0] ALUResultW;
   wire [31:0] ReadDataW;
   wire [31:0] PCPlus4W;
   //wire [4:0] RdW;
   wire [31:0] ResultW;
   
  
  
  wire [31:0] InstrW;
  

  
      //  Control de stall
    wire StallFetch_Final = StallF | MicroBusy;
  // next PC logic
  flopr pcreg(
    .clk(clk), 
    .reset(reset),
    .en(~StallFetch_Final), 
    .d(PCFNext), 
    .q(PCF)
  ); 

  adder       pcadd4(
    .a(PCF), 
    .b(32'd4), // Using WIDTH parameter for constant 4
    .y(PCPlus4F)
  ); 


  mux2 #(WIDTH)  pcmux(
    .d0(PCPlus4F), 
    .d1(PCTargetE), 
    .s(PCSrcE), 
    .y(PCFNext)
  ); 
 
   dff4_datapath dff4(
   .d0(InstrF),
   .d1(PCF),
   .d2(PCPlus4F),
   .q0(InstrD),
   .q1(PCD),
   .q2(PCPlus4D),
   .clk(clk),
   .reset(reset),
   .en(~StallD),
   .clr(FlushD)

   );
   
   assign RdD = InstrD[11:7];
  // register file logic
  
  wire [4:0] Rs1D_Real = MicroBusy ? MicroRs1 : InstrD[19:15];
   wire [4:0] Rs2D_Real = MicroBusy ? MicroRs2 : InstrD[24:20];
    wire [4:0] RdD_Real  = MicroBusy ? MicroRd  : InstrD[11:7];
  
  regfile     rf(
    .clk(clk), 
    .we3(RegWriteW), 
    .a1(Rs1D_Real), 
    .a2(Rs2D_Real), 
    .a3(RdW), 
    .wd3(ResultW), 
    .rd1(RD1D), 
    .rd2(RD2D)
  ); 

  extend      ext(
    .instr(InstrD[31:7]), 
    .immsrc(ImmSrcD), 
    .immext(ImmExtD)
  ); 
  
   assign Rs1D = Rs1D_Real;
   assign Rs2D = Rs2D_Real;

   // INYECCION DE DIRECCION MATMUL (MOVIDO A DECODE)
   // Si MicroAddrSel está activo, inyectamos la dirección en RD1D.
   // RD2D se deja pasar tal cual (para STORE data).
   wire [31:0] RD1D_Muxed = (MicroBusy && MicroAddrSel) ? MicroAddress : RD1D;
   // wire [31:0] RD2D_Muxed = RD2D; // No necesitamos mux para RD2D, pasa directo.

   dff5_datapath dff5(
   .clk(clk),
   .reset(reset),
   .clr(FlushE),
   .en(~StallE),
   .d0(RD1D_Muxed), // Usar Muxed
   .d1(RD2D),       // Usar RD2D directo
   .d2(PCD),
   .d3(RdD_Real),
   .d4(ImmExtD),
   .d5(PCPlus4D),
   .d6(Rs1D_Real),
   .d7(Rs2D_Real),
   .d8(InstrD),
   .q0(RD1E),
   .q1(RD2E), 
   .q2(PCE),
   .q3(RdE),
   .q4(ImmExtE),
   .q5(PCPlus4E),
   .q6(Rs1E),
   .q7(Rs2E),
   .q8(InstrE)
   );

   // execute
   wire [31:0] SrcAE_Normal;
   mux3 #(WIDTH) mux_forwardAE(
   .d0(RD1E),
   .d1(ResultW),
   .d2(ALUResultM),
   .s(ForwardAE),
   .y(SrcAE_Normal)
   );
   
   // INYECCION ELIMINADA (Ya se hizo en Decode)
   assign SrcAE = SrcAE_Normal;

   mux3 #(WIDTH) mux_forwardBE(
   .d0(RD2E),
   .d1(ResultW),
   .d2(ALUResultM),
   .s(ForwardBE),
   .y(WriteDataE)
   );
  
  // ALU logic
  wire [31:0] SrcBE_Normal;
  mux2 #(WIDTH)  srcbmux(
    .d0(WriteDataE), 
    .d1(ImmExtE), 
    .s(ALUSrcE), 
    .y(SrcBE_Normal)
  ); 
  
  // INYECCION ELIMINADA (Ya se hizo en Decode)
  assign SrcBE = SrcBE_Normal;

  alu         alu(
    .a(SrcAE), 
    .b(SrcBE), 
    .alucontrol(ALUControlE), 
    .result(ALUResultE), 
    .zero(ZeroE)
  ); 
  
  adder       pcaddbranch(
    .a(PCE), 
    .b(ImmExtE), 
    .y(PCTargetE)
  ); 
  // === FPU INTEGRATION START ===
  wire [31:0] FPUResultM_internal;
  wire [4:0] FPUFlagsM;
  wire FPUValid_internal;
  
  wire fpu_start_pulse;
assign fpu_start_pulse = FPUStartE & ~FPUValid_internal;
  // Instancia FPU
  fp_core32 fpu(
      .clk(clk),
      .rst(reset),
.start(fpu_start_pulse), // <--- USAMOS LA SEÑAL PULSE, NO LA DIRECTA      .op(FPUControlE),
      .a(SrcAE),      // Usa los operandos con forwarding
      .b(SrcBE),      // Usa los operandos con forwarding (Ojo: SrcBE viene del Mux ALUSrc)
      .result(FPUResultM_internal),
      .flags(FPUFlagsM),
      .valid_out(FPUValid_internal),
      .op(FPUControlE)
  );
  // Asignamos la salida al puerto del módulo
  assign FPUValid_out = FPUValid_internal;
  
  // dfff
   dff6_datapath dff6(
   .clk(clk),
   .d0(ALUResultE),
   .d1(WriteDataE),
   .d2(RdE),
   .d3(PCPlus4E),
   .d4(InstrE),
   .d5(FPUStartE),      // Entra señal FPU
   
   .q0(ALUResultM_raw),
   .q1(WriteDataM),
   .q2(RdM),
   .q3(PCPlus4M),
   .q4(InstrM),
   .q5(FPUStartM),       // Sale señal FPU en etapa M
   .reset(reset),
   .clr(FlushM)
   );
   // entra memoria
   assign ALUResultM = FPUStartM ? FPUResultM_internal : ALUResultM_raw;
   
   dff7_datapath dff7(
   .clk(clk),
   .d0(ALUResultM),
   .d1(ReadDataM),
   .d2(RdM),
   .d3(PCPlus4M),
   .d4(InstrM),
   .q0(ALUResultW),
   .q1(ReadDataW),
   .q2(RdW),
   .q3(PCPlus4W),
   .q4(InstrW),
   .reset(reset)
   );
   
 
  mux3 #(WIDTH)  resultmux(
    .d0(ALUResultW), 
    .d1(ReadDataW), 
    .d2(PCPlus4W), 
    .s(ResultSrcW), 
    .y(ResultW)
  ); 
  // ===== DEBUG =====
always @(posedge clk) begin
    $display("Time=%0t | reset=%b FlushE=%b | PCD=%h → PCE=%h", 
             $time, reset, FlushE, PCD, PCE);
end
// =================
assign RD1D_out = RD1D;
assign RD2D_out = RD2D;
 
endmodule