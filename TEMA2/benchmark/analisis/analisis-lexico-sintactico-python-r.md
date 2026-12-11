# Análisis léxico y sintáctico: Python vs. R

**Asignación II — Lenguajes y Compiladores (Tema 2)**
**Integrante 2:** Python + R

Este documento analiza, desde el punto de vista de un compilador, los dos lenguajes
interpretados del benchmark de multiplicación de matrices 1000×1000. Sigue las mismas
dos fases que el análisis de Rust y Mojo: **léxica** (cómo se parte el texto fuente en
tokens) y **sintáctica** (cómo se agrupan esos tokens en bucles, condicionales y
funciones). Todos los ejemplos del final salen del código real del módulo:

- `python/main.py`
- `r/main.R`

---

## 0. Resumen ejecutivo

| Aspecto | Python 3.12 | R 4.3 |
|---|---|---|
| Modelo de bloques | **Indentación** + `:` | Llaves `{ }` |
| Fin de sentencia | Salto de línea (`;` opcional) | Salto de línea **si la expresión está completa** (`;` opcional) |
| Comentarios | Solo `#` | Solo `#` |
| Definir función | Sentencia `def nombre(...):` | Expresión `nombre <- function(...) { }` |
| Bucle for | `for i in range(n):` | `for (i in 0:(n - 1)) { }` |
| Condicional | `if` / `elif` / `else` (sentencia) | `if` / `else if` / `else` (expresión) |
| Asignación | `=` | `<-` (también `=`, `->`, `<<-`) |
| Retorno | Palabra clave `return` | Última expresión evaluada (`return()` es una función) |
| Índices | Desde 0 | Desde 1 |
| Parser de referencia | PEG (desde Python 3.9) | LALR generado con Bison (`gram.y`) |

Los dos lenguajes se ven parecidos porque ambos son dinámicos, interpretados y sin
`;` obligatorio. A nivel de gramática son muy distintos. Python es un lenguaje de
**sentencias** con bloques por sangría. En R **todo es una expresión**, incluso `if`,
`for` y `function`, y los bloques se delimitan con llaves.

---

## 1. Análisis léxico

### 1.1 Alfabeto y codificación

**Python.** El código fuente se lee como UTF-8 por defecto (PEP 3120). Los
identificadores admiten Unicode bajo `XID_Start` / `XID_Continue`, y el lexer los
**normaliza con NFKC**. Por eso `ﬁ` (ligadura) y `fi` son el mismo nombre para el
intérprete, aunque se vean distintos en pantalla.

**R.** El texto se interpreta según la codificación del *locale* del sistema
(normalmente UTF-8 en Linux). La definición de "letra" en un identificador también
depende del locale. Un script con nombres acentuados puede funcionar en una máquina
y fallar en otra. Esto vuelve el léxico de R menos portable que el de Python, y es
una de las razones por las que el código del benchmark no usa tildes en los nombres.

### 1.2 Clases de tokens

| Familia | Python | R |
|---|---|---|
| Identificadores | `[A-Za-z_][A-Za-z0-9_]*` + Unicode XID | Letras, dígitos, `.` y `_`; empieza con letra o con `.` no seguido de dígito; nombres no sintácticos entre backticks |
| Palabras reservadas | 35 duras + 4 *soft keywords* (ver 1.3) | 19 + variantes de `NA` y `..1`, `..2`, … |
| Literales | enteros (`1000`, `0x1F`, `1_000`), flotantes (`10.0`, `1e3`), imaginarios (`2j`), cadenas con prefijos `r b f u`, `True` / `False` / `None` | dobles (`10`, `1e3`), enteros con sufijo `L` (`1000L`), complejos (`2i`), cadenas, cadenas raw `r"(...)"`, `TRUE` / `FALSE`, `NULL`, `NA`, `Inf`, `NaN` |
| Operadores | `+ - * / // % ** @`, comparación, `and or not`, bit a bit, `:=`, asignación compuesta (`+=`) | `+ - * / ^ %% %/%`, `%op%` definidos por el usuario, `& && \| \|\| !`, asignación `<- <<- -> ->> =`, `:` (secuencia), `\|>` (pipe), `~` (fórmula), `$` `@` `::` |
| Delimitadores | `( ) [ ] { } , : . ; @ = ->` | `( ) [ ] [[ ]] { } , ;` |
| Comentarios | `#` hasta fin de línea | `#` hasta fin de línea |
| Espacio / sangría | **Significativa**: genera `INDENT` / `DEDENT` | Irrelevante, **salvo el salto de línea** (ver 1.8) |

Hay dos diferencias que se notan en el código del benchmark:

- R **no tiene `+=`**. Por eso la acumulación se escribe completa:
  `suma <- suma + a[...] * b[...]`. En Python es `suma += a[...] * b[...]`.
- En R, `%%` es el módulo y `%/%` la división entera. Python usa `%` y `//`. R
  reserva el patrón `%...%` para operadores con nombre. El lexer reconoce cualquier
  `%texto%` como **un solo token**, y así existen `%in%`, `%*%` o los que defina el
  usuario.

> **Nota sobre "token".** Un token de compilador no es lo mismo que un token de un
> LLM. El lexer de Python o de R corta el texto siguiendo reglas formales
> deterministas (expresiones regulares y autómatas finitos): `suma_total` es siempre
> **un** identificador. Un tokenizador de LLM (BPE) corta por frecuencia estadística
> y podría partir `suma_total` en `suma`, `_tot` y `al`, sin ninguna relación con la
> gramática del lenguaje.

