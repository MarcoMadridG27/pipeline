`timescale 1ns / 1ps

module controller(
                    input clk,
                    input reset,
                    input  [6:0] op,
                  input  [2:0] funct3,
                  input   [6:0]  funct7,
                  input        ZeroE,
                  output [1:0] ResultSrcW, 
                  output MemWriteM,
                  output PCSrcE, ALUSrcE,
                  output RegWriteW,
                  output [1:0] ImmSrcD, 
                  output [2:0] ALUControlE,
                  // forward
                  output RegWriteM,
                  // para STALL 
                  output [1:0] ResultSrcE,
                  input FlushE,
                  
                  // NUEVOS OUTPUTS HACIA DATAPATH
                  output FPUStartE,
                  output [2:0] FPUControlE,
                      input StallE, // NUEVO: Para pausar Decode->Execute
                      input StallD, // NUEVO: Para pausar Fetch->Decode (y MicroSequencer)
                    input FlushM, // NUEVO: Para limpiar Execute->Memory
                  output MicroBusy_out,
                    output [4:0] MicroRs1, MicroRs2, MicroRd,
                    output MicroAddrSel,
                    output [31:0] MicroAddress,
                    input [31:0] ReadData1, ReadData2 // NUEVO: Datos leídos del RF
                  );
  
  wire [1:0] ALUOp; 
  
  
  ////////
  wire        RegWriteD;
    wire  [1:0] ResultSrcD;
    wire        MemWriteD;
    wire        JumpD;
    wire        BranchD;
    wire  [2:0] ALUControlD;
    wire        ALUSrcD;
    
    // CABLES INTERNOS FPU
    wire FPUStartD;
    wire [2:0] FPUControlD;
    
    //////////
    
    wire        RegWriteE;
    wire        MemWriteE;
    wire        JumpE;
    wire        BranchE;
    
    ///////////
    
    //wire        RegWriteM;
    wire  [1:0] ResultSrcM;

    // 1. Cables del Decoder Normal
    wire RegWriteD_norm, MemWriteD_norm, ALUSrcD_norm, FPUStartD_norm;
    wire [2:0] ALUControlD_norm, FPUControlD_norm;
    wire [1:0] ResultSrcD_norm;
    wire BranchD_norm, JumpD_norm;
    
    // 2. Instancia del Micro Sequencer
    wire u_busy, u_RegWrite, u_MemWrite, u_ALUSrc, u_FPUStart;
    wire [2:0] u_ALUControl, u_FPUControl;
    wire [1:0] u_ResultSrc;
    wire [4:0] u_Rs1, u_Rs2, u_Rd;
    wire u_AddrSel;
    wire [31:0] u_Address_Injection;
    
    micro_sequencer u_seq (
        .clk(clk), .reset(reset),
        .op(op), .funct7(funct7),
        .micro_busy(u_busy),
        .u_RegWrite(u_RegWrite),
        .u_MemWrite(u_MemWrite),
        .u_ALUSrc(u_ALUSrc),
        .u_FPUStart(u_FPUStart),
        .u_ALUControl(u_ALUControl),
        .u_FPUControl(u_FPUControl),
        .u_ResultSrc(u_ResultSrc),
        .u_Rs1(u_Rs1), .u_Rs2(u_Rs2), .u_Rd(u_Rd),
        .u_AddrSel(u_AddrSel),
        .u_Address_Injection(u_Address_Injection),
        .StallE(StallE),
        .StallD(StallD),
        .reg_val1(ReadData1), // Conectar datos leídos
        .reg_val2(ReadData2)
    );
    
  maindec md(
    .op(op),   // input
    .RegWrite(RegWriteD_norm),  // out
    .ResultSrc(ResultSrcD_norm), // out
    .MemWrite(MemWriteD_norm),  // out
    .Branch(BranchD_norm), // out
    .ALUSrc(ALUSrcD_norm),  // out

    .Jump(JumpD_norm), // out
    .ImmSrc(ImmSrcD),  // out
    .ALUOp(ALUOp) // hacia aludec
  ); 

  aludec  ad(
    .opb5(op[5]), 
    .funct3(funct3), 
    .funct7b5(funct7[5]), 
    .ALUOp(ALUOp), 
    .ALUControl(ALUControlD_norm) // out 
  ); 
  
  // INSTANCIA DEL DECODIFICADOR FPU (NUEVO)
    fpudec fd(
        .funct7(funct7),
        .op(op),
        .FPUControl(FPUControlD_norm),
        .FPUStart(FPUStartD_norm)
    );
  // 
  
dff1_controller dff1(
  .clk(clk),
  .reset(reset),
  .clr(FlushE),
  .en(~StallE),
  .d0(RegWriteD),
  .d1(ResultSrcD),
  .d2(MemWriteD),
  .d3(JumpD),
  .d4(BranchD),
  .d5(ALUControlD),
  .d6(ALUSrcD),
  .d7(FPUStartD), .d8(FPUControlD), // FPU 
  
  .q0(RegWriteE),
  .q1(ResultSrcE),
  .q2(MemWriteE),
  .q3(JumpE),
  .q4(BranchE),
  .q5(ALUControlE),
  .q6(ALUSrcE),
  .q7(FPUStartE), .q8(FPUControlE)  // Salida FPU E
);

 
  // 
   dff2_controller dff2(
   .clk(clk),
   .clr(FlushM),
  .reset(reset),
  .d0(RegWriteE),
  .d1(ResultSrcE),
  .d2(MemWriteE),

  .q0(RegWriteM),
  .q1(ResultSrcM),
  .q2(MemWriteM)

  

  );
   //
   dff3_controller dff3(
    .clk(clk),
  .reset(reset),
  .d0(RegWriteM),
  .d1(ResultSrcM),


  .q0(RegWriteW),
  .q1(ResultSrcW)
  
  );

 assign PCSrcE = BranchE & ZeroE | JumpE; 
 
 
 
 assign RegWriteD = u_busy ? u_RegWrite : RegWriteD_norm;
    assign MemWriteD = u_busy ? u_MemWrite : MemWriteD_norm;
    assign ALUSrcD   = u_busy ? u_ALUSrc    : ALUSrcD_norm;
    assign FPUStartD = u_busy ? u_FPUStart : FPUStartD_norm;
    assign ALUControlD = u_busy ? u_ALUControl : ALUControlD_norm;
    assign FPUControlD = u_busy ? u_FPUControl : FPUControlD_norm;
    assign ResultSrcD  = u_busy ? u_ResultSrc  : ResultSrcD_norm;
    
    // FIX: Assign BranchD and JumpD
    assign BranchD = u_busy ? 1'b0 : BranchD_norm;
    assign JumpD   = u_busy ? 1'b0 : JumpD_norm;

    // 4. Salidas para el Datapath
    assign MicroBusy_out = u_busy;
    assign MicroRs1 = u_Rs1;
    assign MicroRs2 = u_Rs2;
    assign MicroRd  = u_Rd;
    assign MicroAddrSel = u_AddrSel;
    assign MicroAddress = u_Address_Injection;
    
    // DEBUG
    always @(posedge clk) begin
        if (u_busy && (u_MemWrite || MemWriteD || MemWriteE || MemWriteM))
             $display("Time=%0t | Controller MemWrite: u_MW=%b D=%b E=%b M=%b | State=%b", 
                      $time, u_MemWrite, MemWriteD, MemWriteE, MemWriteM, u_busy);
    end
endmodule