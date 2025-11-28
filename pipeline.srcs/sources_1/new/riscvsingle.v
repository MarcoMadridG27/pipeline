`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 14.11.2025 11:38:55
// Design Name: 
// Module Name: riscvsingle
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

module riscvsingle(input  clk, reset,
                   output [31:0] PCF, // salida para imem
                   input  [31:0] InstrF, // instruc de imem
                   
                   output MemWriteM, // permiso para escribir en dmem
                   output [31:0] DataAdrM ,  // Direccion de memoria hacia dmem
                   output [31:0] WriteDataM, // Data a escribir en dmem
                   input  [31:0] ReadDataM); // Data leida de dmem
  
  wire [31:0] ALUResultM; 
  
  wire       ALUSrcE, RegWriteW, RegWriteM, ZeroE; 
 wire [1:0] ResultSrcW, ImmSrcD; 
   wire [2:0] ALUControlE; 
  wire       PCSrcE; 
  wire [31:0] InstrD;
  wire [4:0] Rs1E,Rs2E,RdM,RdW;
  wire [1:0] ForwardAE, ForwardBE;
  
  // stals
  wire StallF,StallD;
  wire [4:0] Rs1D,Rs2D,RdE;
  wire FlushE;
  wire [1:0] ResultSrcE;
  wire StallD;
  
  // flush
  wire PCSrcE;
  wire FlushD;
  
  
  wire FPUStartE;        // Señal de inicio para la FPU
wire [2:0] FPUControlE; // Señales de control (operación) para la FPU
// Nuevos cables de control
wire StallE, FlushM, FPUValid;
  // DataAdr is connected to ALUResult
  assign DataAdrM = ALUResultM;
    
  controller c(
    .clk(clk),
    .reset(reset),
    .op(InstrD[6:0]),  // ibput
    .funct3(InstrD[14:12]),  // inpput 
     // input 
    .ZeroE(ZeroE), // input
    .ResultSrcW(ResultSrcW), // output
    .MemWriteM(MemWriteM), // output  
    .PCSrcE(PCSrcE), // output
    .ALUSrcE(ALUSrcE), 
    .RegWriteW(RegWriteW), 
    .ImmSrcD(ImmSrcD), 
    .ALUControlE(ALUControlE),
    // forward
    .RegWriteM(RegWriteM),
    // stall
    .ResultSrcE(ResultSrcE),
    .StallE(StallE), // Entrada
    .FlushM(FlushM), // Entrada
    
    // flush
    // pcsrc ya lo botaba
.FlushE(FlushE),

// para fpu
.funct7(InstrD[31:25]), // IMPORTANTE: La FPU necesita todo el funct7, no solo el bit 30
.FPUStartE(FPUStartE),       // Nueva conexión
.FPUControlE(FPUControlE)    // Nueva conexión
  ); 
  
 
  
  hazard_unit hu(  // ✓ Agregado nombre de instancia
    .Rs1E(Rs1E),       // ✓ Conectado
    .Rs2E(Rs2E),       // ✓ Conectado
    .RdM(RdM),         // ✓ Conectado
    .RdW(RdW),         // ✓ Conectado
    .RegWriteM(RegWriteM),  // ✓ Conectado
    .RegWriteW(RegWriteW),  // ✓ Conectado
    .ForwardAE(ForwardAE),  // ✓ Conectado
    .ForwardBE(ForwardBE),   // ✓ Conectado
    // nuevos cables para flush
    .PCSrcE(PCSrcE),
    .FlushD(FlushD),
    ///
    .StallF(StallF),
    .StallD(StallD),
    .Rs1D(Rs1D),
    .Rs2D(Rs2D),
    .FlushE(FlushE),
    .RdE(RdE),
    .ResultSrcE0(ResultSrcE[0]),
    
    .FPUValid(FPUValid),    // Recibe de datapath
    .FPUStartE(FPUStartE),
    .StallE(StallE),        // Manda stall
    .FlushM(FlushM)       // Manda flush
  );
  

  datapath dp(
    .clk(clk), 
    .reset(reset), 
    .ResultSrcW(ResultSrcW), 
    .PCSrcE(PCSrcE),
    .ALUSrcE(ALUSrcE), 
    .RegWriteW(RegWriteW),
    .ImmSrcD(ImmSrcD), 
    .ALUControlE(ALUControlE),
    .ZeroE(ZeroE), 
    .PCF(PCF), 
    .InstrF(InstrF),
    .InstrD(InstrD),
    .ALUResultM(ALUResultM), 
    .WriteDataM(WriteDataM), 
    .ReadDataM(ReadDataM),
    // forward
    .ForwardAE(ForwardAE),
    .ForwardBE(ForwardBE),
    .Rs1E(Rs1E),
    .Rs2E(Rs2E),
    .RdM(RdM),
    .RdW(RdW),
    // STALL  y FLUSH
    // input desde hazar
    .StallF(StallF),
    .StallE(StallE),
    .StallD(StallD),
    .FlushD(FlushD),
    .Rs1D(Rs1D),
    .Rs2D(Rs2D),
    .FlushE(FlushE),
    .FlushM(FlushM),
    
    // CONEXIONES NUEVAS
    .FPUStartE(FPUStartE),
    .FPUControlE(FPUControlE),
      .FPUValid_out(FPUValid)
  ); 
  
endmodule