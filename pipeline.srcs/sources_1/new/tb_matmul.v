`timescale 1ns / 1ps

module tb_matmul();

    reg clk;
    reg reset;
    
    // Instancia del Top Level
    top dut(
        .clk(clk),
        .reset(reset),
        .WriteDataM(),
        .DataAdrM(),
        .MemWriteM()
    );
    
    // Generación de Reloj
    always #5 clk = ~clk;
    
    initial begin
        // Inicialización
        clk = 0;
        reset = 1;
        #20;
        reset = 0;
        
        // Esperar suficiente tiempo para que termine la operación MATMUL y las siguientes
        #20000; 
        
        $display("--- Verificacion de Resultados (Matriz 2x2: 3.75 * 2.25) ---");
        // Esperamos 16.875 (0x41870000) en las 4 posiciones
        
        if (dut.dmem.RAM[32] === 32'h41870000) $display("PASS: C[0][0] = 16.875");
        else $display("FAIL: C[0][0] = %h (Esperado 41870000)", dut.dmem.RAM[32]);
        
        if (dut.dmem.RAM[33] === 32'h41870000) $display("PASS: C[0][1] = 16.875");
        else $display("FAIL: C[0][1] = %h (Esperado 41870000)", dut.dmem.RAM[33]);
        
        if (dut.dmem.RAM[34] === 32'h41870000) $display("PASS: C[1][0] = 16.875");
        else $display("FAIL: C[1][0] = %h (Esperado 41870000)", dut.dmem.RAM[34]);
        
        if (dut.dmem.RAM[35] === 32'h41870000) $display("PASS: C[1][1] = 16.875");
        else $display("FAIL: C[1][1] = %h (Esperado 41870000)", dut.dmem.RAM[35]);
        
        $display("--- Verificacion de Operacion Posterior (ADD + SW) ---");
        // ADD x1, x10, x11 -> 2 + 2 = 4
        // SW x1, 160(x0) -> Guardar 4 en RAM[40]
        
        if (dut.dmem.RAM[40] === 32'd4) $display("PASS: ADD Result (4) stored correctly at RAM[40]");
        else $display("FAIL: ADD Result at RAM[40] = %h (Esperado 00000004)", dut.dmem.RAM[40]);
        
        $display("--- Fin de Simulacion ---");
        $finish;
    end

endmodule
