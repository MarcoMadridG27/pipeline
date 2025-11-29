`timescale 1ns / 1ps

module hazard_unit(input [4:0] Rs1E, // salida para imem
                   input  [4:0] Rs2E, // instruc de imem
                   input [4:0] RdM,
		   input [4:0] RdW,
		   input RegWriteM,
                    input RegWriteW,
                    input [4:0] Rs1D, Rs2D,RdE,
                    input ResultSrcE0,
                   output reg [1:0] ForwardAE, // permiso para escribir en dmem
                   output reg [1:0] ForwardBE,
                   
                   // STALS 
                   output reg StallF, StallD, FlushE,  // Direccion de memoria hacia dmem
                    // FLUSH
                   input PCSrcE, 
                   output reg FlushD,
                   // FPU
                   input FPUStartE,       // Viene del Controller/Datapath
                   input FPUValid,        // Viene del Datapath (salida de la FPU)
                   output reg StallE,     // Para congelar Execute
                   output reg FlushM      // Para limpiar Memory (burbuja)
    );
    
    reg lwStall;
    reg fpuStall; // Variable interna para la lógica FPU
    // Forwarding for A (rs1E)
    always @(*) begin
        if ((Rs1E == RdM) && RegWriteM && (Rs1E != 0))
            ForwardAE = 2'b10;
        else if ((Rs1E == RdW) && RegWriteW && (Rs1E != 0))
            ForwardAE = 2'b01;
        else
            ForwardAE = 2'b00;
    end

    // Forwarding for B (rs2E)
    always @(*) begin
        if ((Rs2E == RdM) && RegWriteM && (Rs2E != 0))
            ForwardBE = 2'b10;
        else if ((Rs2E == RdW) && RegWriteW && (Rs2E != 0))
            ForwardBE = 2'b01;
        else
            ForwardBE = 2'b00;
    end
    // stalls
    // Detección de lwStall (load-use hazard)
    always @(*) begin
    // 1. Load Hazard (lwStall)
        lwStall = ResultSrcE0 && ((Rs1D == RdE) || (Rs2D == RdE));
        // 2. FPU Hazard (TU LÓGICA SOLICITADA)
        // Si estamos en una Op FPU (FPUStartE) Y la FPU no es válida (~FPUValid)
        fpuStall = FPUStartE & ~FPUValid;
    end
    
    // Lógica de stalls
    always @(*) begin
        StallF = lwStall | fpuStall;
        StallD = lwStall | fpuStall;
        StallE = fpuStall; // NUEVO: Congelar Execute
        
    // flushes 
        FlushD = PCSrcE;
        FlushE = lwStall | PCSrcE;
        FlushM = fpuStall;
    end
    
    // DEBUG
    always @(StallF, StallD, StallE, lwStall, fpuStall, FPUStartE, FPUValid, Rs1D, RdE, ResultSrcE0) begin
        if ($time > 0)
            $display("Time=%0t | StallF=%b StallD=%b StallE=%b | lwStall=%b fpuStall=%b | FPUStartE=%b FPUValid=%b | Rs1D=%h RdE=%h ResSrcE0=%b", 
                     $time, StallF, StallD, StallE, lwStall, fpuStall, FPUStartE, FPUValid, Rs1D, RdE, ResultSrcE0);
    end
    
endmodule