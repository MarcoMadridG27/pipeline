# Documentación del Acelerador de Matrices (Micro-Sequencer)

**Módulo:** `micro_sequencer.v`  
**Función:** Controlador de hardware dedicado para la instrucción `MATMUL.FP`.  
**Integración:** Paralelo al Decodificador Principal (`maindec`), con capacidad de "secuestro" del pipeline.

---

## 1. Concepto y Motivación
La multiplicación de matrices es una operación intensiva que requiere tres bucles anidados ($i, j, k$) y múltiples accesos a memoria. Ejecutar esto en software (instrucciones RISC-V estándar) implica un alto costo en *Fetch* y *Decode* para instrucciones repetitivas.

El **Micro-Sequencer** resuelve esto implementando el algoritmo completo en hardware. Al recibir una sola instrucción (`MATMUL`), toma el control del procesador y genera internamente todas las micro-operaciones necesarias, eliminando la latencia de traer instrucciones de la memoria.

---

## 2. Interfaz y Registros
El acelerador espera que los parámetros de la operación estén cargados en los registros de propósito general (GPR) antes de llamarlo:

| Registro | Parámetro | Descripción |
| :--- | :--- | :--- |
| `x10` | **M** | Número de filas de la matriz A. |
| `x11` | **K** | Número de columnas de A / Filas de B. |
| `x12` | **N** | Número de columnas de la matriz B. |
| `x13` | **Base A** | Dirección de memoria del inicio de la matriz A. |
| `x14` | **Base B** | Dirección de memoria del inicio de la matriz B. |
| `x15` | **Base C** | Dirección de memoria donde se guardará el resultado. |

**Opcode Personalizado:** `7'b1010011` con `funct7 = 7'b1111111`.

---

## 3. Máquina de Estados Finitos (FSM)

El núcleo del acelerador es una FSM compleja que orquesta el proceso.

### 3.1. Fase de Inicialización
*   **IDLE:** Espera pasiva hasta detectar el opcode `MATMUL`.
*   **LOAD_REGS (1-3):** Lee secuencialmente los registros `x10`-`x15`. Utiliza los puertos de lectura del banco de registros (`Rs1`, `Rs2`) que normalmente usaría la etapa Decode, "robándolos" por 3 ciclos.
    *   *Cálculo de Stride:* Calcula el salto de fila para la matriz B (`stride_B = N * 4`) para optimizar el acceso a columnas.

### 3.2. Bucles de Control (I, J)
*   **LOOP_I:** Inicializa el contador de filas ($i$) y reinicia los punteros de columna.
*   **LOOP_J:** Inicializa el contador de columnas ($j$).
    *   **Limpieza del Acumulador:** Emite una micro-operación `FSUB f4, f0, f0` (asumiendo f0=0) para poner el registro acumulador `f4` en 0.0.

### 3.3. Núcleo de Cálculo (K) - "El Pipeline Interno"
Para cada elemento del producto punto, la FSM cicla por estos estados:

1.  **CALC_LOAD_A:**
    *   Calcula dirección de $A[i][k]$.
    *   Emite señal de lectura de memoria (`LW`).
    *   Destino: Registro FP `f1`.
2.  **CALC_LOAD_B:**
    *   Calcula dirección de $B[k][j]$.
    *   Emite señal de lectura de memoria (`LW`).
    *   Destino: Registro FP `f2`.
3.  **CALC_MAC (Multiply-Accumulate):**
    *   Ordena a la FPU: `FMUL f1, f2 -> f3` (Multiplicación temporal).
4.  **CALC_ADD:**
    *   Ordena a la FPU: `FADD f3, f4 -> f4` (Acumulación en `f4`).
    *   Incrementa $k$. Si $k < K$, vuelve a `CALC_LOAD_A`.

### 3.4. Escritura y Actualización
*   **SAVE_RES:** Una vez terminado el bucle $k$, el valor en `f4` es el resultado final de la celda $C[i][j]$.
    *   Calcula dirección de $C[i][j]$.
    *   Emite señal de escritura en memoria (`SW`) del registro `f4`.
*   **UPDATE_J / UPDATE_I:** Actualiza contadores y punteros base para la siguiente celda.

---

## 4. Mecanismos de Control de Hardware

### 4.1. Inyección de Señales ("Modo Secuestro")
El módulo tiene salidas (`u_RegWrite`, `u_MemWrite`, etc.) que van al `controller.v`. Cuando `micro_busy` es 1, el controlador ignora al decodificador de instrucciones y pasa estas señales al pipeline.

### 4.2. Inyección de Direcciones (`u_Address_Injection`)
Para evitar usar la ALU para calcular direcciones (lo que requeriría mover punteros a registros GPR), el acelerador tiene un bus de 32 bits dedicado conectado a la etapa Decode.
*   Cuando quiere acceder a memoria, pone la dirección calculada en este bus y activa `u_AddrSel`.
*   El Datapath inyecta este valor directamente como si fuera el operando 1 (`Rs1`) de una instrucción `LW/SW` con offset 0.

### 4.3. Sincronización con Stalls
El acelerador respeta las señales de pausa del sistema:
*   **Entrada `StallE`:** Si la FPU está ocupada (latencia de operación), el acelerador congela su estado actual (`state <= state`) para no perder la sincronización con el pipeline.
*   **Salida `micro_busy`:** Mientras está activo, fuerza un `StallF` en el procesador principal para que el PC no avance.

---

## 5. Ventajas del Diseño
1.  **Eficiencia de Área:** Reutiliza la ALU y la FPU existentes. No añade sumadores ni multiplicadores extra.
2.  **Rendimiento:** Elimina el overhead de Fetch/Decode. El CPI efectivo para la multiplicación de matrices se acerca al límite teórico de la latencia de la FPU + Memoria.
3.  **Flexibilidad:** Soporta matrices de dimensiones variables (definidas en registros), no solo tamaños fijos.
