## Equipo de pruebas

- CPU: Intel(R) Core(TM) i5-8365U CPU @ 1.60GHz (8 hilos)
- RAM: 31.2 GB
- SO: Ubuntu 24.04.4 LTS (kernel 6.17.0-23-generic)
- Fecha: 2026-12-10 (R, Rust y Mojo 21:17; Python 21:51)
- Ejecuciones por lenguaje: 5
- Modo de energia: balanced, con bateria
- Versiones: Python 3.12.3, R 4.3.3, rustc 1.100.1, Mojo 1.2.0

## Resultados (promedio de 5 ejecuciones, multiplicacion de matrices 1000x1000)

| Lenguaje | Paradigma Dominante | Mecanismo de Ejecucion | Tiempo Promedio (ms) | Memoria Pico (MB) |
| :--- | :--- | :--- | ---: | ---: |
| Python | Multiparadigma (OO, Imperativo, Funcional) | Interpretado (CPython / VM de bytecode) | 174877.45 | 123.59 |
| R | Funcional / Imperativo (vectorizado) | Interpretado / Bytecode VM (GNU R) | 166890.40 | 103.46 |
| Rust | Multiparadigma (Imperativo, Funcional) | Compilacion nativa AOT (LLVM) | 2383.78 | 24.70 |
| Mojo | Multiparadigma (Imperativo, OO, Funcional) | Compilacion nativa (MLIR + LLVM) | 2236.74 | 32.57 |

Rango de tiempos por lenguaje (min - max, ms):

- Python: 164840.02 - 178465.35
- R: 165886.00 - 169707.00
- Rust: 2126.14 - 2631.39
- Mojo: 2209.60 - 2262.25
