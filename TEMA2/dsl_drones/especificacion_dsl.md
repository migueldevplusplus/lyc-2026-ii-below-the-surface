# AVIOR

## Lenguaje de misión para vuelo autónomo y supervisión de drones

**Asignatura:** Lenguajes y Compiladores — UNEG, 2026-II  
**Grupo:** Below the Surface  
**Producto:** Actividad III — Diseño de un DSL para Sistemas Ciberfísicos de Vuelo  
**Extensión oficial de programas:** `.avior`

---

## 1. Identidad del lenguaje

**AVIOR** (*Automatización de Vuelo para Inspección, Observación y Reacción*) es un lenguaje de dominio específico, imperativo y determinista, diseñado para que un operador describa rutas de vuelo, políticas de seguridad y planes de contingencia de un dron de forma legible, verificable y auditable.

AVIOR no pretende ser un lenguaje de propósito general. Su universo cerrado de instrucciones corresponde a los subsistemas físicos del vehículo:

| Subsistema físico | Representación en AVIOR |
|---|---|
| Propulsión y actuación de vuelo | `armar_motores`, `despegar`, `mover_a`, `ascender`, `avanzar`, `evadir_obstaculo`, `aterrizar_seguro`, `desarmar_motores` |
| IMU / GNSS / LiDAR | `leer_altitud`, `leer_inclinacion`, `distancia_obstaculo` |
| Telemetría energética (LiPo) | `leer_bateria`, `leer_voltaje_bateria`, `leer_temperatura_bateria` |
| Proximidad y obstáculos | `distancia_obstaculo`, `evadir_obstaculo` |
| Carga útil y misión | `liberar_carga`, `activar_retorno_base`, `registrar`, `finalizar_mision` |

**Filosofía de diseño:** un programa AVIOR es una *política de misión explícita*. Cada umbral energético, cada distancia de seguridad y cada plan alternativo queda escrito en el código; nada crítico depende de valores ocultos del controlador de vuelo.

**Restricciones deliberadas para mantener el lenguaje pequeño y analizable:**

- Sin funciones definidas por el usuario, sin recursión, sin punteros y sin memoria dinámica.
- Sin hilos ni concurrencia: una sola secuencia de control.
- Sin `evaluar` ni generación dinámica de código.
- Un único tipo de dato compuesto implícito: la telemetría del dron, accesible solo mediante primitivas de lectura.
- Todos los programas terminan; el entorno de ejecución aplica un *watchdog* de misión y una recuperación segura ante fallos.

---

## 2. Problema HMI y supervisión autónoma

### 2.1 Contexto operativo

Una estación de control supervisa uno o varios drones en misiones de **inspección de infraestructura** y **entrega de carga** en entornos variables (viento, obstáculos móviles, zonas sin GNSS fiable). El operador debe definir la misión, autorizar el despegue y conservar la capacidad de tomar el control, pero la latencia del enlace y la carga cognitiva hacen imposible pilotar manualmente cada corrección.

### 2.2 Problemas de interfaz hombre-máquina

1. **Sobrecarga de telemetría:** altitud, batería, inclinación, distancia a obstáculos y estado de carga cambian a alta frecuencia. El operador necesita que el programa resuma la política, no que reaccione a cada dato.
2. **Fatiga de alarmas:** un umbral mal declarado o una alarma repetitiva oculta la falla realmente crítica. AVIOR obliga a nombrar y centralizar los umbrales como constantes.
3. **Modo confuso:** el operador no siempre sabe si el dron está en ruta, evadiendo, retornando o aterrizando. Las primitivas de AVIOR hacen explícita cada transición y `registrar` deja una traza de auditoría.
4. **Explicabilidad:** ante una pérdida de enlace o un aborto, debe poder reconstruirse *por qué* actuó el vehículo. La secuencia `si`/`sino_si`/`sino` y los eventos registrados proporcionan esa explicación.
5. **Seguridad ante todo:** la energía y la proximidad son recursos críticos. El lenguaje prioriza la batería sobre la ruta y prohíbe implícitamente seguir avanzando cuando el margen es insuficiente.

### 2.3 Respuesta de diseño

AVIOR separa tres responsabilidades:

- **El operador** declara la misión y sus umbrales (programa `.avior`).
- **El *runtime* de vuelo** ejecuta las primitivas sobre el *flight controller*, aplica los chequeos físicos de último recurso y registra la telemetría.
- **La HMI** muestra el estado, los eventos y las alertas; nunca interpreta código arbitrario.

El resultado es un contrato legible: *si ocurre X, el dron hará Y y registrará Z*.

---

