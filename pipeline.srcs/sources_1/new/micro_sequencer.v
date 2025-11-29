`timescale 1ns / 1ps

module micro_sequencer(
    input clk, reset,
    input [6:0] op,
    input [6:0] funct7,
    
    // --- Interfaces de Control (Salidas para secuestrar el pipeline) ---
    output reg micro_busy,       // 1 = Modo Microcódigo activo (Stall Fetch)
    
    // Inyección de Señales de Control
    output reg u_RegWrite, u_MemWrite, u_ALUSrc, u_FPUStart,
    output reg [2:0] u_ALUControl, u_FPUControl,
    output reg [1:0] u_ResultSrc,
    
    // Inyección de Registros (Para engañar al Register File)
    output reg [4:0] u_Rs1, u_Rs2, u_Rd,
    
    // Inyección de Dirección de Memoria (Bypass de ALU)
    output reg u_AddrSel,
    output reg [31:0] u_Address_Injection,
    
    input StallE, // Input para pausar el sequencer si el pipeline se detiene (Execute)
    input StallD,  // Input para pausar el sequencer si el pipeline se detiene (Decode - LoadUse)
    input [31:0] reg_val1, reg_val2 // Entradas para leer registros
);

    // Detección de instrucción MATMUL (Opcode custom o reutilizado)
    // Asumimos que es una instruccion R-Type especial
    wire start_matmul = (op == 7'b1010011) && (funct7 == 7'b1111111); 

    // Estados de la FSM
    localparam IDLE = 0, INIT = 1, 
               LOOP_I = 2, LOOP_J = 3, 
               CALC_LOAD_A = 4, CALC_LOAD_B = 5, CALC_MAC = 6, CALC_ADD = 11, // Pipeline loop
               SAVE_RES = 7, 
               UPDATE_J = 8, UPDATE_I = 9, DONE = 10,
               LOAD_REGS_1 = 12, LOAD_REGS_2 = 13, LOAD_REGS_3 = 14;

    reg [3:0] state, next_state;

    // --- Registros Internos (Punteros y Contadores) ---
    
    reg [31:0] ptr_A, ptr_B, ptr_C;
    reg [31:0] anchor_A, anchor_B; // Puntos de retorno
    reg [31:0] stride_B;           // Salto de fila en B (N*4)
    
    reg [15:0] cnt_k, limit_k;
    reg [15:0] cnt_j, limit_n;
    reg [15:0] cnt_i, limit_m;

    // --- LÓGICA SECUENCIAL (Data Path del Sequencer) ---
    always @(posedge clk) begin
        if (reset) begin
            state <= IDLE;
            micro_busy <= 0;
            // Valores default
            limit_m <= 4; limit_k <= 4; limit_n <= 4;
            stride_B <= 16; 
        end else if (!StallE && !StallD) begin // Solo avanzamos si no hay Stall en E ni en D
            state <= next_state;
            
            case (state)
                IDLE: begin
                    if (start_matmul) begin
                        micro_busy <= 1;
                        cnt_i <= 0;
                    end
                end
                
                LOAD_REGS_1: begin
                    // x10 (M), x11 (K)
                    limit_m <= (reg_val1 == 0) ? 4 : reg_val1[15:0];
                    limit_k <= (reg_val2 == 0) ? 4 : reg_val2[15:0];
                end
                
                LOAD_REGS_2: begin
                    // x12 (N), x13 (Base A)
                    limit_n <= (reg_val1 == 0) ? 4 : reg_val1[15:0];
                    anchor_A <= (reg_val2 == 0) ? 32'h0000_0000 : reg_val2;
                    
                    // Actualizar stride_B basado en N (reg_val1)
                    // Si N=0 (default 4), stride=16. Si N!=0, stride=N*4.
                    stride_B <= (reg_val1 == 0) ? 16 : (reg_val1 << 2);
                end
                
                LOAD_REGS_3: begin
                    // x14 (Base B), x15 (Base C)
                    anchor_B <= (reg_val1 == 0) ? 32'h0000_0040 : reg_val1;
                    ptr_C    <= (reg_val2 == 0) ? 32'h0000_0080 : reg_val2;
                end
                
                LOOP_I: begin
                    cnt_j <= 0;
                    // anchor_B <= 32'h0000_0040; // YA NO HARDCODED
                    // Usamos el valor cargado en anchor_B (que se preserva o se restaura)
                    // Pero anchor_B cambia en UPDATE_J?
                    // Sí, anchor_B se incrementa. Necesitamos un "Base B" original?
                    // O mejor, en LOOP_I restauramos anchor_B a su valor inicial.
                    // Necesito guardar Base_B original.
                    // Para simplificar: Asumimos que anchor_B se restaura desde un registro "base_B_reg"
                    // O simplemente restamos lo que sumamos?
                    // Mejor: Usar un registro extra para Base B.
                    // Pero no tengo espacio en la FSM para más lógica compleja sin cambiar mucho.
                    // Truco: En UPDATE_I, restaurar anchor_B.
                    // anchor_B = Base_B.
                    // Necesito guardar Base_B.
                end

                LOOP_J: begin
                    cnt_k <= 0;
                    ptr_A <= anchor_A;
                    ptr_B <= anchor_B;
                    // Aquí deberíamos limpiar el acumulador f0 (haciendo f0 - f0 o load 0)
                end

                // --- EL PIPELINE INTERNO (EMULADO) ---
                CALC_LOAD_A: begin
                    ptr_A <= ptr_A + 4; // Avanzar puntero A (Stride 1)
                end
                
                CALC_LOAD_B: begin
                    ptr_B <= ptr_B + stride_B; // Avanzar puntero B (Saltar fila)
                end

                CALC_MAC: begin
                    // Multiplicación lanzada
                end
                
                CALC_ADD: begin
                    cnt_k <= cnt_k + 1;
                end
                // -------------------------------------

                SAVE_RES: begin
                    ptr_C <= ptr_C + 4; // Avanzar en C
                end

                UPDATE_J: begin
                    cnt_j <= cnt_j + 1;
                    anchor_B <= anchor_B + 4; // Moverse a siguiente columna
                end

                UPDATE_I: begin
                    cnt_i <= cnt_i + 1;
                    anchor_A <= anchor_A + (limit_k << 2); // Bajar fila en A
                    // Restaurar anchor_B para la siguiente fila de A?
                    // Sí, para la siguiente fila de A, volvemos a empezar B desde el principio?
                    // MATMUL: C[i][j] = sum(A[i][k] * B[k][j]).
                    // Para la siguiente j, usamos la misma fila de A y siguiente columna de B.
                    // Para la siguiente i, usamos siguiente fila de A y volvemos a la primera columna de B.
                    // Entonces en UPDATE_I, anchor_B debe volver a Base_B.
                    // Necesito Base_B.
                end
                
                DONE: micro_busy <= 0;
            endcase
            
            // DEBUG
            $display("Time=%0t | MicroSeq State=%d | cnt_i=%d cnt_j=%d cnt_k=%d | ptr_A=%h ptr_B=%h ptr_C=%h", 
                     $time, state, cnt_i, cnt_j, cnt_k, ptr_A, ptr_B, ptr_C);
        end
    end
    
    // Registro auxiliar para Base B (necesario para restaurar en UPDATE_I)
    reg [31:0] base_B_saved;
    always @(posedge clk) begin
        if (state == LOAD_REGS_3) base_B_saved <= (reg_val1 == 0) ? 32'h0000_0040 : reg_val1;
        if (state == UPDATE_I) anchor_B <= base_B_saved; // Restaurar
    end

    // --- LÓGICA COMBINACIONAL (Next State & Signals) ---
    always @(*) begin
        next_state = state;
        
        // Señales por defecto (NOPs)
        u_RegWrite = 0; u_MemWrite = 0; u_ALUSrc = 0; u_FPUStart = 0;
        u_ALUControl = 3'b000; u_FPUControl = 3'b000; u_ResultSrc = 2'b00;
        u_Rs1 = 0; u_Rs2 = 0; u_Rd = 0;
        u_AddrSel = 0; u_Address_Injection = 32'd0;

        case (state)
            IDLE: if (start_matmul) next_state = LOAD_REGS_1;
            
            LOAD_REGS_1: begin
                u_Rs1 = 10; u_Rs2 = 11; // Leer M, K
                next_state = LOAD_REGS_2;
            end
            
            LOAD_REGS_2: begin
                u_Rs1 = 12; u_Rs2 = 13; // Leer N, Base A
                next_state = LOAD_REGS_3;
            end
            
            LOAD_REGS_3: begin
                u_Rs1 = 14; u_Rs2 = 15; // Leer Base B, Base C
                next_state = LOOP_I;
            end

            LOOP_I: next_state = LOOP_J;
            
            // Inicio de celda: Limpiar Acumulador f4 (Usamos x4 porque x0 es hardwired a 0)
            LOOP_J: begin
                next_state = CALC_LOAD_A;
                // Truco: FPU SUB x0, x0 -> 0.0. Guardar en x4.
                u_FPUStart = 1; u_FPUControl = 3'b001; // FSUB
                u_Rs1 = 5'd0; u_Rs2 = 5'd0; u_Rd = 5'd4; // f4 = 0 - 0
                u_RegWrite = 1; u_ResultSrc = 2'b00; // Escribir en RegFile
            end

            // Estado 1: Cargar A[k] -> f1
            CALC_LOAD_A: begin
                next_state = CALC_LOAD_B;
                // LW f1, 0(ptr_A) 
                u_MemWrite = 0; u_ResultSrc = 2'b01; // Load from Mem
                u_RegWrite = 1; u_Rd = 5'd1;         // Destino f1
                
                // Inyección de dirección
                u_AddrSel = 1;
                u_Address_Injection = ptr_A;
                u_ALUSrc = 1; // Usar Imm (0) para sumar a la dirección
            end

            // Estado 2: Cargar B[k] -> f2
            CALC_LOAD_B: begin
                next_state = CALC_MAC;
                u_ResultSrc = 2'b01; // Load
                u_RegWrite = 1; u_Rd = 5'd2; // Destino f2
                
                // Inyección de dirección
                u_AddrSel = 1;
                u_Address_Injection = ptr_B;
                u_ALUSrc = 1; // Usar Imm (0) para sumar a la dirección
            end

            // Estado 3: MAC (Multiply-Accumulate) -> f4 = f4 + (f1 * f2)
            CALC_MAC: begin
                // Lanzamos MUL f1, f2 -> f3 (temp)
                next_state = CALC_ADD;
                u_FPUStart = 1; u_FPUControl = 3'b010; // MUL
                u_Rs1 = 5'd1; u_Rs2 = 5'd2; u_Rd = 5'd3; 
                u_RegWrite = 1;
            end
            
            CALC_ADD: begin
                // Lanzamos ADD f4, f3 -> f4
                u_FPUStart = 1; u_FPUControl = 3'b000; // ADD
                u_Rs1 = 5'd4; u_Rs2 = 5'd3; u_Rd = 5'd4; // Acumular en x4
                u_RegWrite = 1;
                
                if (cnt_k == limit_k - 1) next_state = SAVE_RES;
                else next_state = CALC_LOAD_A;
            end
            
            SAVE_RES: begin
                next_state = UPDATE_J;
                u_MemWrite = 1; // Store
                u_Rs2 = 5'd4;   // Dato a guardar: f4 (Acumulador)
                
                // Inyección de dirección
                u_AddrSel = 1;
                u_Address_Injection = ptr_C;
                u_ALUSrc = 1; // Usar Imm (0) para sumar a la dirección. RD2D pasa a WriteDataE.
            end

            UPDATE_J: begin
                if (cnt_j == limit_n - 1) next_state = UPDATE_I;
                else next_state = LOOP_J;
            end
            
            UPDATE_I: begin
                if (cnt_i == limit_m - 1) next_state = DONE;
                else next_state = LOOP_I;
            end

            DONE: next_state = IDLE;
        endcase
    end
endmodule