# Supuestos y control de cambios — Proyecto final RISC-AC16

_Para compartir con Juan. Lo marcado **Supuesto** se usa para avanzar mientras él lo revisa; si algo no le convence, se cambia aquí y se anota en el control de cambios._

**Estado:** ⏳ Supuesto (en uso, falta que Juan lo revise) · ✅ Confirmado por los dos · ✏️ Cambió (ver C-xx)

Última actualización: 12 de diciembre de 2026, mañana (acuerdos por WhatsApp de la noche del 11).

---

## 1. Supuestos de diseño

### Arquitectura general

| ID | Supuesto | Estado | Afecta a |
|---|---|---|---|
| S-01 | RISC segmentado de 4 etapas (IF, ID, EX, WB), heredado de la P7 | ⏳ | Todo |
| S-02 | Datos de 16 bits; instrucción de 32 bits de longitud fija | ⏳ | Todo |
| S-03 | Harvard: ROM 256 × 32 (PC de 8 bits) y RAM **64 × 16** (dirección de 8 bits; se decodifican 6) | ✏️ C-07 | IF, ID |
| S-04 | Registros R0–R7 de 16 bits, **R0 siempre vale 0**; banderas N, Z, V, C en EX (como el CCR de la P7) | ⏳ | ID, EX |
| S-05 | **13 nemónicos** (el mínimo es 10): ADD, SUB, AND, OR, ADDI, MUL, LD, ST, BEQ, BNE, BLT, JAL, JR | ⏳ | Decodificador, cartas ASM |
| S-06 | `SLL` queda fuera (la UPA de la P7 solo corre 1 bit). Si falta tiempo, `OR` es la primera en salir (el programa no la usa) | ⏳ | Decodificador |
| S-07 | E/S mapeada en memoria: lectura de `F0h` = switches SW[3:0]; escritura en `F2h` = LEDs[7:0]. Quedó dentro del módulo de memoria de ID (`etapa_id`), porque ahí está la RAM | ⏳ | ID (lectura), WB (escritura) |
| S-08 | Reloj del procesador: **paso a paso con KEY1** (antirrebote + flanco, `sensa_boton`); KEY0 = reset | ⏳ | Top / Quartus |

### Formato de instrucción (32 bits)

| ID | Supuesto | Estado |
|---|---|---|
| S-10 | Campos fijos: `[31:24]` opcode · `[23:20]` rd (o rs del dato en `ST`) · `[19:16]` rs1 / base · `[15:12]` rs2 · `[15:0]` inmediato / desplazamiento | ⏳ |
| S-11 | Inmediatos y desplazamientos de 16 bits **con signo** (para `ADDI R6, R6, #-1`) | ⏳ |
| S-12 | Saltos relativos en palabras: destino = (PC de la instrucción + 1) + desplazamiento, como en la P7 | ⏳ |
| S-13 | Las burbujas son **un bit de validez** en IF/ID y la palabra `CTRL_NOP` en ID/EX, no la instrucción en ceros (`0x00000000` es `ADD R0,R0,R0`, que sí cambia banderas) | ✏️ C-06 |

### Códigos de operación (propuesta)

Agrupados por formato en el nibble alto, para simplificar el decodificador:

| Opcode | Nemónico | Formato | Operación | Banderas |
|---|---|---|---|---|
| `00h` | ADD rd, rs1, rs2 | R | rd ← rs1 + rs2 | N Z V C |
| `01h` | SUB rd, rs1, rs2 | R | rd ← rs1 − rs2 | N Z V C |
| `02h` | AND rd, rs1, rs2 | R | rd ← rs1 AND rs2 | N Z (V ← 0) |
| `03h` | OR rd, rs1, rs2 | R | rd ← rs1 OR rs2 | N Z (V ← 0) |
| `04h` | MUL rd, rs1, rs2 | R | rd ← (rs1 × rs2)[15:0] | Z C |
| `10h` | ADDI rd, rs1, #k | I | rd ← rs1 + k | N Z V C |
| `20h` | LD rd, k(base) | M | rd ← M[base + k] | — |
| `21h` | ST rs, k(base) | M | M[base + k] ← rs | — |
| `30h` | BEQ desp | B | si Z = 1: salta | — |
| `31h` | BNE desp | B | si Z = 0: salta | — |
| `32h` | BLT desp | B | si N ⊕ V = 1: salta | — |
| `33h` | JAL rd, desp | B | rd ← PC + 1; salta | — |
| `34h` | JR rs1 | B | PC ← rs1 | — |