## 3. Alfabeto y reglas léxicas

### 3.1 Alfabeto

El analizador léxico acepta los siguientes caracteres fuera de cadenas y comentarios:

```text
A-Z  a-z  0-9  _  (  )  ,  ;  =  <  >  !  +  -  *  /  .  %  °  "  \  espacio  tabulador  salto_de_línea
```

Dentro de cadenas y comentarios se admite UTF-8 (por ejemplo, vocales acentuadas). Cualquier otro carácter fuera de esos contextos produce un error léxico.

### 3.2 Reglas generales

1. **Sensibilidad a mayúsculas:** `Bateria` y `bateria` son identificadores distintos; las palabras reservadas se escriben siempre en minúsculas.
2. **Espacios en blanco:** espacios, tabuladores y saltos de línea se descartan y solo separan tokens.
3. **Comentarios:** `//` inicia un comentario de línea hasta el final del renglón. No existen comentarios de bloque ni comentarios anidados.
4. **Maximal munch:** ante prefijos válidos se elige el lexema más largo (`<=` antes que `<`, `==` antes que `=`, `°C` antes que `°`).
5. **Sin ambigüedad numérica:** el signo menos es un operador unario, no parte del literal. Así, `-3.5m` se lexicografía como `-` y `3.5m`.
6. **Unidades pegadas al número:** no se admite espacio entre la magnitud y su unidad. `3.5m` es válido; `3.5 m` no forma un único literal numérico.
7. **Fin de archivo:** el analizador agrega el token `EOF` al final.

### 3.3 Tabla exhaustiva de tokens

| Categoría | Lexema / patrón | Token | Descripción |
|---|---|---|---|
| Identificador | `[A-Za-z_][A-Za-z0-9_]*` | `ID` | Nombre de variable, waypoint o umbral definido por el usuario |
| Número | `[0-9]+(\.[0-9]+)?` seguido opcionalmente de una unidad | `NUMERO` | Literal entero o decimal, con magnitud pura o unidad |
| Cadena | `"..."` | `CADENA` | Texto para mensajes y registros |
| Booleano | `verdadero` | `VERDADERO` | Literal lógico verdadero |
| Booleano | `falso` | `FALSO` | Literal lógico falso |
| Condicional | `si` | `SI` | Inicio de estructura condicional |
| Condicional | `entonces` | `ENTONCES` | Separador condición → bloque |
| Condicional | `sino_si` | `SINO_SI` | Rama condicional adicional |
| Condicional | `sino` | `SINO` | Rama final alternativa |
| Condicional | `fin_si` | `FIN_SI` | Cierre de estructura condicional |
| Iteración | `mientras` | `MIENTRAS` | Inicio de bucle con precondición |
| Iteración | `hacer` | `HACER` | Separador condición → cuerpo del bucle |
| Iteración | `fin_mientras` | `FIN_MIENTRAS` | Cierre del bucle |
| Declaración | `definir` | `DEFINIR` | Declaración de variable mutable |
| Declaración | `constante` | `CONSTANTE` | Declaración de constante inmutable |
| Lógica | `y` | `Y` | Conjunción lógica (evaluación con cortocircuito) |
| Lógica | `o` | `O` | Disyunción lógica (evaluación con cortocircuito) |
| Lógica | `no` | `NO` | Negación lógica |
| Primitiva | `armar_motores` | `PRIM_ARMAR` | Arma los motores tras verificar precondiciones |
| Primitiva | `despegar` | `PRIM_DESPEGAR` | Despegue vertical controlado hasta una altitud |
| Primitiva | `aterrizar_seguro` | `PRIM_ATERRIZAR` | Descenso y aterrizaje controlados, bloqueante |
| Primitiva | `mover_a` | `PRIM_MOVER` | Desplazamiento vectorial a una coordenada |
| Primitiva | `ascender` | `PRIM_ASCENDER` | Ascenso compensatorio |
| Primitiva | `avanzar` | `PRIM_AVANZAR` | Avance frontal según la orientación actual |
| Primitiva | `evadir_obstaculo` | `PRIM_EVADIR` | Maniobra lateral/vertical de evasión |
| Primitiva | `activar_retorno_base` | `PRIM_RTL` | Retorno autónomo a base, bloqueante hasta aterrizar |
| Primitiva | `desarmar_motores` | `PRIM_DESARMAR` | Desarma los motores en tierra |
| Primitiva | `liberar_carga` | `PRIM_LIBERAR` | Libera la carga útil en el punto de misión |
| Primitiva | `leer_altitud` | `PRIM_ALTITUD` | Altitud actual sobre el despegue |
| Primitiva | `leer_bateria` | `PRIM_BATERIA` | Porcentaje de carga de la batería |
| Primitiva | `distancia_obstaculo` | `PRIM_OBSTACULO` | Distancia al obstáculo más cercano |
| Primitiva | `leer_inclinacion` | `PRIM_INCLINACION` | Magnitud de inclinación respecto a la horizontal |
| Primitiva | `leer_voltaje_bateria` | `PRIM_VOLTAJE` | Voltaje del paquete de baterías |
| Primitiva | `leer_temperatura_bateria` | `PRIM_TEMP` | Temperatura del paquete de baterías |
| Primitiva | `mision_activa` | `PRIM_MISION` | Indica si la misión sigue activa |
| Primitiva | `esperar` | `PRIM_ESPERAR` | Pausa bloqueante en segundos |
| Primitiva | `registrar` | `PRIM_REGISTRAR` | Escribe un evento en la bitácora de misión |
| Primitiva | `finalizar_mision` | `PRIM_FINALIZAR` | Marca la misión como terminada sin aterrizar |
| Asignación | `=` | `ASIG` | Asignación o inicialización |
| Relacional | `==` | `IGUAL` | Igualdad |
| Relacional | `!=` | `DISTINTO` | Desigualdad |
| Relacional | `<` | `MENOR` | Menor que |
| Relacional | `<=` | `MENOR_IGUAL` | Menor o igual que |
| Relacional | `>` | `MAYOR` | Mayor que |
| Relacional | `>=` | `MAYOR_IGUAL` | Mayor o igual que |
| Aritmético | `+` | `MAS` | Suma |
| Aritmético | `-` | `MENOS` | Resta o signo unario |
| Aritmético | `*` | `POR` | Multiplicación |
| Aritmético | `/` | `ENTRE` | División |
| Delimitador | `(` | `PAREN_IZQ` | Abre agrupación o lista de argumentos |
| Delimitador | `)` | `PAREN_DER` | Cierra agrupación o lista de argumentos |
| Delimitador | `,` | `COMA` | Separa argumentos |
| Delimitador | `;` | `PUNTO_Y_COMA` | Termina una sentencia simple |
| Control léxico | `//[^\n]*` | `COMENTARIO` | Se descarta |
| Control léxico | `[ \t\r\n]+` | `ESPACIO` | Se descarta |
| Control léxico | fin de archivo | `EOF` | Centinela de fin de programa |

