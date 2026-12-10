# Análisis léxico y sintáctico: Rust vs. Mojo

**Asignación II — Lenguajes y Compiladores (Tema 2)**
**Integrante 1:** Rust + Mojo

Este documento compara, desde el punto de vista de un compilador, los dos lenguajes
usados en el benchmark de multiplicación de matrices 1000×1000. El análisis se hace
en dos fases: **léxica** (cómo se parte el texto fuente en tokens) y **sintáctica**
(cómo se agrupan esos tokens en estructuras válidas: bucles, condicionales y
funciones). Al final se contrastan ambos lenguajes con el código real del módulo:

- `rust/matmul.rs`
- `mojo/matmul.mojo`

---

## 0. Resumen ejecutivo

| Aspecto | Rust | Mojo |
|---|---|---|
| Modelo de bloques | Llaves `{ }` | **Indentación** + `:` |
| Fin de sentencia | `;` obligatorio | `;` opcional (solo separa) |
| Comentarios | `//`, `/* */` (anidables) | Solo `#` (no hay bloque) |
| Función principal | `fn main()` | `def main():` |
| Bucle for | `for i in 0..N { }` (iterador) | `for i in range(N):` |
| Condicional | `if cond { } else { }` | `if cond:` / `else:` |
| Declaración de variable | `let` / `let mut` | `var` / `ref` |
| Constante de compilación | `const N: usize = 1000;` | `comptime N = 1000` |
| Macro / impresión | `println!(...)` (macro, usa `!`) | `print(...)` (función normal) |
| Tipado | Estático y nominal | Estático, con inferencia y `comptime` |

La diferencia léxica más profunda no son las palabras clave, sino **cómo se
delimitan los bloques**: Rust usa tokens de llave y el espacio en blanco es
irrelevante; Mojo usa la **sangría** como token implícito (`INDENT` / `DEDENT`) y
el `:` como cierre de cabecera, igual que Python.

---

## 1. Análisis léxico

### 1.1 Alfabeto y codificación

**Rust.** El código fuente es texto UTF-8. Los identificadores admiten caracteres
Unicode bajo las propiedades `XID_Start` / `XID_Continue`, además del guion bajo
`_`. Existe la forma *raw identifier* `r#type` para usar una palabra reservada como
nombre. Un BOM UTF-8 al inicio se tolera (se ignora).

**Mojo.** El código fuente es Unicode UTF-8 **sin BOM** (el BOM es un error). Los
identificadores regulares son **solo ASCII**:

```text
identifier → [a-zA-Z_][a-zA-Z0-9_]*
```

Para nombres no ASCII o con espacios existe el *identificador escapado* entre
backticks: `` `日本語の変数` ``, `` `struct` ``. Es decir, Mojo separa explícitamente
"texto libre" (comentarios y cadenas, que sí admiten Unicode) de "nombres"
(ASCII estricto).

### 1.2 Clases de tokens

Ambos lenguajes producen las mismas grandes familias de tokens, pero con reglas
distintas:

| Familia | Rust | Mojo |
|---|---|---|
| Identificadores | Unicode XID + `_`, raw `r#id` | ASCII `[A-Za-z_][A-Za-z0-9_]*`, escapados con backticks |
| Palabras reservadas | ~50 estrictas + reservadas futuras | Lista cerrada y corta (ver 1.3) |
| Literales | enteros con sufijo (`42u8`), flotantes (`1.0f64`), `char` (`'a'`), cadenas, cadenas raw (`r"..."`, `r#"..."#`), bytes (`b"..."`), `true`/`false` | enteros y flotantes (con `_` como separador: `1_000_000`), cadenas, `True`/`False`/`None`/`Self` como palabras clave literales |
| Operadores | aritméticos, lógicos, bit a bit, comparación, asignación compuesta, rangos `..`/`..=`, `?`, `&`, `*`, `|x|` (closures) | aritméticos (`+ - * / // % **`), comparación, lógicos `and/or/not`, bit a bit, asignación compuesta, `^` (transferencia de propiedad), `->`, `:=` |
| Delimitadores | `( ) [ ] { }`, `,` `;` `:` `::` `->` `=>` `#` `@` `$` `'` | `( ) [ ] { }`, `,` `;` `:` `.` `->` `@` `=` `^` `` ` `` `#` |
| Comentarios | `//`, `/* */` (anidables), doc `///` y `//!` | `#` hasta fin de línea; **no hay comentario de bloque** |
| Espacio/sangría | Irrelevante (solo separa tokens) | **Significativa**: define bloques |