Estado de la tabla: ⏳ **es la que más urge confirmar con Juan.**

### Riesgos (hazards) y cauce

| ID | Supuesto | Costo | Estado |
|---|---|---|---|
| S-20 | Anticipación **hacia las entradas de la UPA (EX) desde EX/WB** (Savage secc. 7.5.3, p. 239) | 0 ciclos | ✏️ C-01 |
| S-21 | *Write-through* en el banco de registros: lo que WB escribe, ID lo lee en el mismo ciclo (como en la P7) | 0 ciclos | ⏳ |
| S-22 | `MUL` ocupa EX dos ciclos; durante EX1 se congelan IF e ID (**siempre**, haya o no dependencia) y la instrucción siguiente toma el producto por anticipación | 1 ciclo por MUL | ✏️ C-08 |
| S-23 | Si `LD`/`ST` usa como base un registro que escribe la instrucción anterior → 1 detención (la dirección se calcula en ID; la anticipación llega a EX) | 1 ciclo | ⏳ |
| S-24 | RAM de **dos puertos**: lectura en ID, escritura en WB, con *write-through* si coinciden las direcciones. Así no hay conflicto estructural (en la P7 la escritura de WB le quitaba el puerto a la lectura de ID) | 0 ciclos | ⏳ |
| S-25 | `LD` justo después de `ST` → 1 detención (comparación conservadora, sin mirar la dirección) | 1 ciclo | ⏳ |
| S-26 | Saltos: se resuelven en EX y se registran en EX/WB, como en la P7; salto tomado = vaciar IF/ID, ID/EX y EX/WB | 3 ciclos | ⏳ |
| S-27 | `JAL` necesita dos resultados (enlace para rd y destino para el PC): **EX/WB lleva un campo nuevo `Destino`** para el PC; `DatoW` queda solo para el dato de registro/memoria | — | ⏳ **toca la EX de Juan** |
| S-28 | Una sola **unidad de riesgos** (módulo aparte) genera `Detener`, `Burbuja`, `Vaciar` y los selectores de anticipación; la EX solo agrega los multiplexores de entrada de la UPA | — | ⏳ **toca la EX de Juan** |

### Reparto (de la propuesta)

| ID | Supuesto | Estado |
|---|---|---|
| S-30 | Valeria: `isa_pkg`, banco de registros, IF, ID, unidad de riesgos, traza a mano, tarjeta y video, partes 1 y 3 del reporte, cartas de memoria y saltos | ⏳ |
| S-31 | Juan: EX (UPA, MUL de 2 etapas, BLT, muxes de anticipación, campo `Destino`), puertos de E/S, integración en Quartus, código máquina en la ROM, parte 2.a, cartas de UPA y MUL | ⏳ |

---

## 2. Control de cambios respecto a la propuesta (v0.3)

| ID | Fecha | Cambio | Motivo | Estado |
|---|---|---|---|---|
| C-01 | 11-dic | La anticipación va **a la entrada de EX**, no de EX hacia ID | Es el esquema de Savage (secc. 7.5.3, p. 239) y de Patterson y Hennessy (secc. 4.7); de EX a ID haría una ruta combinacional larga y bajaría el Fmax. Costo: base de LD/ST calculada justo antes → 1 detención (S-23) | ⏳ |
| C-02 | 11-dic | Cartas ASM con la **notación de Savage** (secc. 2.2): nombre en círculo, solo señales en el estado, óvalos para salidas condicionales, sin bloques punteados | Es la notación del curso (también la de las diapositivas de la Clase 02) | ✅ (Valeria) |
| C-03 | 11-dic | Se empieza con 13 nemónicos, sin `SLL` (la propuesta sugería 12 con `SLL`) | Menos cartas ASM con la entrega el 17; la UPA de la P7 solo corre 1 bit | ⏳ |
| C-04 | 11-dic | RAM de dos puertos (S-24) y detención `ST`→`LD` (S-25) | Se encontró al revisar la P7: con un solo puerto, la escritura de WB y la lectura de ID chocan | ⏳ |
| C-05 | 11-dic | Campo `Destino` en EX/WB para saltos (S-27) y unidad de riesgos como módulo aparte (S-28) | `JAL` necesita escribir el enlace y saltar a la vez; separar la unidad de riesgos deja la EX casi igual | ⏳ |