### 1.3 Palabras reservadas

**Python 3.12** (`keyword.kwlist`):

```
False None True and as assert async await break class continue def del
elif else except finally for from global if import in is lambda nonlocal
not or pass raise return try while with yield
```

*Soft keywords* (solo son palabra clave en ciertos contextos y fuera de ellos se
pueden usar como nombres): `match`, `case`, `_` y `type` (3.12).

**R 4.3** (`?Reserved`):

```
if else repeat while function for in next break
TRUE FALSE NULL Inf NaN NA NA_integer_ NA_real_ NA_complex_ NA_character_
...  ..1  ..2  (etc.)
```

Observaciones críticas:

- **`return` no es palabra reservada en R.** Es una función normal del paquete
  `base`. Por eso se escribe `return(x)` con paréntesis y, en teoría, se puede
  redefinir. El estilo idiomático de R ni siquiera la usa: la función devuelve la
  última expresión evaluada. Así lo hace `main.R`, que termina `multiplicar` con
  `res` en una línea sola.
- **`T` y `F` no son reservadas.** Son variables de `base` que valen `TRUE` y
  `FALSE`, y cualquiera puede hacer `T <- 0`. Es una trampa conocida, y por eso el
  código usa siempre `TRUE` / `FALSE` completos.
- **`stop`, `print`, `cat` tampoco son palabras clave.** Son funciones. Lo mismo
  pasa en Python con `print`, `range` y `len`, que son *built-ins* y no palabras
  reservadas.
- Python reserva casi el doble de palabras porque cubre clases (`class`), excepciones
  (`try`, `except`, `raise`), módulos (`import`, `from`) y concurrencia (`async`,
  `await`) dentro de la gramática. R deja casi todo eso en funciones: `tryCatch()`,
  `library()`, `stop()`. Su léxico es más pequeño, pero a cambio la gramática dice
  menos sobre lo que hace el programa.

### 1.4 Literales

**Python**

```python
1000        # int, precisión arbitraria
1_000_000   # separador "_" (un solo token)
10.0        # float (doble precisión IEEE 754)
2j          # complejo
"texto"     # str; también 'texto' y """texto"""
r"c:\ruta"  # raw string
f"n={n}"    # f-string
True False  # booleanos (palabras clave)
None        # ausencia de valor
```

**R**

```r
1000        # double (¡no entero!)
1000L       # integer (sufijo L)
1e3         # double
2i          # complejo
"texto"     # character; también 'texto'
r"(c:\ruta)" # raw string (R >= 4.0)
TRUE FALSE  # lógicos (palabras clave)
NULL        # objeto vacío
NA          # valor faltante (lógico); NA_real_, NA_integer_, ...
Inf NaN     # infinito y "no es un número"
```

Lo que más importa para el benchmark: **en R, `1000` es un double**. Para tener un
entero hay que escribir `1000L`. Por eso `main.R` declara `N <- 1000L`. Python no
tiene este problema: `1000` es `int` y `10.0` es `float`, y el tipo sale del propio
literal.

Esto tiene un efecto que se ve en `main.R`. El índice `i * n + k + 1` mezcla
enteros (`i`, `k`, `n`) con el literal `1`, que es double. El resultado es un double
y R lo convierte de vuelta a posición en cada acceso. Escribir `1L` evitaría esa
conversión. Se dejó `1` para que el código siga siendo legible para un principiante,
sabiendo que cuesta un poco de rendimiento.

Las **f-strings** de Python 3.12 merecen una mención: desde la PEP 701 el lexer ya no
las trata como una cadena opaca. Las parte en tokens propios (`FSTRING_START`,
`FSTRING_MIDDLE`, `FSTRING_END`) y las expresiones entre `{ }` se analizan con la
gramática normal. La línea `print(f"lenguaje=python n={n} ...")` del benchmark pasa
por ese mecanismo.

### 1.5 Operadores (los usados en el benchmark)

| Operación | Python | R |
|---|---|---|
| Multiplicación | `*` | `*` |
| Acumulación | `+=` | `suma <- suma + ...` (no existe `+=`) |
| Módulo | `%` | `%%` |
| División | `/` (siempre float) | `/` (siempre double) |
| Índice | `a[i]` (desde 0) | `a[i]` (desde 1) |
| Asignación | `=` | `<-` |
| Comparación "distinto" | `!=` | `!=` |
| O lógico | `or` (palabra) | `\|\|` (símbolo, escalar) |
| Rango | `range(n)` (llamada) | `0:(n - 1)` (operador `:`) |
| Extraer un elemento | `[ ]` | `[[ ]]` (en `proc.time()[["elapsed"]]`) |

Algunos detalles de los operadores:

- **`<-` es un token de dos caracteres**, y eso abre una ambigüedad. `x<-3` se lee
  como `x <- 3` (asignación), no como `x < -3` (comparación con un negativo). El
  lexer de R aplica *maximal munch*: toma el token más largo posible. Quien quiso
  comparar obtiene una asignación silenciosa, sin ningún error. Python no tiene esta
  trampa porque su asignación es `=` y la comparación `==`.
- **`:` en R es un operador** que construye una secuencia: `0:(n - 1)`. Tiene más
  precedencia que la aritmética, así que `0:n-1` significa `(0:n) - 1`, no
  `0:(n-1)`. Por eso `main.R` usa paréntesis. En Python, `:` es solo un delimitador
  (cierra cabeceras y separa en *slices*).
