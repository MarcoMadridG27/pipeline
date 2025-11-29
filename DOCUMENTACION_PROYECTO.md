# Documentación Técnica Profunda: Procesador RISC-V Pipeline con Acelerador Matricial

**Curso:** CS3051 Arquitectura de Computadores 2025-II  
**Fecha:** 29 de Noviembre de 2025  

---

## 1. Introducción y Filosofía de Diseño

Este documento detalla la arquitectura, decisiones de diseño y mecanismos internos de un procesador RISC-V de 32 bits con capacidades extendidas. El objetivo central fue crear un sistema que no solo ejecute instrucciones estándar, sino que integre de manera orgánica un **acelerador de hardware para multiplicación de matrices**, sin romper la estructura fundamental del pipeline.

La filosofía adoptada fue la de **"Invasión Mínima, Control Máximo"**: en lugar de rediseñar todo el datapath para el acelerador, se diseñó el acelerador (`micro_sequencer`) para que *manipule* el datapath existente, actuando como un titiritero que mueve los hilos de la ALU, la FPU y la Memoria.

---

## 2. Arquitectura del Pipeline y Registros de Segmentación (DFFs)

El procesador utiliza una estructura clásica de 5 etapas, pero con una gran cantidad de registros de segmentación (Flip-Flops D) adicionales y específicos. ¿Por qué tantos?

### 2.1. La Necesidad de los DFFs Específicos
En un diseño de libro de texto, a menudo se ve un solo bloque "Registro Pipeline". En la práctica, y especialmente en Verilog para síntesis en FPGA, es crucial separar y controlar finamente qué señales pasan de una etapa a otra.

*   **`dff1_controller` (Decode -> Execute):**
    *   **Función:** Pasa las señales de control (`RegWrite`, `MemWrite`, `ALUControl`, etc.) generadas en Decode hacia Execute.
    *   **Detalle Crítico:** Tiene entradas de `clr` (Flush) y `en` (Enable/Stall). Esto es vital para manejar los riesgos. Si hay un Stall en Execute (por ejemplo, esperando a la FPU), este registro debe congelarse (`en=0`) para no perder las señales de control de la instrucción actual.

*   **`dff4_datapath` (Fetch -> Decode):**
    *   **Función:** Transporta la instrucción cruda (`InstrF`) y el PC.
    *   **Caso Especial:** Aquí es donde ocurre el "Flush" cuando hay un salto mal predicho. Si `PCSrcE` indica que debemos saltar, este registro se limpia (`clr=1`) para borrar la instrucción errónea que se acaba de traer (Fetch).

*   **`dff5_datapath` (Decode -> Execute):**
    *   **Función:** Mueve los operandos leídos (`RD1`, `RD2`) y los inmediatos extendidos.
    *   **Sutileza de Diseño:** Aquí se integró el multiplexor para la inyección de direcciones del acelerador. Antes de entrar a este registro, decidimos si el dato viene del banco de registros o del `micro_sequencer`.

*   **`dff6_datapath` (Execute -> Memory):**
    *   **Función:** Pasa el resultado de la ALU (`ALUResult`) y el dato a escribir en memoria (`WriteData`).
    *   **Adaptación FPU:** Este registro tuvo que ampliarse para transportar también las señales de la FPU (`FPUStart`, `FPUResult`). Es el punto de sincronización donde el resultado de la ALU (1 ciclo) y el de la FPU (N ciclos) deben alinearse antes de escribir en memoria.

*   **`dff7_datapath` (Memory -> Writeback):**
    *   **Función:** Pasa el dato leído de memoria (`ReadData`) o el resultado calculado (`ALUResult`) hacia la etapa final.

---

## 3. Sistema de Manejo de Riesgos (Hazard Unit)

El `hazard_unit.v` es el director de orquesta del pipeline. Su trabajo es evitar que la ejecución paralela cause errores.

### 3.1. Riesgos de Datos (Data Hazards) y Forwarding
Ocurren cuando una instrucción necesita un dato que aún no se ha escrito en el banco de registros.

*   **Lógica de Forwarding (Adelantamiento):**
    *   Si la instrucción en **Memory** (`RegWriteM`) va a escribir en un registro que la instrucción en **Execute** necesita (`Rs1E == RdM`), el hazard unit activa `ForwardAE = 10`.
    *   Esto cambia el MUX en la entrada de la ALU para tomar el dato directamente del final de la etapa Execute (antes de ir a memoria), ahorrando ciclos.
    *   Lo mismo aplica para la etapa **Writeback** (`ForwardAE = 01`), tomando el dato justo antes de que se escriba en el banco de registros.

### 3.2. Riesgos de Carga (Load-Use Hazard) y Stalls
Ocurre cuando una instrucción intenta usar un dato inmediatamente después de una instrucción de carga (`LW`). El dato aún viene de la memoria y no se puede "adelantar" a tiempo para la ALU.

