# ============================================================================
# Benchmark: multiplicación de matrices 1000x1000 con bucles puros
# Lenguaje: Mojo 1.2.0 (compilado con `mojo build -O3`)
#
# Mismo algoritmo que Rust, Python y R:
#   para i en 0..N:
#     para j en 0..N:
#       acc = 0
#       para k en 0..N:
#         acc += A[i][k] * B[k][j]
#       C[i][j] = acc
#
# Matrices como listas planas (row-major) de Float64.
# ============================================================================

from std.time import perf_counter_ns


comptime N = 1000


def main():
    # Tres matrices de N*N Float64: A, B y C (24 MB en total).
    var a = List[Float64](length=N * N, fill=0.0)
    var b = List[Float64](length=N * N, fill=0.0)
    var c = List[Float64](length=N * N, fill=0.0)

    # Inicialización determinista (no se mide).
    for i in range(N * N):
        a[i] = Float64(i % 100) / 10.0
        b[i] = Float64(i % 100) / 20.0

    # --- Región medida: solo la multiplicación ---
    var start = perf_counter_ns()

    for i in range(N):
        for j in range(N):
            var acc: Float64 = 0.0
            for k in range(N):
                acc += a[i * N + k] * b[k * N + j]
            c[i * N + j] = acc

    var elapsed_ms = Float64(perf_counter_ns() - start) / 1_000_000.0

    # Checksum: impide que el optimizador elimine el cálculo y permite
    # comprobar que los cuatro lenguajes producen el mismo resultado.
    var checksum: Float64 = 0.0
    for value in c:
        checksum += value

    print(
        "lenguaje=mojo n=",
        N,
        " tiempo_ms=",
        elapsed_ms,
        " checksum=",
        checksum,
    )