Un detalle léxico importante del benchmark: en Rust la impresión es
`println!(...)`, donde `!` marca una **invocación de macro**; en Mojo `print(...)`
es una llamada de función normal y `!` **no existe como token** (usarlo suelto es
error). Del mismo modo, `?` y `$` son válidos en Rust (operador `?`, metavariable
de macro `$x`) pero **no existen** en Mojo.

### 1.3 Palabras reservadas

**Rust (strict keywords, edición 2021):**

```
as break const continue crate else enum extern false fn for if impl in
let loop match mod move mut pub ref return self Self static struct super
trait true type unsafe use where while async await dyn
```

Reservadas para el futuro (no usables como identificadores):
`abstract become box do final macro override priv typeof unsized virtual yield try`.
Débiles (solo son palabra clave en contexto): `union`, `'static`, `macro_rules`,
`raw`, `safe`.

**Mojo 1.2 (lista oficial):**

| Grupo | Palabras |
|---|---|
| Control de flujo | `if elif else for while break continue pass return match case with` |
| Errores | `try except finally raise assert` |
| Declaraciones | `def lambda struct trait var ref` |
| Operadores-palabra | `and or not in is` |
| Importación | `import from as` |
| Tiempo de compilación | `comptime type_of origin_of conforms_to` |
| Literales | `True False None Self` |
| Reservadas sin uso | `class del fn global nonlocal yield` |

Observaciones:

- `def` es la única forma de declarar funciones; `fn` está **reservado pero
  eliminado** (histórico).
- `class` está reservado, pero los tipos se declaran con `struct`.
- `self` (minúscula) **no** es palabra clave: es una convención para el primer
  argumento. `Self` (mayúscula) sí lo es y designa el tipo contenedor.
- `mut`, `out`, `deinit`, `imm` son **convenciones**, no palabras reservadas: se
  pueden usar como nombres de variable, pero no como nombres de argumento.
- `var` y `ref` sí son palabras clave y también convenciones de paso.

Comparación: Rust reserva muchas más palabras porque cubre traits, genéricos,
lifetimes, módulos y macros en la propia gramática. Mojo concentra esa
complejidad en `struct`/`trait` y en convenciones de argumentos, por lo que su
léxico de palabras clave es más pequeño.

### 1.4 Literales

**Rust**

```rust
42          // entero, tipo inferido (i32 por defecto)
42usize     // sufijo de tipo
1.0f64      // flotante con sufijo
'a'         // char (comilla simple, exactamente un escalar Unicode)
"hola"      // &str
r"c:\ruta"  // raw string (sin escapes)
b"bytes"    // byte string
true false  // booleanos (palabras clave)
```

**Mojo**

```mojo
42            # IntLiteral / Int
1_000_000     # separador de miles léxico (un solo token)
0.0           # FloatLiteral
"hola"        # String
True False    # booleanos (palabras clave)
None          # NoneType
```

En el benchmark, la inicialización usa conversiones explícitas
`Float64(i % 100) / 10.0` para fijar el tipo `Float64` (= `f64` en Rust). Mojo no
tiene `char` como tipo léxico separado: un carácter es un `String` de longitud 1
o un `UInt8`.

### 1.5 Operadores (los usados en el benchmark)

| Operación | Rust | Mojo |
|---|---|---|
| Multiplicación | `*` | `*` |
| Suma / acumulación | `+=` | `+=` |
| Módulo | `%` | `%` |
| División entera | `/` (según tipo) | `//` (entera) y `/` (según tipo) |
| Índice | `a[i]` | `a[i]` |
| Acceso a campo/método | `.` | `.` |
| Retorno de tipo | `->` | `->` |
| Rango | `0..N`, `0..=N` | `range(N)` (llamada, no operador) |

