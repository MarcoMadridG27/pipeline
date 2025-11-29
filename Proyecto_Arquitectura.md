# CS3051 Arquitectura de Computadores 2025-II
{cwilliams, ladanaque, jgonzalez}@utec.edu.pe
13 de noviembre de 2025

## 1. Objetivos del Proyecto
El objetivo principal es diseñar un procesador de 32 bits basado en el conjunto de instrucciones RISC-V (extensión RV32I base, con soporte parcial para la extensión F de Floating Point) que implemente una microarquitectura pipeline segmentada. Los objetivos específicos son:
1. Demostrar el funcionamiento del Datapath y la Unidad de Control del procesador pipeline básico (RV32I), incluyendo el manejo de riesgos.
2. Integrar y mostrar la operación de instrucciones de Floating Point (FP) previamente diseñadas, gestionando sus latencias.
3. Diseñar e implementar una pseudo-instrucción optimizada para la multiplicación de matrices FP, y analizar su rendimiento (CPI) en el pipeline.

## 2. Especificaciones Técnicas

### 2.1. Procesador Pipeline Básico
Requisito 1: Funcionamiento Básico de Datapath y Control.
Implementar la arquitectura RISC-V32I con un pipeline de 5 etapas (IF, ID, EX, MEM, WB) o una segmentación similar.
El diseño debe incluir la lógica de manejo de riesgos (data hazards, control hazards) mediante técnicas como forwarding e stalling.
Se debe simular y documentar el flujo de datos y señales de control para instrucciones tipo R, I (aritmético-lógicas y lw/sw), y J.

### 2.2. Operaciones de Floating Point (FP)
Requisito 2: Integración de Instrucciones FP.
El procesador debe ser capaz de ejecutar operaciones FP: FADD.S, FMUL.S, FDIV.S y al menos dos adicionales.
Documentar cómo se gestionan las latencias múltiples dentro del pipeline.

### 2.3. Acelerador de Multiplicación de Matrices
Requisito 3: Pseudo-Instrucción MATMUL.FP.
Se diseñará una pseudo-instrucción que implemente la multiplicación de matrices FP.
Dos caminos:
1. Lógica dedicada tipo SIMD.
2. Secuencia de microoperaciones optimizada usando FP + load/store.
Se requiere análisis de rendimiento (CPI).

## 3. Metodología y Entrega
1. Diseño: Diagramas del datapath, unidades FP y manejo de riesgos.
2. Implementación: Código RTL o herramienta de simulación.
3. Pruebas: Forwarding, stalls, instrucciones FP y MATMUL.FP.
4. Informe: Análisis, resultados y conclusiones.

## 4. Preguntas Guía
### Diseño
- ¿Cómo se modificó el pipeline de 5 etapas para incluir bypasses y unidades FP?
- ¿Qué data hazards aparecen entre registros enteros y FP?
- ¿Cómo se gestionan las latencias FP?
- ¿Formato de MATMUL.FP y su secuencia interna?

### Implementación
- ¿Cómo se generan señales de control para instrucciones FP?
- ¿Cómo se integran las AU-FP con el datapath?
- ¿Stalls necesarios (ej. FLW → FADD)?
- ¿CPI de MATMUL.FP vs loop estándar?

