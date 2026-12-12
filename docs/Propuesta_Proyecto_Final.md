# Proyecto final — Procesador Ad-hoc (Arquitectura de Computadoras)

**Equipo:** Valeria Cano · Juan Mancera López
**Versión:** 0.4 — incluye los acuerdos con Juan del 11 de diciembre y los ajustes que salieron al escribir y simular IF, ID y la unidad de riesgos (12 de diciembre de 2026)
**Entrega:** jueves 17 de diciembre de 2026
**Estado:** diseño acordado en lo general; los detalles que faltan confirmar están en `Supuestos_y_cambios.md` (supuestos S-xx, cambios C-xx, acuerdos A-xx).

**Qué cambió respecto a la v0.3:**
- El reporte es **individual** (lo confirmó el profesor), pero el material de base sirve para los dos: estructura, cartas ASM, antecedentes, traza y resultados (sección 7.1).
- Acuerdos con Juan: Horner con MUL es el programa de entrega; después, otros programas como extra; carga de valores por switches como extra; trabajo en GitHub (sección 3).
- Anticipación hacia la entrada de EX, no de EX hacia ID (C-01).
- `MUL` congela el cauce 1 ciclo siempre, no solo a la instrucción dependiente (C-08).
- 13 nemónicos, sin `SLL` (C-03); RAM de 64 palabras (C-07); burbuja = bit de validez (C-06).
- Programa de Horner reordenado para evitar detenciones evitables (C-09), con resultados de simulación (sección 5).
- Avance: IF, ID, banco de registros y unidad de riesgos ya escritos y simulados (sección 7).

---

## 0. Pendientes antes de congelar la propuesta

- [x] Indicaciones del profesor (audios del 9 de diciembre): sintetizadas en la sección 1.2.
- [x] Fecha de entrega: **jueves 17 de diciembre de 2026**.
- [x] Estructura del reporte confirmada (sección 1.3).
- [x] Reporte: **individual** (confirmado por el profesor).
- [x] Programa de entrega: Horner con MUL (acuerdo con Juan, A-01).
- [ ] Que Juan revise los supuestos y cambios marcados ⏳ en `Supuestos_y_cambios.md`, en especial la tabla de opcodes y la interfaz de EX (`rtl/LEEME.md`).

---

## 1. Qué pide el profesor

### 1.1 Asignación en Classroom (texto literal)

> Elabore un procesador Ad-hoc con todas las especificaciones pertinentes, características de diseño, y cartas ASM.
>
> Arquitecturas aceptables:
> * Multinúcleo (cualquiera)
> * RISC
> * CISC + Caché + AGU

Lectura práctica de la consigna, para que la entrega la cubra punto por punto:

| Lo que pide | Cómo lo cubrimos en esta propuesta |
|---|---|
| Procesador *ad-hoc* | Un conjunto de instrucciones propio, diseñado para los programas de demostración (sección 5), no una copia de un procesador comercial |
| Especificaciones pertinentes | Hoja de especificaciones: palabra, registros, formatos, ISA, modos de direccionamiento, mapa de memoria, E/S, etapas, riesgos, frecuencia y recursos (sección 4) |
| Características de diseño | Justificación de cada decisión (por qué 3 operandos, por qué R0 = 0, por qué el multiplicador segmentado, etc.) |
| Cartas ASM | Una carta por nemónico, por etapas, con la notación de Savage (sección 6) |
| Arquitectura aceptable | **RISC** (segmentado), partiendo de lo que ya funciona de la Práctica 7 |

### 1.2 Indicaciones dadas en clase (audios del 9 de diciembre)

**Audio 1 (11:31)** — síntesis de una transcripción automática con ruido; se marca con *(?)* lo que es interpretación.

1. **Hay que decir con claridad qué arquitectura es.** Un diagrama de bloques solo no basta: se debe declarar cuál de las aceptadas (multinúcleo, RISC, CISC + caché + AGU) se implementa y describirla.
2. **Mínimo 10 nemónicos** (10 o más instrucciones), cada uno con los modos de direccionamiento que correspondan a la arquitectura.
3. **Una carta ASM por nemónico, no una por modo de direccionamiento.** Ejemplo del profesor: en el 68HC11 una instrucción puede tener ~6 modos; no quiere 6 cartas por instrucción. Se elige **un** modo por nemónico: si la instrucción es implícita, ese; si tiene varios, el más complejo (extendido o indexado, "el más pesado"). Se pueden inventar modos propios.
4. **En un RISC los modos de direccionamiento importan menos**, porque opera a nivel de registros y el operando ya va codificado en la instrucción. Como hay pipeline, **las cartas ASM se presentan por etapa**: señales de *fetch*, señales de *decode*, señales de *execute* (y las de las etapas que se agreguen). **No** poner un registro de control enorme de muchos bits que nadie entiende.
5. **Ciclos por etapa:** cada quien define cuántos ciclos tienen *fetch*, *decode* y *execute*, y debe justificarlo. Ejemplo: si se mete un multiplicador de 5 etapas y todo *execute* dura 5 ciclos, una suma usaría 1 ciclo y desperdiciaría 4; eso hay que reflejarlo (o evitarlo). La multiplicación queda "diferida" en esos pasos.
6. **Pipeline contra CISC:** ya se vio que el pipeline es más eficiente que un CISC y que más etapas dan más velocidad, **pero** eso cambia al considerar los *stalls*, que obviamente se tienen que poner.
7. **Control de riesgos obligatorio:** el profesor va a preguntar dónde está el control para los **saltos** *(?, se transcribió "cascos")* y para las **dependencias cruzadas (de datos)**, resueltas con *stalls*.

