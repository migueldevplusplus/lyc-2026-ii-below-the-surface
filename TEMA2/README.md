# Tema 2: Los Lenguajes de Programación

**Grupo:** Below the Surface  
**Asignatura:** Lenguajes y Compiladores (2026-II) - UNEG  

## Defensas Individuales

| Integrante | Actividad Asignada | Enlace de Defensa |
| :--- | :--- | :--- |
| Integrante 1 | Actividad II (Rust / Mojo) | [Pendiente] |
| Integrante 2 | Actividad I y II (Python / R) | [Pendiente] |
| Miguel Mora | Actividad III: DSL AVIOR (`dsl_drones/`) | [Ver video en Google Drive](https://drive.google.com/file/d/1mhSxIWNh2q6JDd1UKwAcKGkw0IU3v7WZ/view?usp=sharing) |
| Integrante 4 | Consolidación de Benchmark e Informe Final | [Pendiente] |

## Estructura de la Carpeta

* `benchmark/`: Implementaciones y pruebas de rendimiento (R, Python, Rust y Mojo).
  * `rust/`: proyecto Cargo (`cargo run --release`).
  * `mojo/`: `main.mojo`.
  * `scripts/`: scripts de ejecución/medición (Windows/WSL).
  * `analisis/`: análisis léxico y sintáctico (Rust y Mojo).
* `dsl_drones/`: Especificación formal (`especificacion_dsl.md`) y escenarios operativos (`escenario_a.avior`, `escenario_b.avior`) del lenguaje AVIOR.
* `informe/`: Informe de investigación bajo normas APA.

## Benchmark (Actividad II) — multiplicación de matrices 1000x1000 (bucles puros)

Algoritmo común (Rust/Mojo):
- Matrices planas *row-major* `N x N` (`N = 1000`), tipo `f64` / `Float64`.
- Inicialización determinista (fuera de la región medida): `A[i] = (i % 100) / 10`, `B[i] = (i % 100) / 20`.
- Multiplicación con triple bucle anidado `i-j-k` (bucles puros, sin BLAS/SIMD/hilos).
- Se imprime `tiempo_ms` y `checksum` para validar la corrida.

### Ejecución

* **R:** `Rscript benchmark/r/main.R`
* **Python:** `python3 benchmark/python/main.py`
* **Rust:** `cd benchmark/rust && cargo run --release`
* **Mojo:** `mojo run benchmark/mojo/main.mojo`

> Los resultados/mediciones se generan al ejecutar en cada máquina (la carpeta `benchmark/resultados/` y `benchmark/bin/` están ignoradas por git).