- **`||` frente a `|`**: en R, `||` evalúa en cortocircuito y trabaja con un solo
  valor, mientras que `|` es vectorizado. En el `if` de validación se usa `||`,
  que es lo correcto para una condición escalar.

### 1.6 Delimitadores, separadores y su rol

**Python**

- `:` **cierra la cabecera** de todo bloque (`def`, `if`, `for`, `while`) y además
  anota tipos y separa en *slices* y diccionarios.
- `( ) [ ] { }` agrupan, indexan o crean colecciones. **Dentro de ellos el salto de
  línea se ignora** (*implicit line joining*), y así una llamada larga puede ocupar
  varias líneas.
- `,` separa argumentos y elementos.
- `;` separa sentencias simples en una misma línea. Casi nunca se usa.
- `\` al final de línea une explícitamente dos líneas físicas.

**R**

- `{ }` **sí delimitan bloques**, y además un bloque `{ ... }` es una expresión que
  vale lo mismo que su última línea.
- `( )` agrupan y llaman funciones. También rodean la condición de `if`, `while` y
  `for`, donde **son obligatorios** (en Python no).
- `[ ]` indexa; `[[ ]]` extrae un único elemento de una lista; `$` accede por nombre.
- `,` separa argumentos. Un argumento vacío (`a[ , 1]`) es válido y significa "todo".
- `;` separa expresiones en una línea. Como en Python, casi nunca se usa.

La diferencia que más afecta al parser es esta: **Python necesita `:`, `NEWLINE`,
`INDENT` y `DEDENT` para saber dónde empieza y termina un bloque. R necesita `{ }`
para los bloques y `( )` para las condiciones, pero también depende del salto de
línea para saber dónde termina una expresión.**

### 1.7 Comentarios

| | Python | R |
|---|---|---|
| Línea | `# ...` | `# ...` |
| Bloque | No existe | No existe |
| Documentación | *Docstring*: cadena literal al inicio del módulo, función o clase | No hay en el lenguaje; se usa `#'` (convención de roxygen2) |
| Shebang | `#!/usr/bin/env python3` (comentario) | `#!/usr/bin/env Rscript` (comentario) |

Los dos lenguajes tienen el lexer de comentarios más simple posible: descarta todo
desde `#` hasta el salto de línea, sin contadores. Ninguno de los dos tiene comentario
de bloque. En Python se suele "comentar" un bloque con una cadena triple `"""..."""`,
pero eso **no es un comentario**: es un literal que el lexer convierte en token y el
compilador luego descarta.

### 1.8 Bloques: indentación vs. llaves (núcleo del análisis)

**Python: bloques por sangría.** El tokenizador compara la sangría de cada línea con
una **pila** de niveles y emite tokens virtuales:

```text
NEWLINE   fin de sentencia lógica
INDENT    la sangría aumenta → abre bloque
DEDENT    la sangría vuelve a un nivel anterior → cierra bloque (puede emitir varios)
```

```python
for i in range(n):
    for j in range(n):
        suma = 0.0
        for k in range(n):
            suma += a[i * n + k] * b[k * n + j]
        c[i * n + j] = suma
```

Al terminar la línea `suma += ...`, la siguiente vuelve 4 espacios atrás. El lexer
saca un nivel de la pila y emite **un** `DEDENT`, que cierra el `for k`. Si la línea
siguiente volviera dos niveles atrás, emitiría dos `DEDENT` seguidos.

Reglas concretas de Python:

1. La cabecera de un bloque **debe** terminar en `:`.
2. El cuerpo debe tener **más** sangría que la cabecera.
3. Al reducir la sangría, el nuevo nivel **debe coincidir** con uno que ya esté en la
   pila. Si no, da `IndentationError: unindent does not match any outer indentation
   level`.
4. Un tabulador avanza hasta la siguiente columna múltiplo de 8. Si mezclar tabs y
   espacios hace que el significado dependa del ancho del tab, da `TabError`.
5. Las líneas en blanco, las que solo tienen comentarios y las que están **dentro de
   paréntesis o corchetes** no cuentan para la sangría.

**R: bloques por llaves, pero el salto de línea importa.** La sangría no genera
ningún token: se puede reindentar `main.R` entero sin cambiar su significado.

```r
for (i in 0:(n - 1)) {
  for (j in 0:(n - 1)) {
    suma <- 0
    for (k in 0:(n - 1)) {
      suma <- suma + a[i * n + k + 1] * b[k * n + j + 1]
    }
    res[i * n + j + 1] <- suma
  }
}
```

Lo que casi nadie explica es que **en R el salto de línea sí es un token**
(`'\n'` en la gramática). Si al final de una línea la expresión ya está completa, el
parser la cierra ahí. El caso clásico:

```r
if (x > 0) {
  print("positivo")
}
else {              # Error: unexpected 'else'
  print("no")
}
```

En el nivel superior de un script, tras la `}` el `if` ya es una expresión completa.
El parser la cierra, y el `else` de la línea siguiente queda huérfano. **Dentro de
unas llaves** (por ejemplo, dentro de una función) el mismo código sí funciona,
porque el parser sabe que el bloque exterior sigue abierto. La regla depende del
contexto, y el error confunde a cualquiera que venga de C o de Java. La forma segura
es escribir siempre `} else {` en la misma línea, que es lo que hace `main.R`.

Consecuencias para el análisis:

- **Ventaja de Python:** la sangría *es* la estructura. No puede pasar que el código
  "se vea" de una forma y el compilador lo entienda de otra. Hay menos tokens de
  puntuación y el código queda más corto.
- **Coste de Python:** el lexer necesita estado (la pila de sangrías) y aparecen
  errores que no existen en lenguajes con llaves: `IndentationError` y `TabError`.
  Copiar y pegar código entre editores puede romper un programa.
- **Ventaja de R:** el formato visual es libre y las llaves marcan sin ambigüedad
  dónde cierra cada bloque.
- **Coste de R:** se queda a medio camino. Tiene llaves como C, pero termina
  sentencias con el salto de línea como Python, y esa combinación produce errores
  sensibles al contexto, como el del `else`.

### 1.9 Identificadores: estilo y uso

| | Python | R |
|---|---|---|
| Variables / funciones | `snake_case` (PEP 8) | `snake_case` (guía tidyverse); también se ve `punto.separado` y `camelCase` |
| Clases / tipos | `UpperCamelCase` | No aplica en el núcleo (S3 / S4 / R6 tienen sus convenciones) |
| Constantes | `MAYUSCULAS` (solo convención) | `MAYUSCULAS` (solo convención) |
| `.` dentro del nombre | No (es acceso a atributo) | **Sí**: `mi.variable` es un solo identificador |
| Nombre que empieza con `.` | No permitido | Permitido; queda "oculto" en `ls()` |
| Distingue mayúsculas | Sí | Sí |

El `.` muestra bien cómo cambia el lexer de un lenguaje a otro. En Python,
`time.perf_counter` son **tres tokens** (nombre, punto, nombre). En R,
`proc.time` es **un solo token**, el nombre de una función. Si se copia la idea de un
lenguaje al otro sin entender esto, el código se lee mal.

En el benchmark los dos archivos usan los mismos nombres en `snake_case` y sin
tildes: `crear_matriz`, `multiplicar`, `suma_total`, `tiempo_ms`, `suma`, `res`.
Así se puede leer el código de los dos lenguajes casi línea a línea.

---

## 2. Análisis sintáctico

Notación: EBNF simplificada. En Python, `NEWLINE`, `INDENT` y `DEDENT` son los tokens
virtuales de 1.8, y `suite` es un bloque indentado. En R, `'\n'` es el salto de línea
como token y `expr` abarca casi todo, porque en R las estructuras de control también
son expresiones.

Hay una diferencia de fondo en cómo están construidos los dos parsers:

- **CPython usa un parser PEG** desde la versión 3.9 (PEP 617). Prueba las
  alternativas en orden y se queda con la primera que funciona, con *backtracking*
  y memoización. Eso le permite manejar construcciones como `match` sin volver
  ambigua la gramática.
- **GNU R usa un parser LALR(1)** generado con Bison a partir del archivo `gram.y`.
  Es la técnica clásica de los libros de compiladores: una tabla de estados que decide
  con un solo token de anticipación. Los conflictos se resuelven con reglas de
  precedencia, y el caso del `else` de 1.8 es justamente una consecuencia de cómo esa
  gramática trata el salto de línea.

### 2.1 Estructura de un programa y función principal

**Python.** Un archivo es un **módulo**: una secuencia de sentencias que se ejecutan
de arriba abajo. El lenguaje no tiene `main` obligatorio. La convención es definir
`main()` y llamarla dentro de un `if`:

```ebnf
file       → statement* ENDMARKER
statement  → compound_stmt | simple_stmts
compound   → function_def | if_stmt | for_stmt | while_stmt | ...
simple     → assignment | expr_stmt | return_stmt | import_stmt | ...
```

```python
import sys
import time

N = 1000

def main():
    ...

if __name__ == "__main__":
    main()
```

`__name__` vale `"__main__"` solo cuando el archivo se ejecuta directamente, no
cuando se importa. Es una sentencia `if` normal. El lenguaje no le da ningún
tratamiento especial al punto de entrada.

**R.** Un script es una **secuencia de expresiones** separadas por saltos de línea o
`;`. Tampoco hay `main` obligatorio. `main.R` define `main` y la llama en la última
línea, solo para parecerse a los otros tres lenguajes:

```ebnf
prog       → (expr_or_assign ('\n' | ';'))* EOF
expr_or_assign → expr | equal_assign
expr       → NUM_CONST | STR_CONST | SYMBOL | '{' exprlist '}' | '(' expr ')'
           | expr BINOP expr | UNOP expr | expr '(' sublist ')'
           | IF ifcond expr_or_assign | IF ifcond expr_or_assign ELSE expr_or_assign
           | FOR forcond expr_or_assign | WHILE cond expr_or_assign
           | FUNCTION '(' formlist ')' cr expr_or_assign
           | expr LEFT_ASSIGN expr | ...
```

```r
N <- 1000L

main <- function() {
  ...
}

main()
```

En esta gramática `IF`, `FOR`, `WHILE` y `FUNCTION` son **producciones de `expr`**.
Python separa sentencias de expresiones; R no las separa. Las consecuencias se ven en
2.3, 2.5 y 2.6.

### 2.2 Declaración y asignación de variables

**Python**

```ebnf
assignment → (target "=")+ expr
           | target augassign expr          # +=, -=, *=, ...
augassign  → "+=" | "-=" | "*=" | "/=" | "//=" | "%=" | "**=" | ...
```

```python
n = N
suma = 0.0
suma += a[i * n + k] * b[k * n + j]
```