Diferencia clave: en Rust `0..N` es un **operador de rango** que construye un
valor `Range<usize>`; en Mojo no hay operador de rango en el léxico, se usa la
llamada `range(N)`. Además, `//` en Mojo es división entera (token de dos
caracteres) mientras que en Rust `//` inicia un **comentario**.

### 1.6 Delimitadores, separadores y su rol

**Rust**

- `{ }` delimitan bloques, `struct`, `enum`, `impl`, `match`, etc.
- `;` termina sentencias y elementos (`let x = 1;`), **obligatorio**.
- `,` separa elementos de listas y argumentos.
- `:` introduce tipos (`let x: f64`) y rutas de módulo usan `::`.
- `#` inicia atributos (`#[derive(...)]`), `@` en patrones, `$` solo en macros.
- `'` introduce lifetimes (`'a`) y literales `char`.

**Mojo**

- `{ }` **no** delimitan bloques: se usan para literales de conjunto/diccionario,
  listas de inicialización y capturas de closures.
- `:` **cierra la cabecera** de un bloque (`def f():`, `if x:`, `for i in ...:`) y
  además anota tipos (`var x: Float64`) y entradas de diccionario.
- `;` es **pegamento**, no terminador: sirve para poner dos sentencias simples en
  la misma línea; al final de línea es opcional y `;;` es error.
- `,` separa ítems; la coma final está permitida en toda lista.
- `.` es acceso a miembro y también referencia implícita a miembro.
- `^` pospuesto a un nombre indica **transferencia** de propiedad (`lista^`).
- `@` marca decoradores; `` ` `` delimita identificadores escapados.

Esta es la diferencia léxica que más afecta al parser: **Rust necesita `;` y
`{ }` para saber dónde termina una sentencia o un bloque; Mojo necesita `:`,
`NEWLINE`, `INDENT` y `DEDENT`.**

### 1.7 Comentarios

| | Rust | Mojo |
|---|---|---|
| Línea | `// ...` | `# ...` |
| Bloque | `/* ... */`, **anidable** | No existe |
| Documentación | `///` (ítem) y `//!` (módulo) | *Docstring*: cadena literal al inicio de módulo/función/struct |
| Shebang | No aplica | `#!/usr/bin/env mojo` se trata como comentario |

El comentario de bloque anidable de Rust obliga al lexer a llevar un **contador de
profundidad**; el lexer de Mojo puede descartar todo desde `#` hasta el salto de
línea sin estado extra.

### 1.8 Bloques: `{ }` vs. indentación (núcleo del análisis)

**Rust — bloques por llaves.** El espacio en blanco no genera tokens. El parser
reconoce `{` y `}` como tokens explícitos:

```rust
for i in 0..N {
    for j in 0..N {
        let mut acc = 0.0;
        // ...
    }
}
```

La gramática es libre de contexto en el sentido clásico: se puede reindentar el
código sin cambiar su significado, y un `}` siempre cierra el bloque abierto más
reciente.

**Mojo — bloques por sangría.** El lexer (o el preprocesador) emite tokens
virtuales:

```text
NEWLINE   fin de sentencia lógica
INDENT    aumento de sangría → abre bloque
DEDENT    reducción de sangría → cierra bloque
```

```mojo
for i in range(N):
    for j in range(N):
        var acc: Float64 = 0.0
        # ...
```

Reglas léxicas concretas de Mojo:

1. La cabecera de un bloque **debe** terminar en `:`.
2. El cuerpo debe estar **más indentado** que la cabecera.
3. El bloque termina en la primera línea con sangría **menor o igual** a la de la
   cabecera.
4. Un tabulador cuenta como **una columna**, igual que un espacio; no se deben
   mezclar tabuladores y espacios (error léxico).
5. Las líneas en blanco y las que solo tienen comentario **no** afectan la
   sangría, sin importar cómo estén indentadas.

Consecuencias para el análisis:

- **Ventaja de Mojo:** menos tokens de puntuación, código más corto y una
  gramática de bloques trivial.
- **Coste de Mojo:** el lexer depende del contexto de línea (sangría) y aparecen
  errores que Rust no tiene (`IndentationError`-like: mezclar tabs/espacios,
  dedent inconsistente).