**Consecuencias para este proyecto:**
- Cada instrucción cuesta una carta ASM → conviene un conjunto **compacto** (quedaron 13 nemónicos), no 24. Las pseudoinstrucciones no llevan carta.
- La carta ASM de cada nemónico se dibuja **como recorrido por las etapas IF → ID → EX → WB**, con las señales de control activas en cada etapa (como las filas de la Tabla 7.15 de Savage, pero en forma de carta y con nombres legibles).
- La latencia del multiplicador debe justificarse y su efecto (bloqueos) debe verse en las cartas y en el reporte.
- La unidad de riesgos (saltos + dependencias de datos con *stall*) deja de ser "mejora" y pasa a ser **requisito**.

**Audio 2 (11:35)** — misma advertencia: transcripción con ruido, *(?)* = interpretación.

8. **Estructura de la entrega:** el reporte tiene varias partes; la **tercera, "la importante", es el programa en ensamblador** junto con el **código traducido (máquina) que se carga en la FPGA** para probar que el procesador funciona. *(?) Hay una cuarta parte que no se entiende en el audio.* Todo va en el reporte; el programa puede ir como anexo.
9. **El programa debe hacer visibles los cambios.** Ejemplo del profesor: `LD` de una dirección de memoria al registro R4, luego un `INC` de R3 o una operación entre R4 y R3; se manda ese registro a los LEDs y se ve cómo cambia. Uno de los operandos puede venir de **los switches o botones**: al cambiarlos, el resultado cambia, porque "al final su computadora alguna cuenta tendrá que hacer".
10. **Video de evidencia:** debe mostrar que se ejecuta el programa y que lo que se ve es el resultado esperado. Hay que decir **qué datos se metieron a la memoria**, porque si no el profesor no puede verificarlo.
11. **Longitud del programa: entre 10 y 20 líneas de ensamblador.** No hace falta un programa enorme.
12. **Lo que se ejecuta en papel debe darse en la FPGA:** el profesor hará la traza a mano del programa y el resultado debe coincidir con lo que se ve en la tarjeta.
13. **Advertencia clave:** no vale programar en VHDL un circuito que haga la tarea directamente (una máquina de estados que "hace la cuenta"). Eso es un circuito digital, no un microprocesador. Debe ser un procesador que **ejecute el programa** cargado en su memoria.

**Consecuencias para este proyecto (audio 2):**
- El "menú de 4 programas" queda **fuera del alcance obligatorio**: el profesor pide un programa de 10–20 líneas. Se entrega **un programa principal** (sección 5).
- Hace falta un **modo de ejecución observable**: reloj paso a paso con un botón (o reloj lento) y los LEDs mostrando un registro o el puerto de salida.
- El reporte incluye: programa en ensamblador, su **código máquina** (el contenido de la ROM), los **datos iniciales de la RAM**, la **traza a mano** ciclo a ciclo/instrucción a instrucción y la comparación con el video.

### 1.3 Estructura del reporte (individual)

| Parte | Contenido | De dónde sale en esta propuesta |
|---|---|---|
| 1. Descripción de la arquitectura | Qué arquitectura es (RISC segmentado), diagrama de bloques, especificaciones y características de diseño | Secciones 4.1, 4.2, 4.4, 4.5, 4.6 |
| 2. 10+ nemónicos | Tabla de instrucciones, modo de direccionamiento de cada una y **su carta ASM por etapas** | Secciones 4.3 y 6 |
| 2.a Hazards | Riesgos de datos y de control, adelantamiento, *stalls* y vaciado; carta ASM de la unidad de riesgos | Secciones 4.7 y 6.2 |
| 3. Programa en ensamblador | Ensamblador, código máquina (ROM), datos iniciales de la RAM y traza a mano | Sección 5 |
| 4. Video de evidencia | Ejecución paso a paso en la DE0-Nano, comparable con la traza | Secciones 4.5 y 5 |

Fecha de entrega: **jueves 17 de diciembre de 2026**. El reporte es **individual**: cada quien redacta el suyo, pero a partir del diseño común y de material que los dos pueden usar (sección 7.1). El diseño, el código y la prueba en la tarjeta son de los dos.

---

## 2. De dónde partimos (lo que ya hicimos en el curso)

| Práctica | Qué construimos | Qué reutilizamos en el proyecto |
|---|---|---|
| P1 | Contador con divisor de reloj | `divider.vhd` |
| P2 | Carta ASM en VHDL + `sensa_boton` | Estilo de cartas ASM; antirrebote/detección de flanco para los botones |
| P3–P4 | Trayectoria de datos, memoria, secuenciador | Memoria y registros; idea del secuenciador para el control multiciclo |
| P5 | Componentes del microprocesador | — |
| P6 | Clon del 68HC11 (CISC de 8 bits, FSM opcode & paso, IRQ/XIRQ) | Comparativa de desempeño (CPI ≈ 7.7) |
| **P7** | **68HC11 segmentado (RISC de 4 etapas, Savage cap. 7)**: IF, ID, EX, WB; palabra de 32 bits; UPA de 16 bits con MUL; 85 MHz de Fmax | **Base directa del proyecto**: etapas, registros de acoplo, UPA, banderas, lógica de saltos |
| P8 | Procesador DSP / red neuronal; `fp_add`, `fp_mult`, `fp_div` | Opcional: unidad de punto flotante (sección 9) |

**Limitaciones conocidas de la P7 que el proyecto puede resolver** (y que son buen material de "características de diseño"):

