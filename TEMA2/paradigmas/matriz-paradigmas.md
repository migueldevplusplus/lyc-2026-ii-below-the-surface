# Actividad I: Matriz descriptiva y análisis de paradigmas

**Asignación II — Lenguajes y Compiladores (Tema 2)**
**Integrante 2:** Actividad I

Un paradigma de programación no es una lista de características. Es un **modelo de
cómputo**: una respuesta a la pregunta "¿qué es un programa?". Para el paradigma
imperativo, un programa es una secuencia de órdenes que cambian la memoria. Para el
funcional, es una expresión que se evalúa. Para el lógico, es un conjunto de hechos y
reglas sobre los que se hacen preguntas. Elegir un paradigma decide qué problemas
serán fáciles de expresar y qué errores serán posibles.

Este documento analiza los cinco paradigmas que pide la guía. Para cada uno resuelve
el **mismo problema** (sumar los cuadrados de los números pares de una lista
`[1, 2, 3, 4, 5, 6]`, cuyo resultado es `4 + 16 + 36 = 56`), de modo que las
diferencias se vean en el código y no solo en la teoría. Al final analiza la
convergencia multiparadigma usando los cuatro lenguajes del benchmark.

---

## 0. Matriz descriptiva

| Eje | Imperativo / Estructural | Orientado a Objetos | Funcional | Lógico / Declarativo | Concurrente / Actores |
|---|---|---|---|---|---|
| **¿Qué es un programa?** | Secuencia de órdenes que modifican la memoria | Conjunto de objetos que colaboran enviándose mensajes | Composición de funciones que transforman valores | Conjunto de hechos y reglas lógicas | Conjunto de entidades aisladas que se comunican por mensajes |
| **El programador describe…** | *Cómo* llegar al resultado, paso a paso | *Quién* es responsable de cada dato y comportamiento | *Qué* transformación se aplica | *Qué* es verdad; el motor busca *cómo* | *Quién* habla con quién y qué se dicen |
| **Unidad de abstracción** | Procedimiento | Clase / objeto | Función | Relación (predicado) | Actor / proceso |
| **Estado** | Explícito, global o local, mutable | Encapsulado dentro de cada objeto | Evitado: valores inmutables | No existe como tal; hay variables lógicas que se ligan una sola vez | Privado de cada actor; nunca compartido |
| **Control de flujo** | Explícito: secuencia, selección, iteración | Explícito dentro de los métodos + despacho dinámico | Recursión y composición; orden de evaluación irrelevante si no hay efectos | Implícito: lo decide el motor de resolución (*backtracking*) | Llegada de mensajes; cada actor procesa uno a la vez |
| **Efectos secundarios** | Son el mecanismo principal | Permitidos, pero confinados en objetos | Eliminados o aislados (mónadas, tipos de efecto) | Mínimos en la teoría; aparecen en la práctica (E/S, `assert`) | Permitidos dentro del actor; hacia fuera solo mensajes |
| **Base teórica** | Máquina de Turing, arquitectura de von Neumann | Simula 67, Smalltalk, teoría de tipos y subtipos | Cálculo lambda (Church) | Lógica de primer orden, cláusulas de Horn, resolución (Robinson) | Modelo de actores (Hewitt), CSP (Hoare) |
| **Lenguajes representativos** | C, Pascal, Fortran, COBOL | Smalltalk, Java, C#, C++ | Haskell, Lisp, OCaml, F#, Elixir | Prolog, Datalog, Mercury | Erlang, Elixir, Akka (Scala), Pony |
| **Fortaleza** | Control fino del hardware y de la memoria; rendimiento predecible | Modelar dominios grandes con muchas entidades; extensión por polimorfismo | Razonar sobre el código; probar, paralelizar y componer sin miedo | Búsqueda, reglas de negocio, sistemas expertos, análisis de lenguajes | Sistemas distribuidos y tolerantes a fallos |
| **Coste** | Los errores de estado crecen con el tamaño del programa | Jerarquías de herencia rígidas; estado oculto pero igual mutable | Curva de aprendizaje; rendimiento menos predecible (pereza, recolección de basura) | Rendimiento difícil de prever; el control "se filtra" (corte `!`) | Depurar flujos asíncronos; los mensajes se pueden perder o desordenar entre actores distintos |