- **Ventaja de Rust:** el formato es irrelevante, lo que facilita formateadores y
  macros que generan código.
- **Coste de Rust:** verbosidad (`{ }`, `;`) y ambigüedad de `>>` en genéricos
  anidados, resuelta por el parser.

### 1.9 Identificadores: estilo y uso

| | Rust | Mojo |
|---|---|---|
| Variables/funciones | `snake_case` | `snake_case` |
| Tipos/traits | `UpperCamelCase` | `UpperCamelCase` |
| Constantes | `SCREAMING_SNAKE_CASE` | `SCREAMING_SNAKE_CASE` (convención) |
| Case-sensitive | Sí | Sí |

En el benchmark: `matmul`, `elapsed_ms`, `checksum` (Rust) y `matmul`, `elapsed_ms`,
`checksum` (Mojo) siguen la misma convención, lo que permite comparar el código
casi línea a línea.

---

## 2. Análisis sintáctico

Notación: EBNF simplificada. `NEWLINE`, `INDENT`, `DEDENT` son tokens virtuales de
Mojo; `block` es un bloque entre llaves en Rust.

### 2.1 Estructura de un programa y función principal

**Rust.** Un crate es una secuencia de ítems (`fn`, `struct`, `impl`, `use`, ...).
El punto de entrada es una función `main` sin argumentos ni retorno:

```ebnf
crate      → item*
item       → function | struct | use | const | ...
function   → "fn" IDENT "(" params? ")" ("->" type)? block
block      → "{" statement* "}"
statement  → item | let_stmt | expr_stmt | ...
```

```rust
use std::time::Instant;

const N: usize = 1000;

fn main() {
    // ...
}
```

**Mojo.** Un módulo es una secuencia de declaraciones a nivel superior; `main`
también es una función, pero su cuerpo es un bloque indentado:

```ebnf
module     → decl*
decl       → function | struct | trait | import | comptime_decl
function   → "def" IDENT ("[" params "]")? "(" args? ")" ("->" type)?
             ("raises")? ":" suite
suite      → NEWLINE INDENT statement+ DEDENT
           | simple_stmt (";" simple_stmt)*
```

```mojo
from std.time import perf_counter_ns

comptime N = 1000

def main():
    # ...
```

Diferencias sintácticas:

- Rust exige `;` tras `const` y dentro del cuerpo; Mojo no.
- Mojo permite declaraciones de nivel superior sin función contenedora, igual que
  Rust, pero además `comptime` para constantes evaluadas en compilación.
- En Mojo los parámetros de tipo van entre `[ ]` (`def f[T: Copyable](...)`),
  mientras Rust los pone entre `< >` (`fn f<T: Copy>()`).

### 2.2 Declaración de variables

**Rust**

```ebnf
let_stmt → "let" "mut"? pattern (":" type)? ("=" expr)? ";"
```

```rust
let mut acc = 0.0f64;      // mutable, tipo inferido
let n: usize = 1000;       // inmutable, tipo explícito
```

La mutabilidad es **opt-in** (`mut`) y el tipo se infiere o se anota con `:`.

**Mojo**

```ebnf
var_decl → "var" IDENT (":" type)? "=" expr
ref_decl → "ref" IDENT "=" expr
```

```mojo
var acc: Float64 = 0.0     # variable mutable (siempre mutable)
var n = 1000               # tipo inferido
ref vista = lista          # referencia sin copia
```

En Mojo `var` crea una variable mutable por defecto; no existe un `let` inmutable
equivalente (la inmutabilidad se logra con `ref`/argumentos `imm`). Aquí Rust es
más expresivo a nivel de binding.

### 2.3 Bucle `for`

**Rust.** `for` recorre cualquier `IntoIterator`. En el benchmark se usa un rango:

```ebnf
for_expr   → "for" pattern "in" expr block
range_expr → expr ".." expr | expr "..=" expr
```

```rust
for i in 0..N {
    for j in 0..N {
        let mut acc = 0.0f64;
        for k in 0..N {
            acc += a[i * N + k] * b[k * N + j];
        }
        c[i * N + j] = acc;
    }
}
```

Puntos sintácticos:

