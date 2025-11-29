`timescale 1ns / 1ps

module dmem(input  clk, we,
            input  [31:0] a, wd,
            output [31:0] rd);
  
  reg [31:0] RAM[63:0]; 

  assign rd = RAM[a[31:2]]; // word aligned

  always @(posedge clk) begin 
    if (we) RAM[a[31:2]] <= wd; 
  end

  initial begin
      // Inicializar memoria de datos con matrices de prueba
      // Si el archivo no existe, no pasa nada (o warning)
      $readmemh("dmem_init.txt", RAM);
      $display("DMEM: Loaded dmem_init.txt. RAM[0]=%h, RAM[16]=%h", RAM[0], RAM[16]);
  end
endmodule