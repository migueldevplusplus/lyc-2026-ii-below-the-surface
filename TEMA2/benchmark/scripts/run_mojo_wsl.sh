#!/usr/bin/env bash
# ----------------------------------------------------------------------------
# Compila y mide el benchmark de Mojo dentro de WSL (Linux nativo).
# Uso:
#   MOJO_BIN=/root/mojo-env/bin/mojo bash scripts/run_mojo_wsl.sh
# Requisitos: mojo 1.2+ y python3 (para medir el RSS máximo del hijo).
# ----------------------------------------------------------------------------
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODULE_DIR="$(dirname "$SCRIPT_DIR")"
MOJO_BIN="${MOJO_BIN:-mojo}"
RUNS="${RUNS:-3}"

BIN_DIR="$MODULE_DIR/bin"
RES_DIR="$MODULE_DIR/resultados"
EXE="$BIN_DIR/matmul_mojo"
mkdir -p "$BIN_DIR" "$RES_DIR"

echo "== Compilando Mojo (-O3, target CPU del host) =="
"$MOJO_BIN" build -O3 "$MODULE_DIR/mojo/matmul.mojo" -o "$EXE"

CSV="$RES_DIR/mojo_wsl.csv"
echo "lenguaje,entorno,run,tiempo_ms,pared_ms,memoria_mb,checksum" > "$CSV"

total_ms=0
total_mb=0
for run in $(seq 1 "$RUNS"); do
    line=$(python3 - "$EXE" <<'PY'
import re, resource, subprocess, sys, time
exe = sys.argv[1]
t0 = time.perf_counter()
r = subprocess.run([exe], capture_output=True, text=True)
wall = (time.perf_counter() - t0) * 1000.0
rss = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss / 1024.0
ms = re.search(r"tiempo_ms=\s*([0-9.]+)", r.stdout)
cs = re.search(r"checksum=\s*([0-9.]+)", r.stdout)
print(f"{float(ms.group(1)):.3f},{wall:.3f},{rss:.3f},{cs.group(1)}")
PY
)
    IFS=',' read -r ms wall mb cs <<< "$line"
    echo "Run $run: interno=${ms} ms  pared=${wall} ms  pico=${mb} MB  checksum=${cs}"
    echo "Mojo,WSL2 Ubuntu 24.04,$run,$ms,$wall,$mb,$cs" >> "$CSV"
    total_ms=$(python3 -c "print($total_ms + $ms)")
    total_mb=$(python3 -c "print($total_mb + $mb)")
done

python3 -c "print(f'PROMEDIO Mojo/WSL: {$total_ms/$RUNS:.3f} ms  {$total_mb/$RUNS:.3f} MB')"
echo "Resultados: $CSV"
