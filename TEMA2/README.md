# Tema 2: Los Lenguajes de Programación

**Grupo:** Below the Surface  
**Asignatura:** Lenguajes y Compiladores (2026-II) - UNEG  

## Defensas Individuales

**Video completo de la defensa (todos los integrantes):** [Ver video en Google Drive](https://drive.google.com/file/d/1qa5mfSqUJqp7E8OsMI8cEpkfV_8jb0po/view?usp=sharing) (registrado en [`Link del video.txt`](Link%20del%20video.txt)).

| Integrante | Actividad Asignada | Enlace de Defensa |
| :--- | :--- | :--- |
| Samuel Prado | Actividad II (Rust / Mojo) | [Ver en video completo](https://drive.google.com/file/d/1qa5mfSqUJqp7E8OsMI8cEpkfV_8jb0po/view?usp=sharing) |
| Josmer Azocar | Actividad I y II (Python / R) | [Ver en video completo](https://drive.google.com/file/d/1qa5mfSqUJqp7E8OsMI8cEpkfV_8jb0po/view?usp=sharing) |
| Miguel Mora | Actividad III: DSL AVIOR (`dsl_drones/`) | [Video individual](https://drive.google.com/file/d/1mhSxIWNh2q6JDd1UKwAcKGkw0IU3v7WZ/view?usp=sharing) / [Video completo](https://drive.google.com/file/d/1qa5mfSqUJqp7E8OsMI8cEpkfV_8jb0po/view?usp=sharing) |
| Josue Azocar | Consolidación de Benchmark e Informe Final | [Ver en video completo](https://drive.google.com/file/d/1qa5mfSqUJqp7E8OsMI8cEpkfV_8jb0po/view?usp=sharing) |

## Informe de Investigación

Informe final consolidado bajo normas APA (PDF): [`INFLYCTEMA2.pdf`](INFLYCTEMA2.pdf).

## Estructura de la Carpeta

* `INFLYCTEMA2.pdf`: [Informe de investigación bajo normas APA](INFLYCTEMA2.pdf).
* `Link del video.txt`: [Enlace al video completo de la defensa](Link%20del%20video.txt).
* `benchmark/`: Implementaciones y pruebas de rendimiento (R, Python, Rust y Mojo).
  * `python/`: `main.py`.
  * `r/`: `main.R`.
  * `rust/`: proyecto Cargo (`cargo run --release`).
  * `mojo/`: `main.mojo`.
  * `scripts/`: scripts de ejecución/medición (`run_benchmark.sh` para Linux con los 4 lenguajes; Windows/WSL).
  * `analisis/`: análisis léxico y sintáctico (Rust y Mojo; Python y R).
  * `mediciones/`: resultados finales del benchmark (`tabla_final.md` y `benchmark_final.csv` con las 20 corridas).
* `paradigmas/`: Actividad I — matriz descriptiva de los 5 paradigmas y análisis de convergencia multiparadigma (`matriz-paradigmas.md`).
* `dsl_drones/`: Especificación formal (`especificacion_dsl.md`) y escenarios operativos (`escenario_a.avior`, `escenario_b.avior`) del lenguaje AVIOR.

## Paradigmas (Actividad I)

Matriz descriptiva de los 5 paradigmas y análisis de convergencia multiparadigma: [`paradigmas/matriz-paradigmas.md`](paradigmas/matriz-paradigmas.md).

## Benchmark (Actividad II) — multiplicación de matrices 1000x1000 (bucles puros)

Análisis léxico y sintáctico: [`analisis-lexico-sintactico-rust-mojo.md`](benchmark/analisis/analisis-lexico-sintactico-rust-mojo.md) y [`analisis-lexico-sintactico-python-r.md`](benchmark/analisis/analisis-lexico-sintactico-python-r.md).

Algoritmo común (Python, R, Rust y Mojo):
- Matrices planas *row-major* `N x N` (`N = 1000`), tipo `f64` / `Float64`.
- Inicialización determinista (fuera de la región medida): `A[i] = (i % 100) / 10`, `B[i] = (i % 100) / 20`.
- Multiplicación con triple bucle anidado `i-j-k` (bucles puros, sin BLAS/SIMD/hilos).
- Se imprime `tiempo_ms` y `checksum` para validar la corrida.

### Ejecución

* **R:** `Rscript benchmark/r/main.R`
* **Python:** `python3 benchmark/python/main.py`
* **Rust:** `cd benchmark/rust && cargo run --release`
* **Mojo:** `mojo run benchmark/mojo/main.mojo`

### Benchmark automatizado (Linux)

Instalación de dependencias (Ubuntu/Debian):

```bash
sudo apt install time r-base-core                                 # GNU time y R
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh   # Rust (cargo)
curl -fsSL https://pixi.sh/install.sh | sh                        # pixi (gestor de Mojo)
mkdir -p ~/mojo-env && cd ~/mojo-env                              # Mojo 1.2 en ~/mojo-env
pixi init -c https://conda.modular.com/max -c conda-forge && pixi add mojo
```

Ejecución (5 corridas por lenguaje):

```bash
bash TEMA2/benchmark/scripts/run_benchmark.sh
# Variables opcionales:
#   RUNS=5  MOJO_ENV=~/mojo-env  LENGUAJES="python r rust mojo"
```

El script muestra CPU, RAM y SO; compila Rust (`cargo build --release`) y Mojo (`mojo build -O3`);
ejecuta cada lenguaje `RUNS` veces con `/usr/bin/time -v`; y genera `benchmark/resultados/benchmark.csv`
(una fila por corrida) y `benchmark/resultados/tabla.md` (promedios en Markdown).

- **Tiempo:** el `tiempo_ms` que imprime cada programa (solo la multiplicación, sin inicialización ni arranque del intérprete).
- **Memoria pico:** `Maximum resident set size` del proceso completo (incluye intérprete/runtime), promediado entre corridas.
- El `checksum` debe ser idéntico en los cuatro lenguajes (`12251250000.000000` para N=1000).
- Python y R tardan varios minutos por corrida (Python ≈ 5 min en un i5-8365U, así que 5 corridas ≈ 25 min); cierra otros programas y conecta el equipo a la corriente.

### Resultados

Equipo: Intel Core i5-8365U (8 hilos), 31.2 GB RAM, Ubuntu 24.04.4 LTS (kernel 6.17), perfil de energía *balanced* con batería.
Versiones: Python 3.12.3, R 4.3.3, rustc 1.100.1, Mojo 1.2.0. Promedio de 5 ejecuciones; checksum `12251250000` idéntico en las 20 corridas.

| Lenguaje | Paradigma Dominante | Mecanismo de Ejecución | Tiempo Promedio (ms) | Memoria Pico (MB) |
| :--- | :--- | :--- | ---: | ---: |
| Python | Multiparadigma (OO, Imperativo, Funcional) | Interpretado (CPython / VM de bytecode) | 174877.45 | 123.59 |
| R | Funcional / Imperativo (vectorizado) | Interpretado / Bytecode VM (GNU R) | 166890.40 | 103.46 |
| Rust | Multiparadigma (Imperativo, Funcional) | Compilación nativa AOT (LLVM) | 2383.78 | 24.70 |
| Mojo | Multiparadigma (Imperativo, OO, Funcional) | Compilación nativa (MLIR + LLVM) | 2236.74 | 32.57 |

Detalle por corrida y rangos mínimo–máximo en `benchmark/mediciones/`.

> Los resultados/mediciones se generan al ejecutar en cada máquina (la carpeta `benchmark/resultados/` y `benchmark/bin/` están ignoradas por git).

## DSL AVIOR (Actividad III)

Especificación formal del lenguaje AVIOR: [`dsl_drones/especificacion_dsl.md`](dsl_drones/especificacion_dsl.md). Escenarios operativos: [`escenario_a.avior`](dsl_drones/escenario_a.avior) y [`escenario_b.avior`](dsl_drones/escenario_b.avior).