1. Las dependencias entre instrucciones adyacentes se resolvían **insertando NOP a mano** (LDAB→MUL y MUL→STAA). No hay unidad de riesgos.
2. Un salto tomado cuesta **3 burbujas**.
3. Formato heredado del 68HC11: solo acumuladores A y B y operaciones de 2 operandos implícitos (Juan lo notó: "instrucciones que puedan llevar más argumentos").
4. MUL es combinacional de un ciclo: es la ruta más larga y limita la frecuencia.
5. Sin entradas en tiempo de ejecución: los switches solo eligen qué dirección se ve en los LEDs.

---

## 3. Sobre las ideas de Juan

| Idea | Opinión | Cómo entra en la propuesta |
|---|---|---|
| Extender el RISC | De acuerdo: es lo que más dominamos y ya funciona en la tarjeta | Base de todo |
| Formato con más argumentos | Muy buena: es lo que convierte la P7 en un procesador *ad-hoc* y no en un clon | Formato de 3 operandos (rd, rs1, rs2) con banco de 8 registros |
| Multiplicación tipo pipeline | Buena, y no hace falta alargar todo el cauce: el multiplicador usa 2 ciclos de EX y la unidad de riesgos congela el cauce solo durante el primero | Multiplicador de 2 ciclos (sección 4.6) |
| MIMD / SIMD | Coincido en que nos complicaría de más | Fuera del alcance; queda mencionado como trabajo futuro |
| Programa más completo que el bubble sort | De acuerdo en que debe ejercitar la ISA, pero el profesor pidió **10–20 líneas** | Un solo programa corto que usa 8 nemónicos y los 3 riesgos (sección 5) |
| Selector con switches al inicio | Buena idea, pero con el límite de 20 líneas no cabe un menú con varios programas | Los switches se usan como operando de entrada; el selector queda como extensión opcional |

**Acuerdos de la noche del 11 de diciembre (WhatsApp):**

| ID | Idea / acuerdo | Cómo entra |
|---|---|---|
| A-01 | **Horner con MUL** es el programa de entrega: el bubble sort no usaría el multiplicador, y con Horner sí se luce | Sección 5 |
| A-02 | Primero se termina el procesador con Horner; si funciona, Juan agrega otro programa (p. ej. bubble sort) como muestra de que el procesador se adapta a otros algoritmos | Solo cambia la ROM (`programa_pkg.vhd`); sección 5.4 |
| A-03 | Idea de Juan: un pequeño código que guarde en memoria valores de los switches, para dar desde la tarjeta los coeficientes y x | Extra, después de lo básico; sección 5.4 |
| A-04 | Trabajo en un repositorio de GitHub creado por Juan | Sección 7 |

---

## 4. Propuesta de arquitectura: **RISC-AC16** (nombre provisional)

### 4.1 Resumen de especificaciones

| Característica | Valor propuesto |
|---|---|
| Tipo | RISC segmentado de 4 etapas (IF, ID, EX, WB), heredado de Savage cap. 7 / P7 |
| Ancho de datos | 16 bits |
| Ancho de instrucción | 32 bits, longitud fija |
| Organización de memoria | Harvard: ROM de programa 256 × 32 y RAM de datos 64 × 16 (direccionamiento por palabra; C-07) |
| Registros visibles | R0–R7 de 16 bits (**R0 = 0 fijo**); R7 = dirección de retorno (enlace) por convención; PC de 8 bits; banderas N, Z, V, C |
| Formatos | R, I, M y B (sección 4.2) |
| Modos de direccionamiento | Registro, inmediato, base + desplazamiento, relativo al PC |
| Entrada/salida | Mapeada en memoria: switches (F0h) y LEDs (F2h) (sección 4.5) |
| Unidades de ejecución | UPA de 16 bits (de la P7) y multiplicador de 2 ciclos |
| Riesgos | Anticipación hacia la UPA + unidad de detección de riesgos (detención y vaciado) en hardware: **cero NOP manuales** |
| Reloj | 50 MHz de la DE0-Nano (Fmax de referencia de la P7: 85 MHz) |
| Tarjeta | Terasic DE0-Nano (Cyclone IV E, EP4CE22F17C6) |

### 4.2 Formatos de instrucción (32 bits)

```
        31      24 23  20 19  16 15  12 11                     0
  R  : | opcode   |  rd  | rs1  | rs2  |        000...0          |   ADD rd, rs1, rs2
  I  : | opcode   |  rd  | rs1  |         inmediato 16           |   ADDI rd, rs1, #k
  M  : | opcode   | rd/rs| base |        desplazamiento 16       |   LD rd, k(base) / ST rs, k(base)
  B  : | opcode   |  rd  | rs1  |   desplazamiento 16 (con signo)|   Bcc etiqueta / JAL rd / JR rs1
```

**Por qué así:**
- Se conserva la palabra de 32 bits y el campo de 16 bits de la P7, así que **IF casi no cambia** y el sumador de direcciones de ID se reutiliza.
- Los campos de registro están siempre en la misma posición: el banco de registros puede leerse en paralelo con la decodificación (idea clásica de RISC; ver Patterson y Hennessy, formato de instrucciones de RISC-V).
- R0 = 0 ahorra instrucciones: `MOV rd, rs` = `ADD rd, rs, R0`; `LDI rd, #k` = `ADDI rd, R0, #k`; `CMP rs1, rs2` = `SUB R0, rs1, rs2` (solo actualiza banderas).

### 4.3 Conjunto de instrucciones (13 nemónicos = 13 cartas ASM)

El profesor pide **10 o más** nemónicos y **una carta ASM por cada uno**, así que el conjunto se mantiene compacto: lo justo para que los programas de la sección 5 funcionen y para lucir cada formato y cada riesgo.