### 3.4 Identificadores de usuario frente a lexemas reservados

- Un **identificador de usuario** (`ID`) nombra variables, waypoints, umbrales o destinos: `destino_x`, `umbral_seguridad`, `BATERIA_CRITICA`.
- Un **lexema reservado** es una palabra clave estructural o el nombre de una primitiva. Nunca puede usarse como identificador.
- La comparación se hace contra la tabla de palabras reservadas **antes** de aceptar un `ID`. Por ello `si`, `mover_a` o `verdadero` no son identificadores válidos.
- Convención (no obligatoria): `MAYUSCULAS_CON_GUION_BAJO` para constantes, `minusculas_con_guion_bajo` para variables y waypoints.
- Ejemplos válidos: `ruta_1`, `_reserva`, `destino_y`, `limite_energetico`.
- Ejemplos inválidos: `3ruta` (empieza con dígito), `destino-x` (contiene `-`), `mientras` (reservada).

### 3.5 Literales numéricos

```ebnf
NUMERO ::= DIGITO { DIGITO } [ "." DIGITO { DIGITO } ] [ UNIDAD ]
UNIDAD ::= "m" | "cm" | "%" | "V" | "°C" | "°" | "s"
```

- `10`, `3.5`, `0.25` son magnitudes puras (coordenadas, conteos).
- `5.0m`, `35cm`, `18%`, `12.6V`, `20°C`, `45°`, `2s` llevan unidad.
- No se admiten notación exponencial, separador de miles ni coma decimal.
- El signo se representa con el operador unario `-`.

### 3.6 Literales de cadena y booleanos

```ebnf
CADENA ::= '"' { CARÁCTER_SIN_COMILLA | "\" ("\"" | "\\" | "n" | "t") } '"'
BOOLEANO ::= "verdadero" | "falso"
```

Las cadenas no pueden ocupar varias líneas. Las secuencias de escape aceptadas son `\"`, `\\`, `\n` y `\t`.

### 3.7 Errores léxicos

Son errores léxicos, entre otros: un carácter no permitido, una cadena sin cierre, un comentario mal formado, un número como `3.` o `.5`, y el uso de una palabra reservada en posición de identificador. El compilador reporta línea, columna y lexema ofensor.