---

## 1. Paradigma Imperativo / Estructural

### 1.1 Gestión explícita del estado

En el paradigma imperativo, el estado del programa es el contenido de la memoria en un
momento dado, y el programador lo controla directamente: declara variables, les
asigna valores y los cambia. Este modelo es un reflejo casi directo de la
**arquitectura de von Neumann**: una memoria con celdas y un procesador que lee una
instrucción, la ejecuta y pasa a la siguiente. Por eso es el paradigma más cercano al
hardware y el que mejor rendimiento predecible ofrece.

### 1.2 Secuenciación de instrucciones

El orden importa: `x = x + 1; y = x * 2` no da lo mismo que `y = x * 2; x = x + 1`.
La **programación estructurada** puso orden en esa secuencia. Böhm y Jacopini (1966)
demostraron que cualquier algoritmo se puede escribir con solo tres estructuras:
**secuencia, selección (`if`) e iteración (`while`)**. Dos años después, Dijkstra
(1968) argumentó que el `goto` hacía los programas imposibles de razonar. De ahí
vienen los bloques, los bucles y las funciones que hoy damos por sentados.

```c
/* C: sumar los cuadrados de los pares */
int v[] = {1, 2, 3, 4, 5, 6};
int suma = 0;
for (int i = 0; i < 6; i++) {
    if (v[i] % 2 == 0) {
        suma += v[i] * v[i];
    }
}
/* suma = 56 */
```

### 1.3 Mutabilidad de memoria y efectos secundarios

La variable `suma` toma los valores `0 → 4 → 20 → 56`. Ese cambio en el tiempo es el
corazón del paradigma, y también su punto débil. Si una función modifica una variable
global, el resultado de llamarla depende de **cuándo** se llame y de qué se ejecutó
antes. Esto se llama **efecto secundario**: la función hace algo más que devolver un
valor.

### 1.4 Juicio crítico

El paradigma imperativo es inevitable, porque el procesador funciona así. Pero
escala mal: en un programa de cien mil líneas, cualquier función puede haber cambiado
cualquier variable, y entender un error obliga a reconstruir la historia completa de
la memoria. John Backus, el creador de Fortran, lo criticó en su conferencia del
Premio Turing (Backus, 1978): llamó al programa imperativo un "cuello de botella de
von Neumann", porque obliga a pensar palabra por palabra, como mueve los datos el
procesador. Casi todos los paradigmas que siguen nacieron para **controlar** el estado
mutable: encerrarlo (POO), eliminarlo (funcional), esconderlo detrás de un motor
(lógico) o aislarlo (actores).

**En el benchmark:** los cuatro programas (Python, R, Rust y Mojo) son puramente
imperativos: tres bucles anidados que modifican un acumulador y una matriz resultado.
Fue una decisión deliberada para que todos ejecuten exactamente las mismas
operaciones.

---

## 2. Paradigma Orientado a Objetos (POO)

### 2.1 Encapsulamiento

Un objeto agrupa **datos** (atributos) y **comportamiento** (métodos), y oculta los
datos detrás de una interfaz. El estado sigue siendo mutable, pero solo el propio
objeto puede cambiarlo. El efecto secundario no desaparece: queda **confinado**.

### 2.2 Polimorfismo

Un mismo mensaje produce comportamientos distintos según el objeto que lo recibe.
El código que envía el mensaje no necesita saber qué clase concreta tiene delante.
Es la forma que tiene la POO de extender un programa sin modificarlo.

### 2.3 Herencia vs. composición