| # | Nemónico | Formato | Modo de direccionamiento | Operación | Banderas | Lo que lucen su carta ASM |
|---|---|---|---|---|---|---|
| 1 | `ADD rd, rs1, rs2` | R | Registro | rd ← rs1 + rs2 | N Z V C | Caso base: 1 ciclo de EX, adelantamiento |
| 2 | `SUB rd, rs1, rs2` | R | Registro | rd ← rs1 − rs2 | N Z V C | Igual que ADD; con rd = R0 sirve de `CMP` |
| 3 | `AND rd, rs1, rs2` | R | Registro | rd ← rs1 AND rs2 | N Z | Operación lógica (máscaras de switches) |
| 4 | `OR rd, rs1, rs2` | R | Registro | rd ← rs1 OR rs2 | N Z | Operación lógica |
| 5 | `ADDI rd, rs1, #k` | I | Inmediato | rd ← rs1 + k | N Z V C | Mux del inmediato; con rs1 = R0 es `LDI` |
| 6 | `MUL rd, rs1, rs2` | R | Registro | rd ← (rs1 × rs2)[15:0] | Z C | **EX de 2 ciclos** + congelación de 1 ciclo |
| 7 | `LD rd, k(base)` | M | Base + desplazamiento (indexado) | rd ← M[base + k] | — | Dirección efectiva en ID, lectura de RAM o puerto |
| 8 | `ST rs, k(base)` | M | Base + desplazamiento (indexado) | M[base + k] ← rs | — | Escritura en WB; riesgo ST→LD a la misma dirección |
| 9 | `BEQ etiqueta` | B | Relativo al PC | si Z = 1: PC ← PC + 1 + desp | — | Salto condicional: vaciado del cauce |
| 10 | `BNE etiqueta` | B | Relativo al PC | si Z = 0: PC ← PC + 1 + desp | — | Ídem, condición inversa |
| 11 | `BLT etiqueta` | B | Relativo al PC | si N ⊕ V = 1: salta | — | Comparación con signo (bubble sort, MCD) |
| 12 | `JAL rd, etiqueta` | B | Relativo al PC | rd ← PC + 1; PC ← PC + 1 + desp | — | Llamada a subrutina; con rd = R0 es salto incondicional |
| 13 | `JR rs` | B | Registro (indirecto) | PC ← rs | — | Regreso de subrutina; dependencia de datos con un salto |

Pseudoinstrucciones (no llevan carta ASM porque el hardware no las distingue): `LDI rd,#k` = `ADDI rd,R0,#k`; `MOV rd,rs` = `ADD rd,rs,R0`; `CMP a,b` = `SUB R0,a,b`; `BRA etiqueta` = `JAL R0,etiqueta`; `RET` = `JR R7`; `NOP` = `ADD R0,R0,R0`.

**Modos de direccionamiento de la arquitectura:** registro, inmediato, base + desplazamiento (indexado) y relativo al PC. Siguiendo la indicación del profesor, cada nemónico se documenta con **un solo modo** (en `LD`/`ST`, el indexado, que es el más complejo).

**Fuera por ahora:** `SLL` (la UPA de la P7 solo corre 1 bit; C-03). **Opcionales si sobra tiempo** (cada uno suma una carta): `SLL` con corrimiento de k bits, `XOR`, `BGE`.

**Códigos de operación** (agrupados por formato en el nibble alto; están en `isa_pkg.vhd`):

| Formato | Opcodes |
|---|---|
| R | `00h` ADD · `01h` SUB · `02h` AND · `03h` OR · `04h` MUL |
| I | `10h` ADDI |
| M | `20h` LD · `21h` ST |
| B | `30h` BEQ · `31h` BNE · `32h` BLT · `33h` JAL · `34h` JR |

### 4.4 Cauce (pipeline) y lo que cambia respecto a la P7

```
   IF                 ID                         EX                         WB
 ┌──────┐  IF/ID  ┌──────────────┐  ID/EX  ┌─────────────────┐  EX/WB  ┌──────────┐
 │ PC   │ ──────▶ │ decodificador│ ──────▶ │ UPA             │ ──────▶ │ escritura│
 │ ROM  │         │ banco R0–R7  │         │ MUL (2 etapas)  │         │ registro │
 │ +1   │         │ suma dir.    │         │                 │         │ / memoria│
 └──────┘         │ lectura RAM  │         │ banderas, saltos│         └──────────┘
    ▲             └──────────────┘         └─────────────────┘              │
    │      write-through WB→ID     anticipación EX/WB→UPA │                     │
    └──── salto (PC destino) ─────────────────────────┘                     │
          unidad de riesgos: bloquea IF/ID, inserta burbuja en ID/EX ◀──────┘
```

| Etapa | P7 | RISC-AC16 |
|---|---|---|
| IF | ROM de 32 palabras, PC+1, mux de salto | ROM de 256 palabras; entrada `retener`; bit de validez en IF/ID (C-06) |
| ID | Registros A, B, IX, IY, SP, AUX; decodificador del 68HC11 | Banco R0–R7 de 2 lecturas / 1 escritura; decodificador nuevo; RAM de dos puertos y E/S; ID/EX con burbuja |
| EX | UPA de la P7 con MUL combinacional | Misma UPA; muxes de anticipación a la entrada; MUL de 2 ciclos; condición BLT; campo `Destino` en EX/WB para `JAL` |
| WB | Escritura de registro y memoria | Igual, más el puerto de LEDs y la escritura del enlace en `JAL` |
| Riesgos | — (NOP a mano) | `unidad_riesgos.vhd`: detenciones y selectores de anticipación |

### 4.5 Mapa de memoria de datos y E/S

