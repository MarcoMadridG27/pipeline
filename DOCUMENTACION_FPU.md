# Documentación de la Unidad de Punto Flotante (FPU)

**Módulo:** `fp_core32`  
**Estándar:** IEEE 754-2008 (Single Precision 32-bit)  
**Integración:** Pipeline RISC-V (Etapa Execute)

---

## 1. Visión General
La FPU (`fp_core32`) es un coprocesador aritmético diseñado para ejecutar operaciones matemáticas sobre números reales representados en formato de punto flotante de 32 bits. Su diseño es modular, delegando la aritmética compleja a sub-módulos especializados (`fp_addsub`, `fp_mul`, `fp_div`) mientras que un controlador central gestiona los casos especiales (NaN, Infinito) y el enrutamiento de datos.

## 2. Especificaciones Técnicas

### 2.1. Formato de Datos
Soporta el formato estándar IEEE 754 de precisión simple:
*   **Bit 31:** Signo (S)
*   **Bits 30-23:** Exponente (E) con sesgo (bias) de 127.
*   **Bits 22-0:** Mantisa (F) o fracción.

### 2.2. Operaciones Soportadas
El módulo responde a un código de operación (`op`) de 3 bits:

| Opcode | Operación | Módulo Interno | Descripción |
| :--- | :--- | :--- | :--- |
| `000` | **FADD** | `fp_addsub_rne` | Suma de punto flotante ($A + B$) |
| `001` | **FSUB** | `fp_addsub_rne` | Resta de punto flotante ($A - B$) |
| `010` | **FMUL** | `fp_mul_rne` | Multiplicación ($A \times B$) |
| `011` | **FDIV** | `fp_div_rne` | División ($A / B$) |
| `100` | **FMIN** | `fpu_min` | Mínimo ($min(A, B)$) |
| `101` | **FMAX** | `fpu_max` | Máximo ($max(A, B)$) |

### 2.3. Modo de Redondeo
Todas las operaciones implementan el modo **Round to Nearest, Ties to Even (RNE)**, que es el modo por defecto en RISC-V y el más común en computación científica para minimizar el error acumulado.

---

## 3. Arquitectura Interna

### 3.1. Pipeline y Latencia
La FPU opera de manera **síncrona con latencia de 1 ciclo** (para esta implementación específica).
1.  **Ciclo 0 (Start):** Se reciben los operandos $A, B$ y la señal `start`.
2.  **Lógica Combinacional:** Los sub-módulos calculan el resultado inmediatamente (desempaquetado, alineación, operación, normalización, redondeo).
3.  **Ciclo 1 (Valid):** El resultado se registra en flip-flops de salida y se levanta la señal `valid_out`.

*Nota:* Aunque la lógica interna es combinacional compleja, el registro de salida aísla el camino crítico de la etapa de Memoria del procesador principal.

### 3.2. Manejo de Casos Especiales (Exceptions)
Antes de activar los módulos aritméticos, un bloque de **Pre-procesamiento** verifica si los operandos son valores especiales. Si se detecta uno, se anula la operación normal (`take_special = 1`) y se devuelve un resultado precalculado inmediatamente.

Casos manejados:
*   **NaN (Not a Number):** Si $A$ o $B$ son NaN, el resultado es NaN canónico (`0x7FC00000`).
*   **Infinito:**
    *   $Inf \pm Finito = Inf$
    *   $Inf \times Inf = Inf$
    *   $Inf - Inf = NaN$ (Operación Inválida)
    *   $0 \times Inf = NaN$
*   **División por Cero:** $X / 0 = \pm Inf$ (con bandera DZ).

### 3.3. Banderas de Estado (Flags)
La FPU genera 5 banderas de excepción conforme al estándar:
*   **NV (Invalid):** Operación inválida (ej. $0/0$, $\sqrt{-1}$).
*   **DZ (Divide by Zero):** División por cero.
*   **OF (Overflow):** El resultado es demasiado grande para representarse.
*   **UF (Underflow):** El resultado es tan pequeño que pierde precisión (subnormal).
*   **NX (Inexact):** El resultado tuvo que ser redondeado.

---

## 4. Detalles de los Sub-módulos

### 4.1. Sumador/Restador (`fp_addsub_rne`)
1.  **Alineación:** Compara exponentes y desplaza la mantisa del número menor hacia la derecha.
2.  **Operación:** Suma o resta las mantisas alineadas (incluyendo el bit implícito).
3.  **Normalización:** Detecta el primer '1' usando un *Priority Encoder* y desplaza la mantisa resultante para restaurar el formato $1.F$. Ajusta el exponente acorde.
4.  **Redondeo:** Aplica RNE usando los bits Guard, Round y Sticky.

### 4.2. Multiplicador (`fp_mul_rne`)
1.  **Multiplicación de Mantisas:** Realiza el producto de 24x24 bits $\to$ 48 bits.
2.  **Suma de Exponentes:** $E_{res} = E_A + E_B - 127$.
3.  **Normalización:** Si el producto es $\ge 2.0$, desplaza a la derecha e incrementa el exponente.
4.  **Redondeo:** Trunca a 23 bits aplicando la lógica RNE.

### 4.3. Divisor (`fp_div_rne`)
Implementa una división de enteros sobre las mantisas extendidas.
*   Calcula $Mantisa_A / Mantisa_B$.
*   Resta exponentes: $E_{res} = E_A - E_B + 127$.
*   Maneja la normalización y el redondeo final.

---

## 5. Integración con el Sistema
La FPU se conecta al procesador mediante un protocolo de **Handshaking**:
1.  El procesador pone los datos y levanta `FPUStartE`.
2.  La `hazard_unit` detecta esto y congela el pipeline (`Stall`).
3.  La FPU procesa.
4.  Cuando termina, levanta `valid_out`.
5.  La `hazard_unit` libera el stall y el resultado se escribe en la etapa Memory.

Este diseño desacoplado permite, en teoría, cambiar esta FPU por una de múltiples ciclos (pipelined) sin cambiar la lógica del procesador, solo ajustando el tiempo de espera.
