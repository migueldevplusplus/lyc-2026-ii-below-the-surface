#!/usr/bin/env bash
# ----------------------------------------------------------------------------
# Benchmark de los 4 lenguajes (Python, R, Rust, Mojo) en Linux.
#
# Uso (desde cualquier carpeta):
#   bash TEMA2/benchmark/scripts/run_benchmark.sh
#
# Variables opcionales:
#   RUNS=5            ejecuciones por lenguaje
#   MOJO_ENV=~/mojo-env   carpeta del entorno pixi donde se instalo Mojo
#   LENGUAJES="python r rust mojo"   cuales medir
#
# Requisitos: bash, awk, /usr/bin/time (GNU time). Un lenguaje cuya
# herramienta no este instalada se omite con un aviso.
#
# Tiempo:  el que imprime cada programa (tiempo_ms), solo la multiplicacion.
# Memoria: "Maximum resident set size" de /usr/bin/time -v (proceso completo).
# ----------------------------------------------------------------------------
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE="$(dirname "$SCRIPT_DIR")"
RUNS="${RUNS:-5}"
MOJO_ENV="${MOJO_ENV:-$HOME/mojo-env}"

# Se guarda el python3 del sistema ANTES de activar el entorno de Mojo,
# porque ese entorno trae su propio python3 y lo pondria primero en el PATH
PYTHON_BIN="${PYTHON_BIN:-$(command -v python3 || true)}"

# Rust (rustup) y Mojo (pixi) se instalan en el usuario: se agregan al PATH
[ -d "$HOME/.cargo/bin" ] && export PATH="$HOME/.cargo/bin:$PATH"
PIXI="$HOME/.pixi/bin/pixi"
if ! command -v mojo >/dev/null && [ -x "$PIXI" ] && [ -f "$MOJO_ENV/pixi.toml" ]; then
    # Activa el entorno de Mojo (sin esto no encuentra su libreria estandar)
    eval "$("$PIXI" shell-hook --manifest-path "$MOJO_ENV/pixi.toml")"
fi
LENGUAJES="${LENGUAJES:-python r rust mojo}"

BIN_DIR="$BASE/bin"
RES_DIR="$BASE/resultados"
CSV="$RES_DIR/benchmark.csv"
TABLA="$RES_DIR/tabla.md"
mkdir -p "$BIN_DIR" "$RES_DIR"

if [ ! -x /usr/bin/time ]; then
    echo "Falta GNU time: sudo apt install time" >&2
    exit 1
fi

# --- 1. Especificaciones del equipo ---------------------------------------
cpu=$(LC_ALL=C lscpu | awk -F: '/Model name/ {sub(/^ +/, "", $2); print $2; exit}')
nucleos=$(nproc)
ram=$(awk '/MemTotal/ {printf "%.1f GB", $2/1024/1024}' /proc/meminfo)
so=$(. /etc/os-release && echo "$PRETTY_NAME")
kernel=$(uname -r)

{
    echo "## Equipo de pruebas"
    echo
    echo "- CPU: $cpu ($nucleos hilos)"
    echo "- RAM: $ram"
    echo "- SO: $so (kernel $kernel)"
    echo "- Fecha: $(date '+%Y-%m-%d %H:%M')"
    echo "- Ejecuciones por lenguaje: $RUNS"
    echo
} > "$TABLA"
cat "$TABLA"

# --- 2. Preparar el comando de cada lenguaje ------------------------------
declare -A PROG ARCH NOMBRE PARADIGMA MECANISMO
NOMBRE[python]="Python";  PARADIGMA[python]="Multiparadigma (OO, Imperativo, Funcional)"; MECANISMO[python]="Interpretado (CPython / VM de bytecode)"
NOMBRE[r]="R";            PARADIGMA[r]="Funcional / Imperativo (vectorizado)";            MECANISMO[r]="Interpretado / Bytecode VM (GNU R)"
NOMBRE[rust]="Rust";      PARADIGMA[rust]="Multiparadigma (Imperativo, Funcional)";      MECANISMO[rust]="Compilacion nativa AOT (LLVM)"
NOMBRE[mojo]="Mojo";      PARADIGMA[mojo]="Multiparadigma (Imperativo, OO, Funcional)";  MECANISMO[mojo]="Compilacion nativa (MLIR + LLVM)"