- `0..N` es una **expresión** de tipo `Range<usize>`; el `for` la consume.
- El cuerpo es un bloque `{ }`, así que puede contener sentencias con `;`.
- No hay cláusula de incremento explícita: el iterador controla el avance.
- `break` y `continue` son expresiones/ sentencias válidas dentro del bloque.

**Mojo.** `for` recorre un iterable; el rango se construye con `range(...)`:

```ebnf
for_stmt → "for" target "in" expr ":" suite
```

```mojo
for i in range(N):
    for j in range(N):
        var acc: Float64 = 0.0
        for k in range(N):
            acc += a[i * N + k] * b[k * N + j]
        c[i * N + j] = acc
```

Puntos sintácticos:

- `range(N)` es una **llamada** que devuelve un iterable; no hay operador `..`.
- El cuerpo es un `suite` indentado; no hay llaves ni `;` obligatorio.
- La cabecera termina en `:`.
- `break` y `continue` también existen, pero son sentencias simples.

**Diferencia de paradigma sintáctico:** el `for` de Rust es una expresión más
(devuelve `()`), por lo que puede anidarse donde se espera una expresión; el de
Mojo es una sentencia de bloque, como en Python.

### 2.4 Bucle `while`

**Rust**

```ebnf
while_expr → "while" expr block
```

```rust
let mut i = 0;
while i < N {
    i += 1;
}
```

**Mojo**

```ebnf
while_stmt → "while" expr ":" suite
```

```mojo
var i = 0
while i < N:
    i += 1
```

Semánticamente equivalentes; sintácticamente cambia el delimitador de bloque y la
obligatoriedad del `;`.

### 2.5 Condicionales

**Rust.** `if` es una **expresión**:

```ebnf
if_expr → "if" expr block ("else" ("if" expr block | block))?
```

```rust
if cond {
    x = 1;
} else if otra {
    x = 2;
} else {
    x = 3;
}

// También como expresión:
let y = if cond { 10 } else { 20 };
```

**Mojo.** `if` es una **sentencia** de bloque:

```ebnf
if_stmt → "if" expr ":" suite ("elif" expr ":" suite)* ("else" ":" suite)?
```

```mojo
if cond:
    x = 1
elif otra:
    x = 2
else:
    x = 3
```

Diferencias:

- Rust usa `else if`; Mojo tiene la palabra clave propia `elif`.
- La condición de Rust **no** lleva paréntesis obligatorios (aunque se permiten);
  la de Mojo tampoco, pero el `:` final es obligatorio.
- Rust puede usar `if` como expresión (ternario); Mojo usa la forma
  `A if cond else B` para expresión condicional.
- Rust exige que todas las ramas de un `if` usado como expresión tengan el mismo
  tipo; Mojo no tiene esa restricción porque `if` no produce valor.

### 2.6 Funciones

**Rust**

```ebnf
function   → "fn" IDENT "(" params? ")" ("->" type)? block
params     → param ("," param)* ","?
param      → pattern ":" type
```

```rust
fn suma(a: f64, b: f64) -> f64 {
    a + b          // última expresión = valor de retorno
}
```

- El retorno es la **última expresión sin `;`** o un `return` explícito.
- `->` declara el tipo de retorno.
- Los genéricos van en `< >`.
- No hay valores por defecto en parámetros (se usan `Option` o builders).

**Mojo**

```ebnf
function   → "def" IDENT ("[" params "]")? "(" args? ")" ("->" type)?
             ("raises")? ":" suite
args       → arg ("," arg)* ","?
arg        → convention? IDENT (":" type)? ("=" expr)?
convention → "mut" | "out" | "deinit" | "var" | "ref" | "imm"
```

```mojo
def suma(a: Float64, b: Float64) -> Float64:
    return a + b

def acumular(mut self, valor: Float64):
    self.total += valor
```

- `return` es obligatorio para devolver (no hay "última expresión" como en Rust).
- Las **convenciones** (`mut`, `out`, `ref`, `var`, `deinit`) forman parte de la
  firma y del análisis sintáctico: `def f(mut x: Int)` es distinto de
  `def f(x: Int)`.
- `raises` declara que la función puede lanzar errores; el llamador debe usar
  `try`/`except` o propagar.
