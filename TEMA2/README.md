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

* `informe/informe_final.pdf`: Informe de investigación bajo normas APA.
* `benchmark/`: Implementaciones y pruebas de rendimiento en R, Python, Rust y Mojo.
* `dsl_drones/`: Especificación formal (`especificacion_dsl.md`) y escenarios operativos (`escenario_a.avior`, `escenario_b.avior`) del lenguaje AVIOR.

## Ejecución del Benchmark (Actividad II)

* **R:** `Rscript benchmark/r/main.R`
* **Python:** `python3 benchmark/python/main.py`
* **Rust:** `cd benchmark/rust && cargo run --release`
* **Mojo:** `mojo run benchmark/mojo/main.mojo`