| Dirección | Uso |
|---|---|
| `0x00`–`0x3F` | RAM de datos, 64 palabras (con valores iniciales conocidos: `00h`–`03h` = coeficientes 1, 2, 3, 4) |
| `0xF0` | **Entrada:** switches SW[3:0] (lectura) |
| `0xF2` | **Salida:** LEDs [7:0] (escritura) |

**Modo de ejecución observable (para el video y la traza en papel):**
- **KEY0 = reset**, **KEY1 = paso**: cada pulsación da un pulso de reloj al procesador (antirrebote + flanco con el `sensa_boton` de la P2/P3). Así cada instrucción se puede seguir en el video contra la traza a mano.
- Alternativa con un switch: reloj lento (~1 Hz con `divider`) en vez de paso a paso. Se decide con Juan (sección 9).
- Los botones de la DE0-Nano son activos en bajo y solo hay dos, por eso no queda un botón "Enter": los operandos se leen directo de los switches.

### 4.6 Multiplicador de 2 ciclos ("multiplicación tipo pipeline")

- Multiplicador de 16 × 16 → 16 bits dividido en **2 pasos** con un registro intermedio: en EX1 se calculan los productos parciales `rs1 × rs2[7:0]` y `rs1[7:0] × rs2[15:8]`; en EX2 se suman.
- En EX1 se guardan los operandos **ya anticipados** (en EX2 la anticipación ya no está disponible).
- **Mientras el MUL está en EX1, la unidad de riesgos congela IF e ID un ciclo** y entra una burbuja a WB; en EX2 el producto pasa a EX/WB y la instrucción siguiente lo toma por anticipación (C-08).
- Por qué se congela siempre y no solo a la instrucción dependiente (como decía la v0.3): para que una instrucción independiente avanzara mientras el MUL termina, harían falta dos escrituras en EX/WB en el mismo ciclo (dos resultados terminando a la vez). Costo: 1 ciclo por cada `MUL`.
- Beneficio medible: se saca el multiplicador de la ruta crítica → se puede comparar Fmax contra la P7 en el reporte de Quartus.

**Ciclos por etapa (lo que el profesor pidió justificar):**

| Etapa | Ciclos | Justificación |
|---|---|---|
| IF | 1 | ROM síncrona de una palabra por ciclo |
| ID | 1 | Banco de registros, suma de dirección y lectura de RAM caben en un ciclo (así funcionó en la P7) |
| EX | 1 (ALU) / 2 (MUL) | **Latencia variable en vez de alargar todo EX:** si EX durara siempre 2 ciclos para acomodar al MUL, cada ADD desperdiciaría 1 ciclo (el ejemplo del profesor con un multiplicador de 5 etapas). Con latencia variable, solo el `MUL` paga su ciclo extra |
| WB | 1 | Escritura de registro o memoria |

Ejemplo con el programa de Horner: cada vuelta del ciclo tarda **11 ciclos** (7 instrucciones + 1 del MUL + 3 del salto). Con un EX fijo de 2 ciclos tardaría 17 (7 × 2 + 3).

### 4.7 Riesgos (*hazards*) y cómo se resuelven

| Riesgo | Ejemplo | Solución en hardware | Costo |
|---|---|---|---|
| Datos, a distancia 1 | `ADD R1,…` seguido de `SUB R2,R1,…` | Anticipación de EX/WB a la entrada de la UPA (Savage secc. 7.5.3) | 0 ciclos |
| Datos, a distancia 2 | Escritura en WB y lectura en ID en el mismo ciclo | *Write-through* del banco (ya existía en la P7) | 0 ciclos |
| `MUL` | Cualquier `MUL` | Congelación de IF e ID durante EX1 | 1 ciclo |
| Base de `LD`/`ST` recién calculada | `ADDI R3,…` seguido de `LD R5, 0(R3)` | La dirección se calcula en ID y la anticipación llega a EX: detención | 1 ciclo |
| `LD` justo después de `ST` | `ST R2, 0(R1)` seguido de `LD R3, 0(R1)` | Detención; RAM de dos puertos con *write-through* | 1 ciclo |
| Control (salto tomado) | `BNE`, `BEQ`, `BLT`, `JAL`, `JR` | Predicción "no tomado" + vaciado de IF/ID, ID/EX y EX/WB | 3 ciclos |

Con esto, los programas **no necesitan NOP manuales**, que es justo lo que en la P7 se resolvía a mano.

---

## 5. Programa de prueba (10–20 líneas, como pide el profesor)

**Idea:** evaluar un polinomio con el método de Horner, `y = ((c0·x + c1)·x + c2)·x + c3`, donde **x viene de los switches** y los **coeficientes están en la RAM** con valores conocidos. Cada vuelta del ciclo manda `y` a los LEDs, así que en el video se ve el resultado ir cambiando; al mover los switches cambia el resultado final (lo que pidió el profesor: "su computadora alguna cuenta tendrá que hacer").

### 5.1 El método de Horner

Un polinomio de grado 3 escrito de la forma usual,

```
p(x) = c0·x³ + c1·x² + c2·x + c3
```

se puede reescribir sacando x como factor común una y otra vez:

```
p(x) = ((c0·x + c1)·x + c2)·x + c3
```

Las dos formas dan el mismo valor, pero la segunda (la **regla de Horner**) se evalúa de adentro hacia afuera repitiendo **siempre el mismo paso**:

```
y ← c0
repetir para i = 1, 2, 3:
    y ← y·x + c[i]
```

**Por qué conviene para este proyecto:**

| | Forma usual | Horner |
|---|---|---|
| Multiplicaciones (grado 3) | 5 (x², x³ y tres por coeficiente) | 3 |
| Sumas | 3 | 3 |
| Variables intermedias | x², x³ y los productos | solo el acumulador `y` |
| Estructura | cálculo distinto por término | **un ciclo con el mismo cuerpo** |