- Los parámetros de tipo y `comptime` van entre `[ ]`.
- Se permiten valores por defecto (`def f(x: Int = 0)`).

### 2.7 Expresiones, precedencia y acceso a memoria

Ambos lenguajes comparten la precedencia aritmética habitual
(`* / %` > `+ -` > comparación > `and`/`&&` > asignación). El benchmark depende de
dos construcciones:

**Indexación.** En ambos es `expr[expr]`, pero:

- Rust: `a[i * N + k]` sobre `Vec<f64>` comprueba límites en tiempo de ejecución
  (salvo que el optimizador los elimine).
- Mojo: `a[i * N + k]` sobre `List[Float64]` también comprueba límites; existe
  `unsafe_get(idx)` para saltárselos explícitamente.

**Conversión de tipos.**

- Rust: `as f64` (cast) y `f64::from(x)`.
- Mojo: llamada de constructor `Float64(x)`, que es una conversión explícita y
  forma parte de la sintaxis de expresiones.

### 2.8 Errores sintácticos típicos (contraste)

| Error | Rust | Mojo |
|---|---|---|
| Olvidar `;` | `error: expected ';'` | No aplica (opcional) |
| Olvidar `:` en cabecera | No aplica | `error: expected ':'` |
| Desindentar mal | No aplica | `error: inconsistent indentation` |
| Mezclar tab/espacio | No aplica | Error léxico de sangría |
| Usar `elif` | `error: expected expression` | Correcto |
| Usar `else if` | Correcto | `error: expected ':'` (no existe `else if`) |
| Usar `{ }` como bloque | Correcto | Se interpreta como conjunto/dict |
| Usar `!` suelto | Válido (`?`/macro) | `error: unexpected character` |

---

## 3. El mismo algoritmo, token a token

Multiplicación `C = A × B` con bucles puros, `i-j-k`, arreglos planos row-major.

### Rust (`rust/matmul.rs`)

```rust
const N: usize = 1000;

fn main() {
    let mut a = vec![0.0f64; N * N];
    let mut b = vec![0.0f64; N * N];
    let mut c = vec![0.0f64; N * N];

    for i in 0..N * N {
        a[i] = (i % 100) as f64 / 10.0;
        b[i] = (i % 100) as f64 / 20.0;
    }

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
    let checksum: f64 = c.iter().sum();
    println!("lenguaje=rust n={} tiempo_ms={:.3} checksum={:.6}", N, elapsed_ms, checksum);
}
```

Tokens destacados: `const`, `usize`, `::`, `fn`, `let`, `mut`, `vec!` (macro),
`[]`, `;`, `..`, `as`, `:`, `f64`, `impl`-style method calls `t0.elapsed()`,
`{}` en el formato de `println!`, `#[...]` ausente.

### Mojo (`mojo/matmul.mojo`)

```mojo
from std.time import perf_counter_ns

comptime N = 1000

def main():
    var a = List[Float64](length=N * N, fill=0.0)
    var b = List[Float64](length=N * N, fill=0.0)
    var c = List[Float64](length=N * N, fill=0.0)

    for i in range(N * N):
        a[i] = Float64(i % 100) / 10.0
        b[i] = Float64(i % 100) / 20.0

    var start = perf_counter_ns()

    for i in range(N):
        for j in range(N):
            var acc: Float64 = 0.0
            for k in range(N):
                acc += a[i * N + k] * b[k * N + j]
            c[i * N + j] = acc

    var elapsed_ms = Float64(perf_counter_ns() - start) / 1_000_000.0

    var checksum: Float64 = 0.0
    for value in c:
        checksum += value

    print("lenguaje=mojo n=", N, " tiempo_ms=", elapsed_ms, " checksum=", checksum)
```

Tokens destacados: `from ... import ...` (sin `;`), `comptime`, `def`, `:`,
`var`, `List[Float64]` (parámetros entre `[ ]`), `range(...)`, `perf_counter_ns()`,
`1_000_000.0` (un solo token flotante), `print(...)` sin `!`, `#` en comentarios.

### Correspondencia estructural