disponibles=()
for leng in $LENGUAJES; do
    case "$leng" in
        python)
            if [ -n "$PYTHON_BIN" ]; then
                PROG[python]="$PYTHON_BIN"; ARCH[python]="$BASE/python/main.py"
                echo "Python: $("$PYTHON_BIN" --version 2>&1) ($PYTHON_BIN)"
                disponibles+=(python)
            else echo "AVISO: python3 no esta instalado, se omite"; fi ;;
        r)
            if command -v Rscript >/dev/null; then
                PROG[r]="Rscript"; ARCH[r]="$BASE/r/main.R"
                echo "R: $(Rscript --version 2>&1 | head -n1)"
                disponibles+=(r)
            else echo "AVISO: Rscript no esta instalado, se omite"; fi ;;
        rust)
            if command -v cargo >/dev/null; then
                echo "Rust: $(rustc --version) -> compilando (release)..."
                (cd "$BASE/rust" && cargo build --release --quiet)
                cp "$BASE/rust/target/release/matmul_benchmark" "$BIN_DIR/matmul_rust"
                PROG[rust]="$BIN_DIR/matmul_rust"
                disponibles+=(rust)
            else echo "AVISO: cargo no esta instalado, se omite"; fi ;;
        mojo)
            if command -v mojo >/dev/null; then
                echo "Mojo: $(mojo --version 2>&1 | head -n1) -> compilando (-O3)..."
                mojo build -O3 "$BASE/mojo/main.mojo" -o "$BIN_DIR/matmul_mojo"
                PROG[mojo]="$BIN_DIR/matmul_mojo"
                disponibles+=(mojo)
            else echo "AVISO: mojo no encontrado (usa MOJO_ENV=/ruta/entorno-pixi), se omite"; fi ;;
        *) echo "AVISO: lenguaje desconocido '$leng'" ;;
    esac
done
echo

# --- 3. Ejecutar y medir ---------------------------------------------------
echo "lenguaje,run,tiempo_ms,memoria_mb,checksum" > "$CSV"
TMP_OUT=$(mktemp); TMP_TIME=$(mktemp)
trap 'rm -f "$TMP_OUT" "$TMP_TIME"' EXIT

for leng in "${disponibles[@]}"; do
    echo "== ${NOMBRE[$leng]} =="
    for run in $(seq 1 "$RUNS"); do
        # Las rutas van entre comillas porque pueden tener espacios
        cmd=("${PROG[$leng]}")
        if [ -n "${ARCH[$leng]:-}" ]; then cmd+=("${ARCH[$leng]}"); fi
        /usr/bin/time -v -o "$TMP_TIME" "${cmd[@]}" > "$TMP_OUT"
        ms=$(grep -o 'tiempo_ms= *[0-9.]*' "$TMP_OUT" | grep -o '[0-9.]*$')
        cs=$(grep -o 'checksum= *[0-9.e+]*' "$TMP_OUT" | grep -o '[0-9.e+]*$')
        kb=$(awk -F: '/Maximum resident set size/ {gsub(/ /, "", $2); print $2}' "$TMP_TIME")
        mb=$(awk -v kb="$kb" 'BEGIN {printf "%.2f", kb/1024}')
        echo "  Run $run: $ms ms  |  $mb MB  |  checksum=$cs"
        echo "$leng,$run,$ms,$mb,$cs" >> "$CSV"
    done
done
echo

# --- 4. Tabla Markdown con promedios --------------------------------------
{
    echo "## Resultados (promedio de $RUNS ejecuciones)"
    echo
    echo "| Lenguaje | Paradigma Dominante | Mecanismo de Ejecucion | Tiempo Promedio (ms) | Memoria Pico (MB) |"
    echo "| :--- | :--- | :--- | ---: | ---: |"
    for leng in "${disponibles[@]}"; do
        prom=$(awk -F, -v l="$leng" '$1 == l {t += $3; m += $4; c++}
               END {printf "%.2f | %.2f", t/c, m/c}' "$CSV")
        echo "| ${NOMBRE[$leng]} | ${PARADIGMA[$leng]} | ${MECANISMO[$leng]} | $prom |"
    done
} >> "$TABLA"

tail -n +$(( $(grep -n '^## Resultados' "$TABLA" | cut -d: -f1) )) "$TABLA"
echo
echo "Datos por ejecucion: $CSV"
echo "Tabla completa:      $TABLA"
