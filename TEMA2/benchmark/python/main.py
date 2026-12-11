# ============================================================================
# Benchmark: multiplicacion de matrices 1000x1000 con bucles puros
# Lenguaje: Python 3 (CPython, interpretado)
#
# Mismo algoritmo que Rust, Mojo y R:
#   para i en 0..N:
#     para j en 0..N:
#       suma = 0
#       para k en 0..N:
#         suma += A[i][k] * B[k][j]
#       C[i][j] = suma
#
# Matrices como listas planas (row-major) de floats. Sin NumPy.
# Uso: python3 main.py [n]   (n opcional, por defecto 1000)
# ============================================================================

import sys
import time

N = 1000


def crear_matriz(n, divisor):
    # Inicializacion determinista (no se mide), igual que en Rust y Mojo
    m = [0.0] * (n * n)
    for i in range(n * n):
        m[i] = (i % 100) / divisor
    return m


def multiplicar(a, b, n):
    # Valida que ambas matrices sean de n x n antes de multiplicar
    if len(a) != n * n or len(b) != n * n:
        raise ValueError("dimensiones incompatibles")

    c = [0.0] * (n * n)
    for i in range(n):
        for j in range(n):
            suma = 0.0
            for k in range(n):
                suma += a[i * n + k] * b[k * n + j]
            c[i * n + j] = suma
    return c


def suma_total(c):
    # Checksum con bucle simple (sum() de Python usa otra forma de sumar
    # y daria un resultado distinto al de los otros lenguajes)
    total = 0.0
    for valor in c:
        total += valor
    return total


def main():
    n = N
    if len(sys.argv) > 1:
        n = int(sys.argv[1])

    a = crear_matriz(n, 10.0)
    b = crear_matriz(n, 20.0)

    # --- Region medida: solo la multiplicacion ---
    t0 = time.perf_counter()
    c = multiplicar(a, b, n)
    tiempo_ms = (time.perf_counter() - t0) * 1000.0

    print(f"lenguaje=python n={n} tiempo_ms={tiempo_ms:.3f} checksum={suma_total(c):.6f}")


if __name__ == "__main__":
    main()