---

## 4. Palabras clave obligatorias

### 4.1 Estructuras de control

| Palabra clave | Uso |
|---|---|
| `si` … `entonces` … `sino_si` … `sino` … `fin_si` | Decisión con cero o más ramas `sino_si` y una rama final opcional `sino` |
| `mientras` … `hacer` … `fin_mientras` | Iteración con precondición; el cuerpo se ejecuta mientras la condición sea verdadera |
| `definir` | Declara una variable mutable |
| `constante` | Declara un valor inmutable |
| `y`, `o`, `no` | Operadores lógicos con cortocircuito |
| `verdadero`, `falso` | Literales booleanos |

La forma `repetir_hasta` no se incluye: un solo tipo de bucle reduce la gramática y cubre los escenarios. Cualquier repetición con postcondición puede expresarse con `mientras`.

### 4.2 Primitivas físicas y de misión

Todas son palabras reservadas y se invocan con paréntesis. Las que no reciben argumentos usan `()`.

| Primitiva | Firma | Efecto físico o de supervisión |
|---|---|---|
| `armar_motores()` | `→ vacío` | Verifica batería mínima y ausencia de fallas; arma los motores |
| `despegar(altitud_m)` | `NUMERO[m] → vacío` | Despegue vertical controlado hasta la altitud indicada |
| `aterrizar_seguro()` | `→ vacío` | Descenso controlado y aterrizaje; bloqueante e idempotente |
| `mover_a(x, y, z)` | `NUMERO, NUMERO, NUMERO[m] → vacío` | Desplazamiento vectorial al punto objetivo |
| `ascender(altitud_m)` | `NUMERO[m] → vacío` | Ascenso compensatorio hasta una altitud relativa |
| `avanzar(distancia_m)` | `NUMERO[m] → vacío` | Avance frontal según la orientación actual |
| `evadir_obstaculo(direccion, distancia_m)` | `CADENA, NUMERO[m] → vacío` | Maniobra de evasión lateral o vertical |
| `activar_retorno_base()` | `→ vacío` | Inicia RTL, supervisa el retorno y aterriza en base; bloqueante |
| `desarmar_motores()` | `→ vacío` | Desarma los motores; solo es válido con el dron en tierra |
| `liberar_carga()` | `→ vacío` | Abre el compartimento y libera la carga útil |
| `leer_altitud()` | `→ NUMERO[m]` | Altitud actual |
| `leer_bateria()` | `→ NUMERO[%]` | Carga restante de la batería |
| `distancia_obstaculo()` | `→ NUMERO[m]` | Distancia al obstáculo más cercano |
| `leer_inclinacion()` | `→ NUMERO[°]` | Inclinación absoluta respecto a la horizontal |
| `leer_voltaje_bateria()` | `→ NUMERO[V]` | Voltaje del paquete |
| `leer_temperatura_bateria()` | `→ NUMERO[°C]` | Temperatura del paquete |
| `mision_activa()` | `→ BOOLEANO` | Estado lógico de la misión |
| `esperar(segundos)` | `NUMERO[s] → vacío` | Pausa bloqueante |
| `registrar(mensaje)` | `CADENA → vacío` | Añade un evento a la bitácora |
| `finalizar_mision()` | `→ vacío` | Cambia el estado de misión a inactivo; no aterriza por sí sola |

**Semántica de seguridad relevante**

- `armar_motores()` falla de forma segura si la batería es inferior al mínimo físico del controlador.
- `despegar()` exige motores armados y un área de despegue despejada.
- `aterrizar_seguro()` nunca corta la sustentación en el aire: desciende controladamente y, al tocar tierra, deja el vehículo en estado seguro.
- `activar_retorno_base()` no desarma motores en vuelo; solo lo hace después de aterrizar.
- `liberar_carga()` exige altitud mínima y misión activa.
- Cualquier fallo de ejecución no capturado por el programa dispara la rutina del *runtime*: RTL si hay energía suficiente; en caso contrario, aterrizaje seguro y desarme.

---

## 5. Gramática EBNF

### 5.1 Notación

- `{ X }` significa cero o más repeticiones de `X`.
- `[ X ]` significa `X` opcional.
- `|` separa alternativas.
- Los terminales van entre comillas.
- `EOF` representa el fin de archivo.

### 5.2 Reglas (10 producciones)