La **herencia** reutiliza código creando subclases ("un `Perro` *es un* `Animal`").
La **composición** construye objetos a partir de otros ("un `Auto` *tiene un*
`Motor`"). Durante los años noventa la herencia se usó en exceso y dio lugar a
jerarquías profundas y frágiles: cambiar una clase base rompía decenas de subclases.
El libro de patrones de diseño de Gamma et al. (1994) lo resumió en una regla que hoy
es consenso: **"favorecer la composición sobre la herencia"**. Además, una subclase
solo es correcta si se puede usar en cualquier lugar donde se espera la clase padre
sin romper nada: el principio de sustitución de Liskov (Liskov y Wing, 1994).

```java
// Java: polimorfismo + composición, sin herencia de clases
interface Criterio {
    boolean acepta(int x);
}

class EsPar implements Criterio {
    public boolean acepta(int x) { return x % 2 == 0; }
}

class SumaCuadrados {
    private final Criterio criterio;   // composición: "tiene un" criterio
    private int total = 0;             // estado encapsulado

    SumaCuadrados(Criterio criterio) { this.criterio = criterio; }

    void agregar(int x) {
        if (criterio.acepta(x)) {      // polimorfismo: no sabe qué criterio es
            total += x * x;
        }
    }

    int resultado() { return total; }
}

// Uso
SumaCuadrados s = new SumaCuadrados(new EsPar());
for (int x : new int[]{1, 2, 3, 4, 5, 6}) s.agregar(x);
s.resultado();   // 56
```

Cambiar el criterio (por ejemplo, sumar los impares) solo requiere otra clase que
implemente `Criterio`. `SumaCuadrados` no se toca.

### 2.4 Abstracción basada en datos y comportamiento combinados

La POO modela el programa como un **mundo de entidades**: `Cliente`, `Factura`,
`Pedido`. Esa correspondencia con el dominio del problema explica su éxito en
software empresarial, donde el reto principal no es el algoritmo sino la cantidad de
conceptos que hay que organizar.

### 2.5 Juicio crítico

La POO resolvió un problema real: organizar programas grandes. Pero el ejemplo
muestra su coste: para sumar seis números hicieron falta una interfaz, dos clases y
un constructor. El estado sigue siendo mutable; solo está escondido, así que dos
hilos que llaman a `agregar` a la vez siguen teniendo una condición de carrera.
Alan Kay, que acuñó el término, insistió en que la idea central eran los **mensajes**
entre objetos, no las clases ni la herencia. Esa idea original está más cerca del
modelo de actores (sección 5) que de Java.

---

## 3. Paradigma Funcional

### 3.1 Inmutabilidad de datos

En el paradigma funcional, un valor no cambia nunca. En lugar de modificar una lista,
se crea una nueva. Esto parece costoso, pero las estructuras de datos persistentes
comparten la mayor parte de su memoria entre versiones, así que el coste real es
mucho menor de lo que aparenta.

### 3.2 Funciones como ciudadanos de primera clase

Una función es un valor más: se guarda en una variable, se pasa como argumento y se
devuelve como resultado. Las funciones que reciben o devuelven funciones se llaman
**de orden superior**: `map`, `filter` y `reduce` son las más conocidas.

```haskell
-- Haskell: el problema completo es una composición de funciones
sumaCuadradosPares :: [Int] -> Int
sumaCuadradosPares = sum . map (^2) . filter even

-- En el intérprete (GHCi):
-- > sumaCuadradosPares [1, 2, 3, 4, 5, 6]
-- 56
```

La línea se lee de derecha a izquierda: filtrar los pares, elevar cada uno al
cuadrado y sumar. No hay variables que cambien, ni índices, ni bucles. El `.` es la
composición de funciones de las matemáticas: `(f . g) x = f (g x)`.

### 3.3 Evaluación perezosa (*lazy evaluation*)

En Haskell, una expresión no se calcula hasta que su valor se necesita. Eso permite
trabajar con estructuras infinitas:

```haskell
primerosPares = take 3 (filter even [1..])   -- [2, 4, 6]
```

`[1..]` es la lista de **todos** los números naturales. Como `take 3` solo pide tres
elementos, el resto nunca se calcula. Hughes (1989) defendió que la pereza permite
separar "generar" de "consumir", y que eso hace los programas más modulares.

### 3.4 Transparencia referencial

Una expresión es **referencialmente transparente** si se puede reemplazar por su
valor sin cambiar el programa. `sumaCuadradosPares [1..6]` siempre vale `56`, sin
importar cuándo ni cuántas veces se evalúe. Esto permite razonar sobre el código
como sobre una ecuación, y al compilador le permite reordenar, cachear o paralelizar
cálculos con seguridad.

### 3.5 Eliminación programática de efectos colaterales

Un programa útil tiene que leer archivos e imprimir resultados, y eso son efectos.
El paradigma funcional no los elimina: los **aísla**. En Haskell, una función que hace
entrada/salida tiene el tipo `IO`, y el sistema de tipos impide mezclarla con código
puro sin declararlo. El efecto queda visible en la firma de la función.

### 3.6 Juicio crítico

El paradigma funcional elimina de raíz la clase de errores que más cuesta en el
imperativo: los de estado compartido. Por eso es la base de las herramientas de
procesamiento masivo de datos. MapReduce, de Google (Dean y Ghemawat, 2008), se llama
así por las funciones `map` y `reduce`, y funciona porque las operaciones sin efectos
se pueden repartir entre miles de máquinas sin coordinación. El coste es la curva de
aprendizaje y un rendimiento menos predecible. La pereza puede acumular millones de
cálculos pendientes en memoria (*space leaks*), y las estructuras inmutables
presionan al recolector de basura.

---

## 4. Paradigma Lógico / Declarativo

### 4.1 Programación basada en relaciones

En el paradigma lógico no se escriben funciones que calculan un resultado, sino
**relaciones** que son verdaderas o falsas. El programa es una base de conocimiento:
hechos (lo que se sabe) y reglas (cómo se deduce algo nuevo). Ejecutar el programa
es **hacer una pregunta**.

```prolog
% Prolog: hechos y reglas
progenitor(juan, maria).
progenitor(maria, ana).

ancestro(X, Y) :- progenitor(X, Y).
ancestro(X, Y) :- progenitor(X, Z), ancestro(Z, Y).

% Consultas
?- ancestro(juan, Quien).    % Quien = maria ; Quien = ana
?- ancestro(Quien, ana).     % Quien = maria ; Quien = juan
```

La misma relación `ancestro` responde dos preguntas distintas ("¿de quién es ancestro
Juan?" y "¿quiénes son ancestros de Ana?") sin cambiar una línea. En un lenguaje
imperativo harían falta dos funciones. Esta **reversibilidad** es el rasgo más
distintivo del paradigma.

### 4.2 Unificación

La **unificación** (Robinson, 1965) es el mecanismo que busca valores para las
variables de modo que dos términos sean iguales. Al preguntar `ancestro(juan, Quien)`,
Prolog unifica la consulta con la cabeza de la regla `ancestro(X, Y)` y liga
`X = juan`, `Y = Quien`. La unificación funciona en ambas direcciones, y por eso la
relación es reversible.

### 4.3 Resolución de cláusulas de Horn

Una **cláusula de Horn** es una disyunción con, como mucho, un literal positivo. La
regla `ancestro(X, Y) :- progenitor(X, Z), ancestro(Z, Y).` equivale en lógica a:

```text
ancestro(X,Y) ∨ ¬progenitor(X,Z) ∨ ¬ancestro(Z,Y)
```

Prolog responde las consultas con **resolución SLD**. Para demostrar un objetivo, lo
reemplaza por el cuerpo de una regla que lo concluye, y repite hasta llegar a hechos
conocidos. Si un camino falla, retrocede (*backtracking*) y prueba la siguiente
regla. Restringirse a cláusulas de Horn es lo que hace que esta búsqueda sea
eficiente. Con lógica de primer orden completa, el problema sería mucho más costoso.

### 4.4 Abstracción total del flujo de control

El programador no escribe bucles ni decide el orden de los pasos. El motor de
inferencia lo hace. Kowalski (1979) lo resumió así: **Algoritmo = Lógica + Control**.
El programador aporta la lógica y el lenguaje aporta el control.

```prolog
% El problema común, escrito como relación
suma_cuadrados_pares([], 0).
suma_cuadrados_pares([X | Resto], S) :-
    X mod 2 =:= 0,
    suma_cuadrados_pares(Resto, S1),
    S is S1 + X * X.
suma_cuadrados_pares([X | Resto], S) :-
    X mod 2 =\= 0,
    suma_cuadrados_pares(Resto, S).

?- suma_cuadrados_pares([1, 2, 3, 4, 5, 6], S).   % S = 56
```

### 4.5 Juicio crítico

La promesa de "abstracción total del control" no se cumple del todo. En el ejemplo,
los operadores aritméticos (`=:=`, `is`) solo funcionan con valores ya conocidos, así
que esta relación **no es reversible**. Si se pregunta "¿qué lista da 56?"
(`suma_cuadrados_pares(L, 56)`), SWI-Prolog responde con un `instantiation_error`. El orden de las cláusulas
cambia el rendimiento, y una regla recursiva mal ordenada puede producir un bucle
infinito. Por eso Prolog tiene el **corte** (`!`), una instrucción que poda el
*backtracking*: es control imperativo infiltrado en un lenguaje declarativo. El
paradigma brilla en búsqueda, reglas de negocio y análisis de lenguajes (Colmerauer
creó Prolog para procesar lenguaje natural; véase Colmerauer y Roussel, 1993), pero
como lenguaje de propósito general nunca despegó. Sus ideas, en cambio, viven en
otros sitios: SQL y Datalog son declarativos, y el compilador de Rust resuelve los
*traits* con técnicas de programación lógica (proyecto Chalk).

---

## 5. Paradigma Concurrente / Actores (emergente)

### 5.1 Modelos de paso de mensajes

El modelo de actores (Hewitt et al., 1973) define el cómputo como un conjunto de
**actores**. Cada uno puede hacer solo tres cosas al recibir un mensaje: enviar
mensajes a otros actores, crear actores nuevos y decidir cómo responderá al siguiente
mensaje. No hay memoria compartida. La única forma de comunicarse es enviar un
mensaje.

```erlang
%% Erlang: un actor que acumula la suma de cuadrados de los pares
acumulador(Total) ->
    receive
        {agregar, X} when X rem 2 =:= 0 ->
            acumulador(Total + X * X);
        {agregar, _} ->
            acumulador(Total);
        {consultar, De} ->
            De ! {total, Total},
            acumulador(Total)
    end.

%% Uso
Pid = spawn(fun() -> acumulador(0) end),
[Pid ! {agregar, N} || N <- [1, 2, 3, 4, 5, 6]],
Pid ! {consultar, self()},
receive {total, T} -> T end.   %% 56
```

El "estado" del actor (`Total`) no es una variable que cambia. Es el argumento de una
función recursiva que se vuelve a llamar con el valor nuevo. Erlang combina así dos
paradigmas: actores hacia fuera y funcional hacia dentro.

### 5.2 Aislamiento estricto de estado entre entidades concurrentes

Cada actor tiene su propia memoria y procesa **un mensaje a la vez**. Dentro de un
actor no hay concurrencia, así que no hacen falta candados (*locks*). La
concurrencia ocurre **entre** actores, que no pueden tocar la memoria de los otros.

### 5.3 Mitigación de condiciones de carrera a nivel de diseño lingüístico

Una **carrera de datos** (*data race*) ocurre cuando dos hilos acceden a la misma
memoria al mismo tiempo y al menos uno escribe. En lenguajes como C o Java, evitarlas
depende de la disciplina del programador. En el modelo de actores **son imposibles
por construcción**: si no hay memoria compartida, no hay nada sobre lo que competir.
El lenguaje elimina el error en lugar de pedirle al programador que lo evite.

Rust llega al mismo resultado por otro camino. Su sistema de propiedad (*ownership*)
y los *traits* `Send` y `Sync` hacen que el compilador **rechace** un programa con
carreras de datos (Klabnik y Nichols, 2023). Conviene ser precisos: tanto los actores
como Rust eliminan las *carreras de datos*, pero no todas las *condiciones de carrera*
lógicas. Dos actores pueden recibir mensajes en un orden inesperado, y eso sigue
siendo un error de diseño.

### 5.4 Juicio crítico

Este paradigma se considera emergente no porque sea nuevo (los actores son de 1973 y
Erlang de 1986), sino porque **el hardware lo volvió necesario**. Hacia 2005 los
procesadores dejaron de subir su frecuencia y empezaron a multiplicar núcleos. Sutter
(2005) lo llamó "el fin del almuerzo gratis": el software ya no se aceleraría solo con
cada generación de CPU, y había que escribirlo concurrente. Erlang demostró el valor
del modelo en centrales telefónicas con disponibilidad de "nueve nueves", gracias a
la filosofía *let it crash*: si un actor falla, un supervisor lo reinicia sin afectar
al resto (Armstrong, 2003). El coste es la depuración: el flujo de un programa
asíncrono no se lee de arriba abajo, y reproducir un error que depende del orden de
llegada de los mensajes es muy difícil.

---

## 6. Convergencia multiparadigma

### 6.1 El fenómeno

Los cinco paradigmas se presentan por separado, pero casi ningún lenguaje moderno
pertenece a uno solo. Desde mediados de los 2000, los lenguajes de propósito general
más usados han ido **incorporando rasgos de otros paradigmas**, sobre todo del
funcional y del concurrente:

| Año | Lenguaje | Rasgo incorporado | Paradigma de origen |
|---|---|---|---|
| 2007 | C# 3.0 | Expresiones lambda y LINQ (consultas tipo `map` / `filter`) | Funcional, declarativo |
| 2011 | C++11 | Lambdas, `auto`, modelo de memoria para hilos | Funcional, concurrente |
| 2012 | C# 5.0 | `async` / `await` | Concurrente |
| 2014 | Java 8 | Lambdas, `Stream` (`map`, `filter`, `reduce`), `Optional` | Funcional |
| 2015 | JavaScript ES2015 | `class` sobre un lenguaje de prototipos y funciones | Orientado a objetos |
| 2015 | Python 3.5 | `async` / `await` | Concurrente |
| 2019 | Rust 1.39 | `async` / `.await` | Concurrente |
| 2021 | Python 3.10 | `match` (*pattern matching* estructural) | Funcional |
| 2021 | Swift 5.5 | `actor` como palabra clave del lenguaje | Actores |
| 2023 | Java 21 | *Pattern matching* en `switch`, *records*, hilos virtuales | Funcional, concurrente |

### 6.2 Por qué ocurre: las demandas del mercado

1. **Hardware multinúcleo.** Cuando la velocidad dejó de venir de la frecuencia del
   procesador, la concurrencia pasó de ser una especialidad a ser una necesidad. Los
   lenguajes adoptaron `async` / `await`, actores e inmutabilidad, porque el estado
   mutable compartido es el principal obstáculo para usar varios núcleos.
2. **Procesamiento de datos.** Big data, ciencia de datos e inteligencia artificial
   trabajan con colecciones enormes, y `map` / `filter` / `reduce` expresan esas
   transformaciones mejor que los bucles. Además, se paralelizan casi gratis.
3. **Seguridad y fiabilidad.** Los errores de memoria y de estado son caros. El
   equipo de Chromium (Google) reporta que alrededor del 70 % de sus errores de
   seguridad graves son problemas de seguridad de memoria (The Chromium Projects,
   s. f.). Eso empujó la inmutabilidad por defecto y los sistemas de tipos más
   estrictos (Rust).
4. **Productividad y competencia entre lenguajes.** Java añadió lambdas en 2014
   mientras Scala, Kotlin y C# ofrecían programación funcional en la misma plataforma.
   Un lenguaje que no evoluciona pierde desarrolladores.

### 6.3 Los cuatro lenguajes del benchmark

| Paradigma | Python | R | Rust | Mojo |
|---|---|---|---|---|
| **Imperativo** | Base del lenguaje | Base del lenguaje (bucles, asignación) | Base del lenguaje | Base del lenguaje |
| **Orientado a objetos** | Todo es objeto; clases, herencia múltiple | Tres sistemas distintos: S3, S4 y Reference Classes (más R6 como paquete) | Sin herencia de clases: `struct` + `trait` (polimorfismo por traits) | Sin clases (`class` está reservada): `struct` + `trait` |
| **Funcional** | Parcial: funciones de primera clase, comprensiones, generadores perezosos; sin inmutabilidad garantizada ni optimización de recursión de cola; `lambda` de una sola expresión | Fuerte: funciones como valores, `lapply` / `Map` / `Reduce`, argumentos perezosos, copia al modificar | Fuerte: inmutable por defecto, *closures*, iteradores, `enum` algebraicos, *pattern matching* | Parcial: *closures* y funciones como parámetros de compilación |
| **Lógico** | No (solo con librerías) | No | No en el lenguaje (el resolvedor de *traits* usa técnicas lógicas) | No |
| **Concurrente** | `asyncio`, hilos limitados por el GIL (versión sin GIL experimental desde 3.13), `multiprocessing` | Procesos paralelos (`parallel`, `future`); sin hilos para código R | `async` / `await`, canales, y el compilador prohíbe las carreras de datos | Paralelismo de datos: SIMD, `parallelize`, GPU |

Lo que muestra la tabla:

- **Ninguno de los cuatro es de un solo paradigma.** El imperativo es la base común,
  y sobre él cada uno elige qué tomar de los demás.
- **Rust y Mojo rechazan la herencia de clases.** Son los dos lenguajes más jóvenes
  de la tabla, y ambos adoptaron la composición con `trait` en lugar de jerarquías de
  clases. Es la regla de Gamma et al. (1994) convertida en diseño del lenguaje.
- **R es más funcional de lo que parece.** La guía lo presenta como funcional y
  vectorizado, y es correcto: en R las funciones son valores, los argumentos se
  evalúan de forma perezosa y modificar un vector crea una copia. Su POO, en cambio,
  muestra el lado malo de la convergencia: tres sistemas de objetos incompatibles
  entre sí, añadidos en épocas distintas.
- **Python adoptó la superficie funcional, pero no sus garantías.** Tiene `map`,
  comprensiones y `lambda`, pero cualquier lista puede cambiar en cualquier momento y
  Guido van Rossum rechazó expresamente la optimización de recursión de cola.

### 6.4 Juicio crítico: el coste de la convergencia

La convergencia no es gratis:

- **Complejidad.** C++ incorporó casi todos los paradigmas y hoy es uno de los
  lenguajes más difíciles de dominar. Cada rasgo nuevo interactúa con todos los
  anteriores.
- **Rasgos a medias.** Las lambdas de Java no pueden modificar variables locales
  externas. La `lambda` de Python solo admite una expresión. Un rasgo funcional
  injertado en un lenguaje imperativo rara vez trae todas las garantías del original,
  porque la inmutabilidad no se puede añadir después sin romper el código existente.
- **Varias formas de hacer lo mismo.** En Python, una suma de cuadrados de pares se
  puede escribir con un bucle, con una comprensión, con `map` + `filter` o con
  `reduce`. En un equipo, eso significa cuatro estilos distintos en la misma base de
  código.

La conclusión no es que la convergencia sea mala, sino que **los paradigmas son
herramientas, no identidades**. La propia guía lo dice: "aunque existen diferentes
paradigmas siempre nos enamoramos de uno", pero hay que dominar todos y aplicar cada
uno según el problema.

### 6.5 Relación con el benchmark

El benchmark de la Actividad II obliga a los cuatro lenguajes a usar el **mismo
paradigma**: imperativo puro, con tres bucles anidados. Esa restricción tiene una
consecuencia que conviene decir en el informe: **el benchmark mide modelos de
ejecución, no paradigmas**.

R en su estilo natural (vectorizado y funcional) resolvería la multiplicación con
`A %*% B` en menos de un segundo, porque esa operación llama a una biblioteca
compilada (BLAS). Python haría lo mismo con NumPy. Al prohibirlos, el benchmark saca
a R y a Python de su paradigma natural y los obliga a ejecutar mil millones de
operaciones una a una en el intérprete. Es una comparación justa entre compilado e
interpretado, pero no dice nada sobre qué paradigma es "más rápido". Esa pregunta, de
hecho, no tiene sentido: el rendimiento depende de cómo se implementa un lenguaje, no
del paradigma que favorece.

---

## 7. Conclusión

Los cinco paradigmas son cinco respuestas distintas al mismo problema de fondo: **cómo
manejar el estado de un programa**. El imperativo lo expone, la POO lo encierra, el
funcional lo elimina, el lógico lo esconde detrás de un motor de inferencia y el de
actores lo aísla en entidades que no comparten memoria. Cada respuesta hace fáciles
unos errores y difíciles otros.

La convergencia multiparadigma muestra que la industria no eligió un ganador. Tomó de
cada paradigma lo que resolvía un problema concreto: lambdas para procesar datos,
`async` para la concurrencia, *traits* en lugar de herencia para la flexibilidad. Los
lenguajes más recientes del benchmark, Rust y Mojo, son el resultado de esa mezcla
hecha desde el diseño y no añadida después. Por eso se sienten más coherentes que los
lenguajes que acumularon paradigmas con el tiempo, como C++, Java o R.

---

## 8. Referencias

- Apple Inc. (s. f.). *Concurrency*. The Swift Programming Language. <https://docs.swift.org/swift-book/documentation/the-swift-programming-language/concurrency/>
- Armstrong, J. (2003). *Making reliable distributed systems in the presence of software errors* [Tesis doctoral, Royal Institute of Technology]. <https://erlang.org/download/armstrong_thesis_2003.pdf>
- Backus, J. (1978). Can programming be liberated from the von Neumann style? A functional style and its algebra of programs. *Communications of the ACM, 21*(8), 613–641. <https://doi.org/10.1145/359576.359579>
- Böhm, C., & Jacopini, G. (1966). Flow diagrams, Turing machines and languages with only two formation rules. *Communications of the ACM, 9*(5), 366–371. <https://doi.org/10.1145/355592.365646>
- The Chromium Projects. (s. f.). *Memory safety*. <https://www.chromium.org/Home/chromium-security/memory-safety/>
- Colmerauer, A., & Roussel, P. (1993). The birth of Prolog. En *The second ACM SIGPLAN conference on History of programming languages* (pp. 37–52). ACM. <https://doi.org/10.1145/154766.155362>
- Dean, J., & Ghemawat, S. (2008). MapReduce: Simplified data processing on large clusters. *Communications of the ACM, 51*(1), 107–113. <https://doi.org/10.1145/1327452.1327492>
- Dijkstra, E. W. (1968). Go to statement considered harmful. *Communications of the ACM, 11*(3), 147–148. <https://doi.org/10.1145/362929.362947>
- Gamma, E., Helm, R., Johnson, R., & Vlissides, J. (1994). *Design patterns: Elements of reusable object-oriented software*. Addison-Wesley.
- Gross, S. (2023). *PEP 703 – Making the global interpreter lock optional in CPython*. Python Software Foundation. <https://peps.python.org/pep-0703/>
- Hewitt, C., Bishop, P., & Steiger, R. (1973). A universal modular ACTOR formalism for artificial intelligence. En *Proceedings of the 3rd International Joint Conference on Artificial Intelligence* (pp. 235–245). <https://www.ijcai.org/Proceedings/73/Papers/027B.pdf>
- Hughes, J. (1989). Why functional programming matters. *The Computer Journal, 32*(2), 98–107. <https://doi.org/10.1093/comjnl/32.2.98>
- Klabnik, S., & Nichols, C. (2023). *Fearless concurrency*. En *The Rust programming language* (cap. 16). <https://doc.rust-lang.org/book/ch16-00-concurrency.html>
- Kowalski, R. (1979). Algorithm = logic + control. *Communications of the ACM, 22*(7), 424–436. <https://doi.org/10.1145/359131.359136>
- Liskov, B. H., & Wing, J. M. (1994). A behavioral notion of subtyping. *ACM Transactions on Programming Languages and Systems, 16*(6), 1811–1841. <https://doi.org/10.1145/197320.197383>
- Oracle. (2014). *What's new in JDK 8*. <https://www.oracle.com/java/technologies/javase/8-whats-new.html>
- Robinson, J. A. (1965). A machine-oriented logic based on the resolution principle. *Journal of the ACM, 12*(1), 23–41. <https://doi.org/10.1145/321250.321253>
- Rust Project Developers. (s. f.). *The Chalk book*. <https://rust-lang.github.io/chalk/book/>
- Sebesta, R. W. (2019). *Concepts of programming languages* (12.ª ed.). Pearson.
- Sutter, H. (2005). The free lunch is over: A fundamental turn toward concurrency in software. *Dr. Dobb's Journal, 30*(3). <http://www.gotw.ca/publications/concurrency-ddj.htm>
- Van Roy, P., & Haridi, S. (2004). *Concepts, techniques, and models of computer programming*. MIT Press.
- Wickham, H. (2019). *Advanced R* (2.ª ed.). CRC Press. <https://adv-r.hadley.nz/>