No hay palabra de declaración (`let`, `var`): la primera asignación crea el nombre.
Esa asignación es una **sentencia**, no una expresión, así que `if (x = 5):` es error
de sintaxis. Para asignar dentro de una expresión existe el operador morsa `:=`
(desde 3.8).

**R**

```ebnf
expr → expr LEFT_ASSIGN expr     # <-  y  <<-
     | expr RIGHT_ASSIGN expr    # ->  y  ->>
     | expr EQ_ASSIGN expr       # =   (solo en el nivel superior)
```

```r
n <- N
suma <- 0
suma <- suma + a[i * n + k + 1] * b[k * n + j + 1]
```

En R la asignación **es una expresión** que devuelve el valor asignado (de forma
invisible). Por eso `y <- (x <- 5)` es válido. Hay cuatro operadores de asignación,
lo que es excesivo:

- `<-` es el estilo recomendado.
- `=` también asigna en el nivel superior, pero **dentro de una llamada** significa
  argumento con nombre: en `f(x = 3)`, `x` es el nombre del parámetro, no una
  variable. El mismo token tiene dos significados según el contexto sintáctico.
- `<<-` asigna en el entorno padre (rompe el aislamiento de la función).
- `->` asigna hacia la derecha (`5 -> x`). Casi nadie lo usa.

`main.R` usa solo `<-` para evitar esa ambigüedad.

### 2.3 Bucle `for`

**Python.** `for` recorre cualquier **iterable**. No existe el `for` de C con
inicialización, condición e incremento:

```ebnf
for_stmt → "for" target "in" expr ":" suite ("else" ":" suite)?
```

```python
for i in range(n):
    for j in range(n):
        suma = 0.0
        for k in range(n):
            suma += a[i * n + k] * b[k * n + j]
        c[i * n + j] = suma
```

Puntos sintácticos:

- `range(n)` es una **llamada**. Devuelve un objeto perezoso que genera los números
  a medida que se piden, sin crear una lista de 1000 elementos.
- La cabecera termina en `:` y el cuerpo es un `suite` indentado.
- Tiene una cláusula `else` poco conocida. Se ejecuta si el bucle termina **sin**
  `break`. Es útil para búsquedas, pero el nombre engaña a casi todos los que la leen
  por primera vez.

**R.** `for` recorre los elementos de un **vector** o una lista. La cabecera va entre
paréntesis obligatorios:

```ebnf
expr    → FOR forcond expr_or_assign
forcond → '(' SYMBOL IN expr ')'
```

```r
for (i in 0:(n - 1)) {
  for (j in 0:(n - 1)) {
    suma <- 0
    for (k in 0:(n - 1)) {
      suma <- suma + a[i * n + k + 1] * b[k * n + j + 1]
    }
    res[i * n + j + 1] <- suma
  }
}
```

Puntos sintácticos:

- `0:(n - 1)` es una **expresión con el operador `:`** que produce un vector de
  enteros. Desde R 3.5 ese vector es "compacto" (ALTREP): solo guarda el inicio y el
  fin, igual que `range` en Python.
- El cuerpo es **una expresión**. Las llaves solo hacen falta si hay más de una
  línea: `for (i in 1:3) print(i)` es válido.
- `for` es una expresión que devuelve `NULL` de forma invisible.
- El bucle usa `0:(n - 1)` en vez de `1:n` para que los índices `i`, `j` y `k`
  valgan lo mismo que en Python, Rust y Mojo. El precio es sumar `+ 1` en cada
  acceso, porque R indexa desde 1.

**Una crítica a nuestro propio código.** Si `n` fuera 0, `0:(n - 1)` sería `0:-1`,
que en R **no está vacío**: vale `c(0, -1)`, porque `:` cuenta hacia atrás. El bucle
se ejecutaría dos veces con índices inválidos. La forma robusta es `seq_len(n) - 1`.
En el benchmark no pasa porque `n` siempre es 1000, pero es un ejemplo claro de cómo
una decisión de diseño del operador `:` se convierte en un error lógico que el parser
no puede detectar. En Python, `range(0)` está vacío y el problema no existe.

### 2.4 Bucle `while`

**Python**

```ebnf
while_stmt → "while" expr ":" suite ("else" ":" suite)?
```

```python
i = 0
while i < n:
    i += 1
```

**R**

```ebnf
expr → WHILE cond expr_or_assign
     | REPEAT expr_or_assign          # bucle infinito; se sale con break
cond → '(' expr ')'
```

```r
i <- 0
while (i < n) {
  i <- i + 1
}

repeat {
  i <- i + 1
  if (i >= n) break
}
```

R tiene un bucle propio, `repeat`, que equivale a `while (TRUE)` y obliga a salir
con `break`. En R el "continuar" se llama `next`, no `continue`. Ninguno de los dos
bucles se usa en el benchmark: la multiplicación de matrices tiene un número fijo de
vueltas, y en ese caso lo natural es `for`.

### 2.5 Condicionales

**Python.** `if` es una **sentencia**:

```ebnf
if_stmt   → "if" expr ":" suite ("elif" expr ":" suite)* ("else" ":" suite)?
cond_expr → expr "if" expr "else" expr        # expresión condicional
```

En el benchmark aparece dos veces. La primera valida las dimensiones:

```python
if len(a) != n * n or len(b) != n * n:
    raise ValueError("dimensiones incompatibles")
```

La segunda lee el tamaño opcional desde la terminal:

```python
if len(sys.argv) > 1:
    n = int(sys.argv[1])
```