En general, Horner evalúa un polinomio de grado n con **n multiplicaciones y n sumas**. Para nuestro procesador esto se traduce en:
- **Un ciclo corto** (`MUL` + `ADD` + avanzar el índice + contar + saltar): el programa cabe en 15 líneas.
- **Un acumulador** (`R4`) y un **puntero** (`R3`) que recorre los coeficientes en memoria: ejercita `LD` con base + desplazamiento.
- **El resultado parcial cambia en cada vuelta**, así que mandarlo a los LEDs hace visible la ejecución, como pidió el profesor.
- El `ADD` va justo después del `MUL` y depende de él: provoca a propósito el *stall* del multiplicador segmentado. El `BNE` del final provoca el vaciado por salto tomado.
- Cambiar los coeficientes en memoria cambia el polinomio **sin tocar el programa**, lo que deja claro que el resultado sale de ejecutar instrucciones y no de un circuito fijo.

**Ejemplo a mano con x = 2 y coeficientes 1, 2, 3, 4:**
- Forma usual: 1·8 + 2·4 + 3·2 + 4 = 26.
- Horner: y = 1 → 1·2 + 2 = **4** → 4·2 + 3 = **11** → 11·2 + 4 = **26**. Esos tres valores son los que aparecen en los LEDs.

### 5.2 Programa en ensamblador

**Datos iniciales de la RAM** (se declaran en el reporte): `M[0x00..0x03] = c0..c3 = 1, 2, 3, 4`.

```
 0        ADDI R1, R0, #F0h    ; R1 ← base de E/S
 1 INI:   ADDI R6, R0, #0Fh    ; máscara
 2        LD   R2, 0(R1)       ; x ← switches
 3        AND  R2, R2, R6      ; x ← SW[3:0]       (R2 llega por anticipación)
 4        ADDI R3, R0, #0      ; i ← 0
 5        LD   R4, 0(R0)       ; y ← c0
 6        ADDI R6, R0, #3      ; contador ← 3
 7 LAZO:  LD   R5, 1(R3)       ; R5 ← c[i+1]
 8        ADDI R3, R3, #1      ; i ← i + 1
 9        MUL  R4, R4, R2      ; y ← y · x         (congela 1 ciclo)
10        ADD  R4, R4, R5      ; y ← y + c[i]      (producto por anticipación)
11        ST   R4, 2(R1)       ; LEDs ← y          (se ve cada paso)
12        ADDI R6, R6, #-1     ; contador − 1, actualiza Z
13        BNE  LAZO            ; salto tomado: vaciado del cauce
14        JAL  R0, INI         ; = BRA INI: vuelve a leer los switches
```

**Por qué este orden (C-09):** cada `LD` usa una base que **no** calculó la instrucción inmediata anterior, así que no hay detenciones evitables: la máscara (línea 1) separa `ADDI R1` del `LD`; `c0` se lee con base R0; y en el ciclo se lee `c[i+1]` con `1(R3)` **antes** de incrementar R3.

**Traza esperada (la que el profesor hará en papel):**

| x (SW) | LEDs tras 1.ª vuelta | 2.ª vuelta | 3.ª vuelta (resultado) |
|---|---|---|---|
| 2 | 4 | 11 | 26 (`0001 1010`) |
| 3 | 5 | 18 | 58 (`0011 1010`) |

Los LEDs muestran el byte bajo de `y`; para x ≤ 5 el resultado completo cabe en 8 bits.

**Traza por registros con x = 2** (lo que el profesor seguiría en papel; R1 = `0xF0`, R2 = x = 2 desde la línea 3):

| Momento | R3 (i) | R5 (c[i]) | R4 (y) | R6 (contador) | LEDs | `BNE` |
|---|---|---|---|---|---|---|
| Antes del ciclo (línea 6) | 0 | — | 1 | 3 | — | — |
| Fin de la vuelta 1 | 1 | 2 | 1·2 + 2 = 4 | 2 | 4 | salta |
| Fin de la vuelta 2 | 2 | 3 | 4·2 + 3 = 11 | 1 | 11 | salta |
| Fin de la vuelta 3 | 3 | 4 | 11·2 + 4 = 26 | 0 (Z = 1) | 26 | no salta → `JAL R0, INI` |

**Resultados de simulación** (IF, ID y unidad de riesgos con una EX de referencia): con x = 2 los LEDs cambian a 4, 11 y 26 en los ciclos 16, 27 y 38; cada vuelta tarda 11 ciclos. También coinciden x = 0, 1, 3, 5 y 15 (con x = 15 los LEDs muestran el byte bajo: 17, 2, 34).

**Qué ejercita:** 8 de los 13 nemónicos (`ADDI`, `LD`, `AND`, `MUL`, `ADD`, `ST`, `BNE`, `JAL`), los tres riesgos que el profesor va a buscar (dependencia de datos con anticipación, congelación por el MUL, salto tomado con vaciado), E/S de entrada y salida, y datos precargados en memoria. Si queremos que aparezcan más nemónicos (`SUB`, `BLT`), se pueden agregar 2–3 líneas sin pasar de 20 (p. ej., comparar `y` contra un umbral y encender un LED).

**Qué va en el reporte sobre el programa:**
1. El ensamblador (arriba) y su **código máquina** en hexadecimal (el contenido de la ROM), en una tabla o en un anexo.
2. Los datos iniciales de la RAM.
3. La **traza a mano** instrucción por instrucción (registros y LEDs) para al menos un valor de x.
4. El video ejecutando paso a paso (KEY1) con el mismo x, para que se compare contra la traza.