*   **Detección:** `lwStall = ResultSrcE0 && ((Rs1D == RdE) || (Rs2D == RdE));`
    *   Si la instrucción en Execute es un Load (`ResultSrcE0`) y su destino (`RdE`) es uno de los operandos de la instrucción en Decode (`Rs1D`, `Rs2D`).
*   **Acción:**
    *   `StallF = 1`: Congela el PC (no trae nuevas instrucciones).
    *   `StallD = 1`: Congela la etapa Decode (retiene la instrucción dependiente).
    *   `FlushE = 1`: Inserta una burbuja (NOP) en la etapa Execute, dando tiempo a que el dato llegue desde memoria.

### 3.3. Riesgos de Punto Flotante (FPU Hazards) - **Caso Especial**
La FPU no es de un solo ciclo. Una multiplicación puede tardar varios ciclos. El pipeline no puede avanzar ciegamente.

*   **Lógica de Handshaking:**
    *   `fpuStall = FPUStartE & ~FPUValid;`
    *   Si se inició una operación FPU (`FPUStartE`) PERO la FPU aún no dice "ya terminé" (`~FPUValid`), se activa el stall.
*   **Efecto Dominó:**
    *   `StallF`, `StallD`, `StallE` se activan: Todo el pipeline desde Fetch hasta Execute se congela.
    *   `FlushM` se activa: Se envía una burbuja a la etapa de Memoria para que no se escriba basura mientras se espera el cálculo.
    *   Cuando `FPUValid` finalmente se pone en 1, `fpuStall` cae a 0 y el pipeline se descongela, permitiendo que el resultado fluya a Memoria.

---

## 4. El Acelerador Matricial: Casos Especiales y Minucias

El `micro_sequencer` introduce un modo de operación completamente distinto: el **"Modo Secuestro"**.

### 4.1. ¿Cómo toma el control?
Cuando detecta el opcode `MATMUL`, levanta `micro_busy`. Esto dispara una cadena de eventos en el `controller.v`:
*   Todas las señales de control (`RegWrite`, `MemWrite`, etc.) dejan de venir del decodificador de instrucciones (`maindec`) y pasan a venir de los registros internos del secuenciador.
*   **Stall Forzado:** El `hazard_unit` recibe `micro_busy` y congela el Fetch (`StallF`). Esto es crucial: el procesador deja de leer instrucciones del programa. El secuenciador se convierte en el único generador de "instrucciones".

### 4.2. Inyección de Direcciones (El Truco del Datapath)
Normalmente, RISC-V calcula direcciones como `Base + Offset` en la ALU. El secuenciador, sin embargo, ya conoce la dirección exacta de cada elemento de la matriz (`ptr_A`, `ptr_B`).
*   **Problema:** Si pasamos `ptr_A` por la ALU, necesitaríamos ponerlo en un registro primero.
*   **Solución:** Se creó un camino directo (`MicroAddress`) que entra al MUX de operandos en Decode.
*   **Lógica:** Cuando el secuenciador quiere cargar `A[i][k]`:
    1.  Pone `ptr_A` en `MicroAddress`.
    2.  Activa `MicroAddrSel`.
    3.  Configura la ALU para sumar 0 (`ALUSrc=1`, Inmediato=0).
    4.  Resultado: La dirección `ptr_A` pasa limpia por la ALU y llega a la Memoria.

### 4.3. El Acumulador Fantasma (`f4`)
Para la suma de productos (`C = C + A*B`), necesitamos un lugar donde guardar la suma parcial.
*   **Estrategia:** Usamos el registro `f4` del banco de registros FP como acumulador temporal.
*   **Inicialización:** Antes de empezar una fila, el secuenciador ejecuta una "resta fantasma" (`FSUB f0, f0 -> f4`) para poner `f4` en 0.
*   **Ciclo:** En cada paso, hace `FMUL -> f3`, luego `FADD f3, f4 -> f4`.
*   **Ventaja:** No necesitamos memoria interna especial en el acelerador; usamos los recursos que ya tiene el procesador.

---

## 5. Conclusión

El diseño resultante es un sistema altamente coordinado donde:
1.  Los **DFFs** aseguran que los datos y el control viajen sincronizados, permitiendo pausas (stalls) y limpiezas (flushes) quirúrgicas.
2.  La **Hazard Unit** actúa como un semáforo inteligente, deteniendo el tráfico solo cuando es estrictamente necesario (dependencias o latencias largas).
3.  El **Micro-Secuenciador** demuestra cómo extender la arquitectura RISC-V para tareas complejas reutilizando el hardware existente mediante una inyección de control inteligente, logrando un rendimiento superior al evitar el overhead de fetch/decode.