- La condición no lleva paréntesis y la cabecera termina en `:`.
- `elif` es una palabra propia y evita anidar `else: if ...:`.
- Para un valor condicional se usa la forma invertida `A if cond else B`, que se lee
  como inglés pero rompe el orden habitual condición → valor.

**R.** `if` es una **expresión** que devuelve el valor de la rama ejecutada:

```ebnf
expr   → IF ifcond expr_or_assign
       | IF ifcond expr_or_assign ELSE expr_or_assign
ifcond → '(' expr ')'
```

```r
if (length(a) != n * n || length(b) != n * n) {
  stop("dimensiones incompatibles")
}

if (length(args) > 0) {
  n <- as.integer(args[1])
}

# También como valor:
signo <- if (x >= 0) "positivo" else "negativo"
```

Diferencias:

- R no tiene `elif`. Usa `else if`, que en realidad es un `else` cuyo cuerpo es otro
  `if`. Esa anidación no da problemas porque el cuerpo no necesita llaves.
- La condición de R **exige** paréntesis. La de Python no los necesita, pero exige
  `:`.
- La condición de R debe ser **un solo valor** lógico. Desde R 4.2, pasarle un vector
  de varios elementos es error, y antes solo era una advertencia. Python acepta
  cualquier objeto y decide su "verdad" (`0`, `""` y `[]` son falsos).
- El `if` de R es una expresión, así que no necesita una sintaxis aparte para el
  ternario. Python sí la necesita porque su `if` es sentencia.

### 2.6 Funciones (subprogramas)

**Python.** Una función se define con una **sentencia** `def`:

```ebnf
function_def → "def" NAME "(" params? ")" ("->" expr)? ":" suite
params       → param ("," param)* ("," "*" ...)?
param        → NAME (":" expr)? ("=" expr)?
return_stmt  → "return" expr?
```

```python
def multiplicar(a, b, n):
    if len(a) != n * n or len(b) != n * n:
        raise ValueError("dimensiones incompatibles")

    c = [0.0] * (n * n)
    for i in range(n):
        ...
    return c
```

- `return` es palabra clave y es obligatorio para devolver algo. Sin `return`, la
  función devuelve `None`.
- Las anotaciones de tipo (`n: int`, `-> list`) son válidas en la gramática, pero el
  intérprete **no las comprueba**. El benchmark no las usa para mantener el código
  simple.
- Los parámetros pueden tener valores por defecto (`def f(x=0)`). Los valores se
  evalúan una sola vez, al definir la función, y eso causa el error clásico de usar
  `[]` como valor por defecto.

**R.** Una función es una **expresión** `function(...) cuerpo` que se asigna a un
nombre como cualquier otro valor:

```ebnf
expr     → FUNCTION '(' formlist ')' cr expr_or_assign
         | '\\' '(' formlist ')' cr expr_or_assign     # lambda corta (R >= 4.1)
formlist → (SYMBOL | SYMBOL EQ_ASSIGN expr) (',' ...)*
```

```r
multiplicar <- function(a, b, n) {
  if (length(a) != n * n || length(b) != n * n) {
    stop("dimensiones incompatibles")
  }

  res <- numeric(n * n)
  for (i in 0:(n - 1)) {
    ...
  }
  res
}
```

- La función **no tiene nombre propio**. `multiplicar` es solo una variable que
  apunta a ella. Así queda claro en la sintaxis que en R las funciones son ciudadanos
  de primera clase, un rasgo del paradigma funcional (Actividad I).
- El valor devuelto es la **última expresión evaluada** (`res`). No hace falta
  `return`.
- Los argumentos se evalúan de forma **perezosa** (*promises*): un argumento que la
  función nunca usa nunca se calcula. Python evalúa todos los argumentos antes de
  entrar a la función.
- `...` recoge argumentos variables, como `*args` / `**kwargs` en Python.

| | Python | R |
|---|---|---|
| Definición | Sentencia `def` | Expresión `function`, asignada con `<-` |
| Nombre | Parte de la sintaxis | Solo una variable |
| Retorno | `return` obligatorio | Última expresión (`return()` opcional) |
| Paso de argumentos | Evaluación estricta | Evaluación perezosa (*promises*) |
| Funciones anónimas | `lambda x: x + 1` (una sola expresión) | `function(x) x + 1` o `\(x) x + 1` (cualquier cuerpo) |

### 2.7 Expresiones, precedencia y acceso a memoria

Los dos lenguajes siguen la precedencia aritmética habitual (`^`/`**` > `* /` >
`+ -` > comparación > lógicos > asignación), con dos diferencias que importan:

- En R, el **`-` unario tiene menos precedencia que `^`**: `-2^2` vale `-4`. Python
  hace lo mismo con `**`. Y el operador `:` de R va **por encima** de `+` y `-`, como
  se vio en 1.5.
- En Python, `not` tiene menos precedencia que la comparación: `not a == b` es
  `not (a == b)`. En R, `!` también tiene menos precedencia que `==`.

**Indexación.** Es la operación que más se repite en el benchmark (2 000 millones de
lecturas):

- Python: `a[i * n + k]` sobre una `list` llama a `list.__getitem__`. Comprueba el
  rango y devuelve un **puntero a un objeto `float`** guardado en otro lugar de la
  memoria.
- R: `a[i * n + k + 1]` sobre un vector `numeric` comprueba el rango y devuelve un
  **vector nuevo de longitud 1**. En R no existen los escalares: un número suelto es
  un vector de un elemento.