---

| C-06 | 11-dic | Burbuja = bit de validez en IF/ID (S-13) | `0x00000000` decodificado como `ADD R0,R0,R0` alteraría las banderas al vaciar el cauce | ⏳ |
| C-07 | 11-dic | RAM de 64 × 16 en vez de 256 × 16 (S-03) | La lectura en ID es combinacional (como en la P7), así que Quartus la arma con registros, no con bloques M9K; 64 palabras alcanzan de sobra y caben | ⏳ |
| C-08 | 11-dic | `MUL` congela el cauce un ciclo siempre (S-22), en vez de detener solo a la instrucción dependiente | Para que una instrucción independiente avanzara mientras el MUL termina, harían falta dos escrituras en EX/WB en el mismo ciclo. La propuesta y el mensaje a Juan decían "solo se detiene la que use el resultado": **corregir eso** | ⏳ |
| C-09 | 11-dic | Programa de Horner reordenado (mismo resultado, mismas 15 líneas): máscara antes del primer `LD`, `c0` con base R0 y `LD R5, 1(R3)` antes de `ADDI R3` | Con el orden anterior, tres `LD` usaban una base calculada por la instrucción anterior → 3 detenciones evitables (S-23). Está en `programa_pkg.vhd` y en el reporte | ⏳ |

> Si se adopta mover el opcode a `[23:16]` como en Savage (idea comentada, **no adoptada por ahora**), sería C-10.

## 3. Acuerdos con Juan (WhatsApp, noche del 11 de diciembre)

| ID | Acuerdo | Estado |
|---|---|---|
| A-01 | El programa de la entrega es **Horner con MUL** (el bubble sort no usaría el multiplicador) | ✅ |
| A-02 | Primero se termina el procesador con Horner; si funciona, Juan puede agregar otro programa (p. ej. bubble sort) como muestra de que se adapta a otros algoritmos. Solo cambia la ROM | ✅ |
| A-03 | Idea de Juan: un pequeño código que guarde valores de los switches en memoria, para dar desde la tarjeta los coeficientes y x. A Valeria le gustó | ⏳ extra, después de que funcione lo básico (ver nota abajo) |
| A-04 | Se trabaja en un repositorio de GitHub creado por Juan | ✅ |
| A-05 | Cada quien prueba en su tarjeta: Juan en la suya (MAX 10 `10M50DAF484C7G`, con display), con el proyecto de Quartus del repositorio; Valeria en la DE0-Nano (`EP4CE22F17C6`), con su propio proyecto de Quartus y su asignación de pines. Los `.vhd` de `rtl/` son los mismos | ✅ |

**Nota sobre A-03 (restricciones de la tarjeta):** la DE0-Nano tiene 4 switches y 2 botones. Hoy KEY0 = reset y KEY1 = reloj paso a paso, así que no queda un botón libre para "capturar" cada valor. Una forma de hacerlo, como en la P6: reset con SW3, **KEY0 como "Enter"** (puerto de entrada mapeado, p. ej. `F1h`) y valores de 3 bits con SW2..SW0. Además, mientras el programa espera la pulsación, el reloj paso a paso obligaría a apretar KEY1 muchas veces; conviene un reloj lento automático (o un switch que elija entre paso a paso y lento). Agrega unas 6–7 líneas al programa (quedaría en ~21–22, cerca del límite de 10–20 que dijo el profesor).

## 4. Preguntas para Juan

1. ¿Te late la tabla de opcodes? Es lo único que necesito fijo para el decodificador.
2. ¿Ok con mover la anticipación a la entrada de EX (C-01) y que los selectores vengan de la unidad de riesgos (S-28)?
3. ¿Ok con el campo `Destino` en EX/WB para `JAL` (S-27)? Si se complica, `JAL` se queda sin enlace y `JR` sale de la lista.
4. ¿Cómo prefieres el MUL de 2 ciclos por dentro: dos productos parciales (como `rtl/sim/ex_referencia.vhd`) o el multiplicador embebido con un registro a la salida? Lo importante es que en EX1 guarde los operandos ya anticipados (ver `rtl/LEEME.md`).
5. Ya hay IF, ID, banco de registros y unidad de riesgos escritos y simulados con una EX de referencia (`rtl/sim/ex_referencia.vhd`). ¿Te sirve como guía para tu EX o prefieres adaptar la de la P7?
