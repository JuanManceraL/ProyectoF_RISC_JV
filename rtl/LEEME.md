# RISC-AC16 — código VHDL (borrador del 11 de diciembre)

Escrito con los **supuestos** de `docs/Supuestos_y_cambios.md` mientras Juan revisa la propuesta. Si algo cambia, se anota ahí.

## Archivos

| Archivo | Qué es | Quién |
|---|---|---|
| `isa_pkg.vhd` | **Contrato**: formato, opcodes, palabra de control, decodificador, registros ID/EX (`idex_t`) y EX/WB (`exwb_t`), funciones `asm_R/I/M/B` para ensamblar | Valeria (se cambia de común acuerdo) |
| `programa_pkg.vhd` | ROM: programa de Horner (`PROGRAMA`) y uno de prueba de riesgos (`PRUEBA`) | Valeria (Juan revisa el código máquina) |
| `banco_registros.vhd` | R0–R7, 2 lecturas, 1 escritura, R0 = 0, write-through | Valeria |
| `etapa_if.vhd` | PC, ROM 256×32, IF/ID con bit de validez; `generic PROG` (0 Horner, 1 prueba) | Valeria |
| `etapa_id.vhd` | Decodificación, banco, dirección efectiva, RAM 64×16 de dos puertos, E/S (switches en F0h, LEDs en F2h), ID/EX | Valeria |
| `unidad_riesgos.vhd` | Detenciones (MUL, base de LD/ST, ST→LD) y selectores de anticipación `ant_a`, `ant_b` | Valeria |
| `rtl/sim/ex_referencia.vhd` | **Modelo de referencia de EX solo para simular.** No es la EX de entrega | — (para Juan, como guía) |
| `rtl/sim/tb_*.vhd` | Bancos de prueba | — |

## Lo que la EX de Juan tiene que cumplir para conectarse

Entradas: `IDEX : idex_t`, `ant_a`, `ant_b` (desde `unidad_riesgos`). Salidas: `EXWB : exwb_t` (registrado), `mul_ocupado`.

1. **Anticipación:** operando A = `EXWB.DatoW` si `ant_a = 1`, si no `IDEX.A` (igual para B).
2. **UPA** según `IDEX.ctrl.SelOp` (`OP_SUMA`, `OP_RESTA`, `OP_Y`, `OP_O`, `OP_PASA_B`, `OP_MULT`); banderas N Z V C según `EscBand` y `ModoBand`.
3. **MUL en 2 ciclos:** en EX1 `mul_ocupado = 1`, se guardan los productos parciales **con los operandos ya anticipados** (en EX2 la anticipación ya no está) y a EX/WB entra una burbuja; en EX2 se suma y el resultado va a EX/WB.
4. **Saltos** (`IDEX.ctrl.Salto`) con las banderas actuales; el destino lo calcula la UPA (A + B). `EXWB.Branch` y `EXWB.Destino` registrados.
5. **JAL:** `EXWB.DatoW` = A (PC+1, el enlace) cuando `SelRes = 1`; el destino va por `EXWB.Destino`.
6. Con `EXWB.Branch = 1`, la instrucción que está en EX se descarta (no escribe EX/WB ni banderas).

`rtl/sim/ex_referencia.vhd` hace exactamente esto; sirve para comparar.

## Resultados de simulación (con `ex_referencia`)

- **Horner, x = 2:** LEDs = 4 (ciclo 16), 11 (27), 26 (38); cada vuelta del ciclo = 11 ciclos (7 instrucciones + 1 por MUL + 3 por el salto tomado). x = 0, 1, 3, 5, 15 también correctos.
- **Prueba de riesgos:** se activan las detenciones de base y ST→LD; BEQ y BLT saltan; JAL/JR regresan; registros finales R1..R7 = 0010, 0005, 0005, 0000, FFFD, 0006, 000E y LEDs = 06.

## Pendiente
- Top para Quartus (Juan): reloj paso a paso con KEY1, reset con KEY0, switches y LEDs.
- Compilar en Quartus **fuera de la carpeta sincronizada con Drive**.