En los dos casos, la sintaxis `a[i]` se ve idéntica a la de Rust y Mojo, pero
detrás hay trabajo que el programador no ve. Esa es la razón principal de la
diferencia de unas 70–75 veces en los tiempos medidos.

### 2.8 Errores sintácticos típicos (contraste)

| Error | Python | R |
|---|---|---|
| Olvidar `:` en la cabecera | `SyntaxError: expected ':'` | No aplica |
| Olvidar los paréntesis de la condición | No aplica | `Error: unexpected symbol` (o `numeric constant`) |
| Sangría inconsistente | `IndentationError: unindent does not match any outer indentation level` | No aplica (la sangría se ignora) |
| Mezclar tabs y espacios | `TabError: inconsistent use of tabs and spaces` | No aplica |
| `else` en una línea nueva tras `}` (nivel superior) | No aplica | `Error: unexpected 'else'` |
| Escribir `elif` | Correcto | `Error: unexpected symbol` |
| Escribir `else if` | `SyntaxError: expected ':'` | Correcto |
| Olvidar cerrar una llave | No aplica | `Error: unexpected end of input` |
| Usar `+=` | Correcto | `Error: unexpected '='` |
| `x<-3` queriendo comparar | No aplica | **Ningún error**: asigna en silencio |
| `0:n-1` queriendo `0..n-1` | No aplica | **Ningún error**: precedencia de `:` |

Las dos últimas filas son las más peligrosas: el parser las acepta como válidas y el
error solo aparece en el resultado. Python tiene menos trampas de este tipo a nivel
léxico, pero a cambio sus errores de sangría pueden aparecer con solo copiar y pegar.

---

## 3. El mismo algoritmo, token a token

Multiplicación `C = A × B` con bucles puros `i-j-k` sobre arreglos planos
*row-major*, igual que en Rust y Mojo.

### Python (`python/main.py`)

```python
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
```

```python
    # --- Region medida: solo la multiplicacion ---
    t0 = time.perf_counter()
    c = multiplicar(a, b, n)
    tiempo_ms = (time.perf_counter() - t0) * 1000.0

    print(f"lenguaje=python n={n} tiempo_ms={tiempo_ms:.3f} checksum={suma_total(c):.6f}")
```

Tokens destacados: `def`, `:` al final de cada cabecera, `INDENT` / `DEDENT`
implícitos, `or` como palabra, `!=`, `raise`, `[0.0] * (n * n)` (repetición de
lista con `*`), `range(...)`, `+=`, `return`, `time.perf_counter` (tres tokens) y
la f-string con `{expr:formato}`.

### R (`r/main.R`)

```r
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
```

```r
  # --- Region medida: solo la multiplicacion ---
  t0 <- proc.time()[["elapsed"]]
  res <- multiplicar(a, b, n)
  tiempo_ms <- (proc.time()[["elapsed"]] - t0) * 1000

  cat(sprintf("lenguaje=r n=%d tiempo_ms=%.3f checksum=%.6f\n",
              n, tiempo_ms, suma_total(res)))
```

Tokens destacados: `<-`, `function` como expresión, `( )` obligatorios en `if` y
`for`, `||`, `{ }`, `in` dentro del `for`, `:` como operador de secuencia, `+ 1` en
cada índice, `res` sola como valor de retorno, `proc.time` (un solo token con punto),
`[[ ]]` y el formato estilo C de `sprintf`.

### Correspondencia estructural

| Concepto | Python | R |
|---|---|---|
| Constante | `N = 1000` | `N <- 1000L` |
| Arreglo plano | `[0.0] * (n * n)` | `numeric(n * n)` |
| Definir función | `def multiplicar(a, b, n):` | `multiplicar <- function(a, b, n) {` |
| Validación | `if ... or ...:` + `raise` | `if (... \|\| ...) {` + `stop()` |
| Bucle externo | `for i in range(n):` | `for (i in 0:(n - 1)) {` |
| Acumulador | `suma = 0.0` | `suma <- 0` |
| Producto | `suma += a[i*n+k] * b[k*n+j]` | `suma <- suma + a[i*n+k+1] * b[k*n+j+1]` |
| Asignación | `c[i*n+j] = suma` | `res[i*n+j+1] <- suma` |
| Retorno | `return c` | `res` |
| Tiempo | `time.perf_counter()` | `proc.time()[["elapsed"]]` |
| Impresión | `print(f"...")` | `cat(sprintf("..."))` |
| Checksum | bucle `for valor in c` | bucle `for (valor in res)` |

El algoritmo es el mismo en los dos archivos. Lo que cambia es cómo se escribe: R
necesita `+ 1` en cada índice porque cuenta desde 1, y no tiene `+=`, así que la
acumulación queda más larga.

---

## 4. Comparación final

### Léxico

| Criterio | Python | R |
|---|---|---|
| Palabras reservadas | 35 + 4 *soft* | ~19 + constantes (`NA_*`, `..1`) |
| Complejidad del lexer | Media: pila de sangrías, prefijos de cadena, f-strings tokenizadas | Media: `%op%`, `<-` frente a `< -`, salto de línea según el contexto |
| Sensibilidad al formato | Total (sangría) | Solo al salto de línea |
| Identificadores | Unicode normalizado; `.` no permitido | Depende del locale; `.` permitido |
| Literales numéricos | El tipo sale del literal (`1` es int, `1.0` es float) | `1` es double; entero solo con `L` |
| Comentarios | `#` (+ docstrings) | `#` |

