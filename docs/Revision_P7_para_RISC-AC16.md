# Revisión del código de la P7: qué se reutiliza para el proyecto final

_11 de diciembre de 2026. Basada en el proyecto final de la P7 (`Practicas\Practica7\Pract7\`). Las decisiones de diseño se toman con Juan; aquí solo se señala qué sirve, qué cambia y qué hay que discutir._

## Resumen

| Módulo de la P7 | Se reutiliza | Cambia | Esfuerzo |
|---|---|---|---|
| `etapa_if.vhd` | PC, incrementador, mux de salto, vaciado de IF/ID, ROM como constante con funciones `mk16`/`mk8` | ROM de 32 → 256 palabras; entrada `stall`; programa nuevo | Bajo |
| `etapa_id.vhd` | *Write-through* de registros, sumador para dirección efectiva, memoria con prioridad de escritura de WB, extensión de signo, vaciado de ID/EX | Banco R0–R7 indexado por campos; decodificador nuevo; mux de operandos más simple; E/S mapeada; RAM de 64 → 256 | **Alto** (es casi todo lo nuevo de ID) |
| `etapa_ex.vhd` | UPA (suma, resta, AND, OR, XOR, corrimientos), banderas N Z V C, CCR, módulo de saltos completo (Z, N⊕V, etc.), registro EX/WB con vaciado | MUL de 8×8 combinacional → 16×16 en 2 etapas; adelantamiento; ruta para `JAL` | Medio |
| `pipeline_pkg.vhd` | Idea de "palabra de control como `record`" y las funciones `mk16`/`mk8` | Todos los opcodes y la tabla de decodificación | Medio (es el "contrato" con Juan) |
| `puerto_leds.vhd`, `sw_APX.vhd` | Idea | Se reemplazan por puertos mapeados en memoria | Bajo |
| `divider.vhd` | Sí | Se usa para el reloj lento o se cambia por el reloj paso a paso. Ojo: la nota de la P7 decía que estaba sin conectar, pero el anexo del reporte final dice que `div_clk` es el reloj de las etapas; conviene revisarlo en `Pract7.bdf` | Bajo |
| `Reg_IF_ID`, `Reg_Id_Ex`, `execute` | No (ya no se usaban en la P7) | — | — |

## Detalle por etapa

### IF (`etapa_if.vhd`)
- **Sirve tal cual:** `pc_sig <= DatoW when Branch = '1' else pc_inc` y la burbuja en IF/ID cuando hay salto tomado.
- **Cambios:**
  - `ROM(to_integer(unsigned(pc(4 downto 0))))` → `pc(7 downto 0)` para 256 palabras.
  - Entrada `stall`: si vale 1, ni el PC ni IF/ID se actualizan (se repite la misma instrucción).
  - El destino de `JR` llega por el mismo `DatoW`; no hace falta otra ruta.

### ID (`etapa_id.vhd`)
- **Sirve:** el proceso de *write-through* (`rnxt`), el sumador/restador para `base + k`, la memoria con prioridad de escritura de WB, la extensión de signo y el vaciado de ID/EX con `Branch`.
- **Cambios:**
  - `regs_t is array (0 to 5)` (A, B, IX, IY, SP, AUX) → `array (0 to 7)` indexado por `instr[19:16]` (rs1) e `instr[15:12]` (rs2), con R0 siempre en 0.
  - `leer1`/`leer2` (Tabla 7.3) desaparecen: con campos fijos, la lectura es directa.
  - `operandos` (Tabla 7.4) se reduce a: OP1 = rs1; OP2 = rs2, inmediato o dato de memoria.
  - Memoria: si la dirección ≥ `0xF0`, se lee el puerto de switches en vez de la RAM.

### EX (`etapa_ex.vhd`, de Juan)
- **Sirve:** la UPA y sus banderas, el CCR, el módulo de saltos (BEQ/BNE con Z; **BLT con N ⊕ V ya existe**, `SelBranch = "011"`) y el registro EX/WB.
- **Cambios:**
  - `MUL`: hoy es `OP1(7..0) × OP2(7..0)` en un ciclo. Pasa a 16×16 (16 bits bajos) con un registro intermedio.
  - **`SLL`:** la UPA de la P7 solo corre **un bit** (`"0110"`). Para `SLL rd, rs, #k` hace falta un corrimiento de k bits (o limitar k = 1). Es otra razón para dejar `SLL` fuera de las 12 instrucciones iniciales.

## Puntos para discutir con Juan

1. **Dónde va el adelantamiento.** La propuesta dice "de EX hacia ID", pero eso crea una ruta combinacional larga (UPA → mux de ID) que bajaría el Fmax. La forma clásica (Patterson y Hennessy, secc. 4.7) es **adelantar a la entrada de EX** desde el registro EX/WB. En nuestro cauce de 4 etapas:
   - `ADD R1,…` seguido de `SUB R2,R1,…`: el `SUB` toma `R1` de EX/WB al entrar a EX → **0 ciclos**.
   - Pero si el `ADD` calcula una **dirección base** que usa el siguiente `LD`/`ST` (la dirección se calcula en ID), el adelantamiento a EX llega tarde → **1 stall**.
   - Recomiendo adelantar a EX y aceptar ese stall (en el programa de Horner no ocurre). Es un cambio a la sección 4.7 de la propuesta.
2. **`JAL` necesita dos resultados:** el destino del salto (que en la P7 viaja por `DatoW` hacia IF) y el enlace `PC + 1` que se escribe en `rd`. Opción: mandar `PC + 1` por `DirW`/`D3` y escribirlo en el registro cuando la instrucción sea `JAL`. Si complica, `JAL` se puede quedar sin enlace (solo salto incondicional) y `JR` sale de la lista.
3. **Penalización por salto:** en la P7 el salto se resuelve en EX y se registra en EX/WB, así que un salto tomado vacía IF/ID, ID/EX y EX/WB (3 burbujas). Se puede mantener; para el reporte basta con explicarlo y contarlo.
4. **Reloj del procesador:** confirmar que para el proyecto va con el reloj paso a paso (o el lento) y no a 50 MHz directo.

## Citas que respaldan la recomendación del punto 1
- Savage (2004), secc. 7.5.3, p. 239: la anticipación lleva el resultado del registro EX/WB "hacia las entradas de la UPA"; la unidad de anticipación está en la etapa de ejecución (Fig. 7.61, p. 242).
- Patterson y Hennessy (2017), secc. 4.7, Figs. 4.52–4.53: unidad de anticipación con multiplexores a la entrada de la ALU; "Data Hazards and Stalls": cuando el dato aún no existe (carga seguida de su uso) hace falta detener un ciclo (Fig. 4.58).