**Código máquina:** ya está en `programa_pkg.vhd`, escrito con las funciones `asm_R`, `asm_I`, `asm_M` y `asm_B` de `isa_pkg.vhd` (como `mk16`/`mk8` en la P7).

**Métrica para el reporte:** ciclos del programa con *stalls* y vaciados (CPI real), comparados con el caso de un EX fijo de 2 ciclos y con la P6 (CISC, CPI ≈ 7.7).

### 5.4 Extras acordados (después de que funcione lo básico)

**Otros programas (A-02).** Como el procesador ejecuta lo que haya en la ROM, agregar otro algoritmo (p. ej. bubble sort, que usa `LD`, `ST`, `SUB`/`BLT` y ciclos anidados) solo requiere escribir otra constante en `programa_pkg.vhd` y elegirla con el parámetro `PROG` de `etapa_if`. Sirve para mostrar que el diseño no está hecho a la medida de Horner.

**Cargar coeficientes y x desde los switches (A-03, idea de Juan).** Un pequeño código al inicio que lea los switches y guarde cada valor en la RAM (`c0..c3` y x), para cambiar el polinomio desde la tarjeta. Restricciones de la DE0-Nano (4 switches, 2 botones) y una forma de resolverlas:
- Hoy KEY0 = reset y KEY1 = reloj paso a paso: no queda un botón para "capturar" cada valor. Como en la P6, el reset puede pasar a **SW3** y **KEY0** quedar como "Enter", leído en un puerto de entrada nuevo (p. ej. `F1h`, con antirrebote y flanco de `sensa_boton`).
- Los valores serían de **3 bits** (SW2..SW0, 0–7).
- Mientras el programa espera el Enter, el paso a paso obligaría a apretar KEY1 muchas veces: conviene un **reloj lento automático** (o un switch que elija entre paso a paso y lento).
- Agrega unas 6–7 líneas (el programa quedaría en ~21–22, cerca del límite de 10–20 que pidió el profesor). Una opción es dejar Horner como programa de entrega y la carga por switches como segundo programa.

> **Lo que el profesor dijo que NO hagamos:** que la "cuenta" la haga un circuito en VHDL. La evaluación del polinomio debe salir **solo** de ejecutar estas instrucciones desde la ROM; el hardware no sabe nada de polinomios.

---

## 6. Cartas ASM que se entregarían

### 6.1 Una carta por nemónico (requisito del profesor): 13 cartas

Notación de Savage (secc. 2.2, pp. 23–24; la misma de las diapositivas de la Clase 02): cada estado es un rectángulo con su nombre en un círculo (IF, ID, EX, WB; EX1 y EX2 para `MUL`) y adentro solo las señales que se activan; las decisiones son rombos y las salidas condicionales, óvalos. Las señales tienen los mismos nombres que el VHDL (`EscReg`, `SelOp=SUMA`, `RetenerIF`, `BurbujaID`, `Ant`, `Branch`…). Esquema general:

```
 [IF]   PC → ROM;  IR ← ROM[PC];  PC ← PC + 1
   │
 [ID]   decodifica opcode;  leer rs1, rs2;  (k / dirección efectiva)
   │    ◇ ¿dependencia con la instrucción en EX?  → sí: adelantar  /  ◇ ¿depende de un MUL?  → sí: stall
   │
 [EX]   ALU ← suma | resta | ... ;  actualizar N Z V C
   │    ◇ (saltos) ¿condición verdadera? → sí: PC ← destino, vaciar IF/ID e ID/EX
   │
 [WB]   rd ← resultado   |   M[dir] ← rs   |   nada
```

- Las cartas de `ADD`, `SUB`, `AND`, `OR`, `ADDI` comparten forma: una se dibuja con detalle y las demás cambian la señal de la ALU (como en Savage, que agrupa instrucciones con las mismas señales). Aun así se entrega una por nemónico.
- La de `MUL` muestra el estado EX en 2 ciclos (`EX1: productos parciales`, `EX2: suma`) y la congelación del cauce durante EX1.
- Las de `BEQ`/`BNE`/`BLT`/`JAL`/`JR` muestran el bloque de decisión de la condición y el vaciado.
- Se dibujan en TikZ (como el diagrama de segmentación del reporte de la P7) para que queden uniformes.

### 6.2 Cartas de las unidades de control (complementarias)

1. **Unidad de detección de riesgos:** decide en cada ciclo entre `avanzar`, `retener` (MUL en EX1), `detener con burbuja` (base de LD/ST recién calculada, ST→LD) o `vaciar` (salto tomado). Responde directamente a la pregunta del profesor de "dónde está el control de saltos y dependencias".
2. **Detección de pulsación (`sensa_boton`):** `ESPERA → PRESIONADO → LIBERADO`, reutilizada de la P2.

Además, un **diagrama de flujo de software** por programa de demostración (no es carta ASM, pero ayuda a explicar los programas).

---

## 7. Plan de acción y reparto

Mantiene el reparto que nos funcionó en la P7: Valeria en IF/ID y riesgos; Juan en EX, E/S e integración. La tarjeta la tiene Valeria.

