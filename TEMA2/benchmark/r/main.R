# ============================================================================
# Benchmark: multiplicacion de matrices 1000x1000 con bucles puros
# Lenguaje: R (GNU R, interpretado con compilacion a bytecode)
#
# Mismo algoritmo que Rust, Mojo y Python:
#   para i en 0..N:
#     para j en 0..N:
#       suma = 0
#       para k en 0..N:
#         suma += A[i][k] * B[k][j]
#       C[i][j] = suma
#
# Matrices como vectores planos (row-major) de doubles. Sin %*%.
# R indexa desde 1, por eso cada indice lleva "+ 1".
# Uso: Rscript main.R [n]   (n opcional, por defecto 1000)
# ============================================================================

N <- 1000L

crear_matriz <- function(n, divisor) {
  # Inicializacion determinista (no se mide), igual que en Rust y Mojo
  m <- numeric(n * n)
  for (i in 0:(n * n - 1)) {
    m[i + 1] <- (i %% 100) / divisor
  }
  m
}

multiplicar <- function(a, b, n) {
  # Valida que ambas matrices sean de n x n antes de multiplicar
  if (length(a) != n * n || length(b) != n * n) {
    stop("dimensiones incompatibles")
  }

  res <- numeric(n * n)
  for (i in 0:(n - 1)) {
    for (j in 0:(n - 1)) {
      suma <- 0
      for (k in 0:(n - 1)) {
        suma <- suma + a[i * n + k + 1] * b[k * n + j + 1]
      }
      res[i * n + j + 1] <- suma
    }
  }
  res
}

suma_total <- function(res) {
  # Checksum con bucle simple (sum() de R usa mas precision interna
  # y daria un resultado distinto al de los otros lenguajes)
  total <- 0
  for (valor in res) {
    total <- total + valor
  }
  total
}

main <- function() {
  args <- commandArgs(trailingOnly = TRUE)
  n <- N
  if (length(args) > 0) {
    n <- as.integer(args[1])
  }

  a <- crear_matriz(n, 10)
  b <- crear_matriz(n, 20)

  # --- Region medida: solo la multiplicacion ---
  t0 <- proc.time()[["elapsed"]]
  res <- multiplicar(a, b, n)
  tiempo_ms <- (proc.time()[["elapsed"]] - t0) * 1000

  cat(sprintf("lenguaje=r n=%d tiempo_ms=%.3f checksum=%.6f\n",
              n, tiempo_ms, suma_total(res)))
}

main()