| Concepto | Rust | Mojo |
|---|---|---|
| Constante | `const N: usize = 1000;` | `comptime N = 1000` |
| Arreglo plano | `vec![0.0f64; N*N]` | `List[Float64](length=N*N, fill=0.0)` |
| Bucle externo | `for i in 0..N {` | `for i in range(N):` |
| Acumulador | `let mut acc = 0.0f64;` | `var acc: Float64 = 0.0` |
| Producto | `a[i*N+k] * b[k*N+j]` | `a[i*N+k] * b[k*N+j]` |
| Asignación | `c[i*N+j] = acc;` | `c[i*N+j] = acc` |
| Tiempo | `Instant::now()` / `elapsed()` | `perf_counter_ns()` |
| Impresión | `println!(...)` | `print(...)` |
| Checksum | `c.iter().sum()` | bucle `for value in c` |

La estructura algorítmica es idéntica; lo que cambia es la **superficie léxica y
sintáctica** con la que se expresa.

---

## 4. Comparación final

### Léxico

| Criterio | Rust | Mojo |
|---|---|---|
| Tamaño del alfabeto de tokens | Mayor (lifetimes, macros, atributos, raw strings) | Menor y más regular |
| Complejidad del lexer | Media-alta (comentarios anidados, literales con sufijos, `'`) | Media (sangría, identificadores escapados) |
| Sensibilidad al formato | Ninguna | Total (sangría) |
| Palabras clave | ~50 | ~40 |
| Comentarios | 2 formas + doc | 1 forma + docstrings |
| Unicode | En identificadores | Solo en comentarios/cadenas; identificadores ASCII o backticks |

### Sintáctico

| Criterio | Rust | Mojo |
|---|---|---|
| Delimitación de bloques | `{ }` | `INDENT` / `DEDENT` |
| Terminador de sentencia | `;` | Opcional |
| `if` | Expresión | Sentencia |
| `for` | Expresión sobre iterador | Sentencia sobre iterable |
| `else if` | Sí | `elif` |
| Funciones | `fn`, retorno por última expresión | `def`, `return` explícito |
| Genéricos | `<T>` | `[T: Trait]` |
| Manejo de errores en firma | `Result<T, E>` | `raises` |
| Mutabilidad | `let` vs `let mut` | `var` (mutable) / `ref` |
| Metaprogramación | Macros `nombre!(...)` | `comptime`, `@decorador` |

### Conclusión

Rust y Mojo comparten el mismo **modelo semántico** (tipado estático, compilación
AOT, control imperativo con `for`/`while`/`if`) y por eso el benchmark se escribe
casi igual en ambos. La diferencia está en la **gramática concreta**:

- Rust es un lenguaje de **llaves y punto y coma**, con un léxico rico (lifetimes,
  macros, atributos) y un parser que no depende del formato.
- Mojo es un lenguaje de **dos puntos e indentación**, con un léxico más pequeño,
  palabras clave más compactas y convenciones de argumentos integradas en la
  firma.

Para el análisis de compiladores esto implica dos estrategias distintas de
*front-end*: Rust requiere un lexer/parser clásico con tokens explícitos de bloque;
Mojo requiere una etapa de **indentación** que traduzca la sangría a tokens
virtuales antes de parsear, tal como hacen Python y otros lenguajes de la familia
*off-side*.

---

## 5. Referencias

- Rust Reference — *Tokens*: <https://doc.rust-lang.org/reference/tokens.html>
- Rust Reference — *Keywords*: <https://doc.rust-lang.org/reference/keywords.html>
- Rust Reference — *Expressions*: <https://doc.rust-lang.org/reference/expressions.html>
- The Rust Programming Language (Klabnik & Nichols), caps. 3 y 4.
- Mojo 1.2 — *Lexical structure*: <https://mojolang.org/docs/reference/lexical-structure/>
- Mojo 1.2 — *Identifiers, keywords and conventions*: <https://mojolang.org/docs/reference/keywords/>
- Mojo 1.2 — *Operators*: <https://mojolang.org/docs/reference/operators/>
- Mojo 1.2 — *Function declarations*: <https://mojolang.org/docs/reference/function-declarations/>
- Mojo 1.2 — *Compound statements*: <https://mojolang.org/docs/reference/compound-statements/>
- Documentación de `mojo build`: <https://mojolang.org/docs/cli/build/>
