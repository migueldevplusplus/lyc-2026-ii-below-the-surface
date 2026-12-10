// ============================================================================
// Benchmark: multiplicación de matrices 1000x1000 con bucles puros
// Lenguaje: Rust (edición 2021, compilado con rustc -C opt-level=3)
//
// Algoritmo compartido por los 4 lenguajes del equipo:
//   para i en 0..N:
//     para j en 0..N:
//       acc = 0
//       para k en 0..N:
//         acc += A[i][k] * B[k][j]
//       C[i][j] = acc
//
// Las matrices se representan como arreglos planos (row-major) para que los
// cuatro lenguajes ejecuten exactamente la misma cantidad de operaciones y
// accesos a memoria.
// ============================================================================

use std::time::Instant;

const N: usize = 1000;

fn main() {
    // Tres matrices de N*N Float64: A, B y C (24 MB en total).
    let mut a = vec![0.0f64; N * N];
    let mut b = vec![0.0f64; N * N];
    let mut c = vec![0.0f64; N * N];

    // Inicialización determinista (no se mide): evita que el compilador
    // conozca los valores y permite reproducir el checksum.
    for i in 0..N * N {
        a[i] = (i % 100) as f64 / 10.0;
        b[i] = (i % 100) as f64 / 20.0;
    }

    // --- Región medida: solo la multiplicación ---
    let t0 = Instant::now();

    for i in 0..N {
        for j in 0..N {
            let mut acc = 0.0f64;
            for k in 0..N {
                acc += a[i * N + k] * b[k * N + j];
            }
            c[i * N + j] = acc;
        }
    }

    let elapsed_ms = t0.elapsed().as_secs_f64() * 1000.0;

    // Checksum: impide que el optimizador elimine el cálculo y permite
    // comprobar que los cuatro lenguajes producen el mismo resultado.
    let checksum: f64 = c.iter().sum();

    println!(
        "lenguaje=rust n={} tiempo_ms={:.3} checksum={:.6}",
        N, elapsed_ms, checksum
    );
}