```ebnf
programa    ::= { sentencia } EOF ;

sentencia   ::= [ "definir" | "constante" ] IDENT "=" expresion ";"
              | "si" expresion "entonces" { sentencia }
                { "sino_si" expresion "entonces" { sentencia } }
                [ "sino" { sentencia } ] "fin_si"
              | "mientras" expresion "hacer" { sentencia } "fin_mientras"
              | llamada ";" ;

llamada     ::= PRIM "(" [ argumentos ] ")" ;

argumentos  ::= expresion { "," expresion } ;

expresion   ::= conjuncion { "o" conjuncion } ;

conjuncion  ::= relacional { "y" relacional } ;

relacional  ::= aritmetica [ ( "==" | "!=" | "<" | "<=" | ">" | ">=" ) aritmetica ] ;

aritmetica  ::= termino { ( "+" | "-" ) termino } ;

termino     ::= factor { ( "*" | "/" ) factor } ;

factor      ::= [ "-" | "no" ] ( NUMERO | CADENA | BOOLEANO | llamada | IDENT | "(" expresion ")" ) ;
```

`PRIM` es el conjunto de tokens de primitivas de la sección 4.2. `BOOLEANO` es `verdadero` o `falso`.

### 5.3 Precedencia y asociatividad

De menor a mayor precedencia:

1. `o` (izquierda a derecha)
2. `y` (izquierda a derecha)
3. `==`, `!=`, `<`, `<=`, `>`, `>=` (una sola comparación por expresión relacional)
4. `+`, `-` (izquierda a derecha)
5. `*`, `/` (izquierda a derecha)
6. unarios `-`, `no`
7. paréntesis y llamadas

Las comparaciones no se encadenan: `a < b < c` es un error sintáctico. Para agrupar se usan paréntesis.

---

## 6. Reglas semánticas

1. **Tipos:** existen tres tipos de valor: número (con unidad opcional), cadena y booleano. Las condiciones de `si` y `mientras` deben ser booleanas.
2. **Unidades:** no se pueden sumar, restar o comparar magnitudes de dimensiones incompatibles (`3m < 18%` es error semántico). Un número puro solo es compatible con otro número puro o con coordenadas puras.
3. **Declaración previa:** toda variable debe declararse con `definir` o `constante` antes de usarse. Una `constante` no puede reasignarse.
4. **Ámbito:** AVIOR usa un único ámbito de misión. No hay bloques con variables locales.
5. **Llamadas:** el número y tipo de argumentos debe coincidir con la firma de la primitiva. Las primitivas no se usan como valores.
6. **Terminación:** `finalizar_mision()` no detiene la ejecución del programa; cambia el estado que consulta `mision_activa()`. El programa debe aterrizar y desarmar antes de terminar.
7. **Seguridad en tiempo de ejecución:** el *runtime* verifica las precondiciones físicas antes de cada primitiva. Si una precondición falla, registra el evento y aplica la recuperación segura.

---

## 7. Correspondencia con los escenarios operativos

### 7.1 Escenario A — Evasión dinámica y batería crítica

`escenario_a.avior` implementa una patrulla dentro de `mientras mision_activa() hacer`:

1. En cada ciclo lee `leer_bateria()` y `distancia_obstaculo()`.
2. Si la batería cae por debajo de `18%`, aborta la ruta: registra el evento, elige entre aterrizaje inmediato (`< 8%`) o RTL, y llama a `finalizar_mision()`.
3. Si el obstáculo está a menos de `3.5m`, suspende el avance, asciende y ejecuta `evadir_obstaculo`.
4. Reevalúa el entorno; si el obstáculo persiste, activa RTL y finaliza. Si no, reanuda el avance.
5. Al salir del bucle, garantiza aterrizaje y desarme.

### 7.2 Escenario B — Entrega en entorno variable

`escenario_b.avior` implementa una misión de entrega:

1. Antes de armar, lee batería y despeje inicial; si no alcanzan los mínimos, cancela el despegue.
2. Despega, se desplaza al destino y verifica inclinación, proximidad, altitud y margen energético.
3. Repite la verificación hasta tres veces para distinguir una condición adversa transitoria de una persistente.
4. Si la condición es segura, libera la carga, registra el evento y continúa al siguiente punto de control.
5. Si la condición persiste, va al punto de espera y elige RTL o aterrizaje en zona segura según la energía restante.
6. En todos los caminos termina con los motores desarmados.

---

## 8. Cierre de diseño

AVIOR demuestra que un lenguaje de programación es un **producto arquitectónico**: su alfabeto, sus palabras clave, su gramática y sus restricciones semánticas existen para resolver un problema delimitado. La gramática de diez producciones es suficiente para expresar dos misiones ciberfísicas completas, mantiene el análisis estático sencillo y hace visibles las decisiones de seguridad que un operador necesita supervisar.