### Sintáctico

| Criterio | Python | R |
|---|---|---|
| Unidad básica | Sentencia | Expresión |
| Delimitación de bloques | `INDENT` / `DEDENT` | `{ }` |
| Condición de `if` / `for` | Sin paréntesis, con `:` | Con paréntesis obligatorios |
| `if` | Sentencia (+ `A if c else B`) | Expresión |
| `for` | Sobre iterables (`range`) | Sobre vectores (`a:b`) |
| `else if` | `elif` | `else if` |
| Funciones | Sentencia `def`, `return` explícito | Expresión `function`, retorno implícito |
| Argumentos | Evaluación estricta | Evaluación perezosa |
| Asignación | `=` (sentencia), `:=` (expresión) | `<-`, `=`, `<<-`, `->` (todas expresiones) |
| Tipo de parser | PEG | LALR(1) (Bison) |

### Los cuatro lenguajes del benchmark

| Criterio | Python | R | Rust | Mojo |
|---|---|---|---|---|
| Bloques | Sangría | `{ }` | `{ }` | Sangría |
| Fin de sentencia | Salto de línea | Salto de línea | `;` | Salto de línea |
| `if` es… | Sentencia | Expresión | Expresión | Sentencia |
| Tipado | Dinámico | Dinámico | Estático | Estático |
| Ejecución | Bytecode + VM | Bytecode + VM | Nativo (LLVM) | Nativo (MLIR + LLVM) |
| Tiempo medido (ms) | 174 877 | 166 890 | 2 384 | 2 237 |

La tabla muestra algo importante: **la sintaxis no explica el rendimiento**. Python y
Mojo usan bloques por sangría y una sintaxis casi idéntica, y Mojo es unas 78 veces
más rápido. R y Rust usan llaves y tratan el `if` como expresión, y aun así están en
los extremos opuestos de la tabla. Lo que separa a los rápidos de los lentos es lo
que pasa **después** del parser: tipado estático o dinámico, y compilación a código
máquina o interpretación de bytecode.

### Conclusión

Python y R son lenguajes dinámicos e interpretados, y por eso el benchmark tarda
casi lo mismo en los dos. Su gramática, sin embargo, responde a filosofías
opuestas:

- **Python** es un lenguaje de **sentencias y sangría**. Su gramática distingue con
  claridad entre lo que *hace* algo (sentencias) y lo que *vale* algo (expresiones).
  La sangría obligatoria hace que el código se vea igual a como se ejecuta. A cambio,
  el lexer necesita estado y aparecen errores propios, como `IndentationError` y
  `TabError`.
- **R** es un lenguaje de **expresiones y llaves**, heredero de S y de Scheme. Todo
  devuelve un valor, las funciones son valores que se asignan con `<-` y los
  argumentos se evalúan de forma perezosa. Esa coherencia funcional es potente para
  el análisis estadístico, pero su léxico tiene trampas que el parser no detecta:
  `x<-3`, `0:n-1`, `T <- 0` y el `else` en una línea nueva.

Para el diseño de compiladores, el contraste deja una lección clara. Python muestra
que un lexer con estado (la pila de sangrías) puede simplificar la gramática. R
muestra que una gramática muy permisiva, donde todo es expresión y hay cuatro formas
de asignar, le pasa al programador la responsabilidad de evitar ambigüedades que el
compilador podría haber prohibido. Ninguno de los dos diseños es mejor en abstracto:
Python se pensó para que el código sea fácil de leer, y R para que una fórmula
estadística se escriba casi igual que en papel.

---

## 5. Referencias

- Aho, A. V., Lam, M. S., Sethi, R., & Ullman, J. D. (2006). *Compilers: Principles, techniques, and tools* (2.ª ed.). Addison-Wesley.
- Galindo Salgado, P., Narváez, M., & Sabella, B. (2022). *PEP 701 – Syntactic formalization of f-strings*. Python Software Foundation. <https://peps.python.org/pep-0701/>
- Python Software Foundation. (2024a). *The Python language reference: Compound statements* (versión 3.12). <https://docs.python.org/3.12/reference/compound_stmts.html>
- Python Software Foundation. (2024b). *The Python language reference: Full grammar specification* (versión 3.12). <https://docs.python.org/3.12/reference/grammar.html>
- Python Software Foundation. (2024c). *The Python language reference: Lexical analysis* (versión 3.12). <https://docs.python.org/3.12/reference/lexical_analysis.html>
- R Core Team. (s. f.). *gram.y: Gramática del parser de R* [Código fuente]. <https://github.com/wch/r-source/blob/trunk/src/main/gram.y>
- R Core Team. (2023a). *Operator syntax and precedence* (`?Syntax`). <https://stat.ethz.ch/R-manual/R-devel/library/base/html/Syntax.html>
- R Core Team. (2023b). *R language definition* (versión 4.3). <https://cran.r-project.org/doc/manuals/r-release/R-lang.html>
- R Core Team. (2023c). *Reserved words in R* (`?Reserved`). <https://stat.ethz.ch/R-manual/R-devel/library/base/html/Reserved.html>
- van Rossum, G., Galindo, P., & Nikolaou, L. (2020). *PEP 617 – New PEG parser for CPython*. Python Software Foundation. <https://peps.python.org/pep-0617/>
- Wickham, H. (2019). *Advanced R* (2.ª ed.). CRC Press. <https://adv-r.hadley.nz/>
