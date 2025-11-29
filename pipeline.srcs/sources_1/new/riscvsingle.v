`timescale 1ns / 1ps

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
  
  // flush
  wire FlushD;
  
  wire FPUStartE;        // Señal de inicio para la FPU
  wire [2:0] FPUControlE; // Señales de control (operación) para la FPU
  // Nuevos cables de control
  wire StallE, FlushM, FPUValid;
  // Cables para MATMUL
  wire MicroBusy;
  wire [4:0] MicroRs1, MicroRs2, MicroRd;
  wire MicroAddrSel;
  wire [31:0] MicroAddress;

  // Cables para pasar datos de registros al controller
  wire [31:0] RD1D_to_ctrl, RD2D_to_ctrl;

  // DataAdr is connected to ALUResult
  assign DataAdrM = ALUResultM;
    
  controller c(
    .clk(clk),
    .reset(reset),
    .op(InstrD[6:0]),  // ibput
    .funct3(InstrD[14:12]),  // inpput 
    .funct7(InstrD[31:25]), // IMPORTANTE: La FPU necesita todo el funct7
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
    .FlushE(FlushE),
    
    // NUEVOS OUTPUTS HACIA DATAPATH
    .FPUStartE(FPUStartE),
    .FPUControlE(FPUControlE),
    .StallE(StallE), // Entrada
    .StallD(StallD), // Entrada (Conectado!)
    .FlushM(FlushM), // Entrada
    
    // MATMUL
    .MicroBusy_out(MicroBusy),
    .MicroRs1(MicroRs1), .MicroRs2(MicroRs2), .MicroRd(MicroRd),
    .MicroAddrSel(MicroAddrSel),
    .MicroAddress(MicroAddress),
    .ReadData1(RD1D_to_ctrl), // Conectar
    .ReadData2(RD2D_to_ctrl)  // Conectar
  ); 
  
  hazard_unit hu(
    .Rs1E(Rs1E),
    .Rs2E(Rs2E),
    .RdM(RdM),
    .RdW(RdW),
    .RegWriteM(RegWriteM),
    .RegWriteW(RegWriteW),
    .ForwardAE(ForwardAE),
    .ForwardBE(ForwardBE),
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
    .FPUValid_out(FPUValid),
      
    // MATMUL
    .MicroBusy(MicroBusy),
    .MicroRs1(MicroRs1), .MicroRs2(MicroRs2), .MicroRd(MicroRd),
    .MicroAddrSel(MicroAddrSel),
    .MicroAddress(MicroAddress),
    .RdE(RdE),
    .RD1D_out(RD1D_to_ctrl), // Conectar
    .RD2D_out(RD2D_to_ctrl)  // Conectar
  ); 
  
endmodule