| Fase | Fechas | Valeria | Juan | Estado |
|---|---|---|---|---|
| F0 — Acuerdo | vie 11 – sáb 12 dic | Propuesta, supuestos y cambios | Revisar; acuerdos A-01..A-04 | ✅ en lo general; falta que Juan confirme los ⏳ |
| F1 — Etapas | sáb 12 – dom 13 dic | `isa_pkg`, banco de registros, IF, ID, unidad de riesgos | EX (UPA, MUL de 2 ciclos, BLT, anticipación, `Destino`) | Valeria: ✅ escrito y simulado con una EX de referencia. Juan: pendiente |
| F2 — Integración | lun 14 dic | Traza a mano ciclo por ciclo del programa | Integración en Quartus + top con reloj paso a paso, switches y LEDs | Pendiente |
| F3 — Prueba | mar 15 dic | Pruebas en la DE0-Nano y video paso a paso (mismo x que la traza) | Depuración de lo que falle en la tarjeta | Pendiente |
| F4 — Material para los reportes | en paralelo; cierre mié 16 dic | Cartas ASM de memoria y saltos (`LD`, `ST`, `BEQ`, `BNE`, `BLT`, `JAL`, `JR`) + carta de la unidad de riesgos; traza; antecedentes de riesgos | Cartas ASM de UPA y MUL (`ADD`, `SUB`, `AND`, `OR`, `ADDI`, `MUL`); tabla de señales de EX | Valeria: plantilla y 4 cartas listas (`ADD`, `MUL`, `LD`, `BNE`) |
| Extras | si sobra tiempo | — | Otro programa (A-02); carga por switches (A-03) | Opcional |

El miércoles 16 queda como colchón: si algo se atrasa se aplican los recortes de la sección 8 en vez de mover la entrega.

### 7.1 Material común para los reportes (individuales)

Cada quien redacta su reporte, pero esto se puede compartir para no hacerlo dos veces:

| Material | Para qué parte del reporte | Dónde está / estado |
|---|---|---|
| Estructura del reporte (sección 1.3) | Todas | Esta propuesta |
| Especificaciones, formatos, mapa de memoria, ciclos por etapa | Parte 1 | Secciones 4.1–4.6 |
| Tabla de nemónicos y opcodes | Parte 2 | Sección 4.3 e `isa_pkg.vhd` |
| Cartas ASM (notación de Savage, una por nemónico) y tabla de señales | Parte 2 | `CartasASM\` (plantilla + `cartas\*.tex`, una por archivo); reparto en F4 |
| Casos de riesgo y su costo; antecedentes con citas verificadas (Savage secc. 7.4–7.6; Patterson y Hennessy secc. 4.5, 4.7, 4.8) | Parte 2.a | Sección 4.7 |
| Programa, código máquina, datos de la RAM, traza a mano y resultados de simulación | Parte 3 | Sección 5 y `programa_pkg.vhd` |
| Video de la prueba en la tarjeta | Parte 4 | Pendiente (F3) |

**Cómo colaborar sin pisarnos:**
- Repositorio de GitHub de Juan (A-04). En `rtl/LEEME.md` está qué hace cada archivo y **qué tiene que cumplir la EX para conectarse**; `rtl/sim/ex_referencia.vhd` es un modelo de EX solo para simular, que sirve de guía.
- El archivo **`isa_pkg.vhd`** (opcodes, formatos, palabra de control y registros de acoplo) es el contrato: se cambia solo de común acuerdo, anotándolo en `Supuestos_y_cambios.md`.
- Cada quien edita sus propios `.vhd`; un solo dueño del `.bdf` o top de integración (Juan, como en la P7).
- Compilar en Quartus **fuera de la carpeta sincronizada con Drive** (en la P7–P8 fallaba la escritura dentro de `master-files`).

---

## 8. Recortes si el tiempo aprieta (en este orden)

1. Quitar `OR`, `BLT` y `JR` → 10 nemónicos (el mínimo), si no se usan en el programa.
2. Reloj lento en vez de paso a paso, si el antirrebote da problemas.
3. Dejar los saltos con vaciado simple (sin optimizar).

**Mínimo que no se recorta:** declaración clara de la arquitectura (RISC segmentado), ≥ 10 nemónicos con su carta ASM por etapas, multiplicador de 2 ciclos con su justificación, unidad de riesgos con *stalls* (saltos y dependencias de datos), E/S mapeada en memoria y un programa de 10–20 líneas con traza en papel que coincida con el video.

---

## 9. Decisiones

**Ya decididas:** formato de 3 operandos con R0–R7; multiplicador de 2 ciclos dentro de EX (no un cauce de 5 etapas); 13 nemónicos; programa de Horner (A-01); cartas con la notación de Savage; reporte individual.

**Abiertas (detalle en `Supuestos_y_cambios.md`, sección 4):**
1. Que Juan confirme el reparto de las cartas ASM (F4) y la tabla de opcodes y la interfaz de EX (anticipación a la entrada de la UPA, campo `Destino` para `JAL`, MUL que guarda los operandos en EX1).
2. Ejecución en el video: ¿paso a paso con KEY1 (más fácil de comparar con la traza) o reloj lento? Si se hace la carga por switches (A-03), conviene el reloj lento o un switch que elija.
3. Posible ajuste de codificación: mover el opcode a `[23:16]`, la posición de Savage y de la P7 (no adoptado por ahora).
4. Opcional, si sobra tiempo: unidad de punto flotante reutilizando `fp_add`/`fp_mult` de la P8.
5. Nombre del procesador.

---

## Referencias de trabajo

- E. Savage (2004), *Diseño de Microprocesadores*, cap. 7 (procesador segmentado; base de la P7).
- D. A. Patterson y J. L. Hennessy (2017), *Computer Organization and Design, RISC-V Edition*, cap. 2 (formatos de instrucción) y cap. 4 (riesgos, adelantamiento, bloqueos).
- E. Savage (2004), secc. 2.2, pp. 23–24 (notación de las cartas ASM) y secc. 7.4–7.6 (riesgos, detenciones, anticipación y saltos).
- Diapositivas del curso: Clase 02 (máquinas de estados), Clase 04 (secuenciador), Clase 07 (pipeline).
- Terasic, *DE0-Nano User Manual* (pines de switches, botones y LEDs).
