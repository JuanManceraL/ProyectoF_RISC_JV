# ProyectoF_RISC_JV — Procesador RISC segmentado ad hoc (RISC-AC16)

Proyecto final de Arquitectura de Computadoras (PCIC, UNAM). Equipo: Juan Mancera López y Valeria Cano Soto. Entrega: 17 de diciembre de 2026.

## Estructura

| Carpeta / archivo | Contenido |
|---|---|
| `PF_RISC_VJ.qpf`, `.qsf`, `.bdf` | Proyecto de Quartus y top de integración (Juan) |
| `rtl/` | VHDL del procesador: `isa_pkg` (contrato: opcodes, palabra de control, registros de acoplo), `programa_pkg` (ROM), `banco_registros`, `etapa_if`, `etapa_id`, `unidad_riesgos`. Ver `rtl/LEEME.md` |
| `rtl/sim/` | Bancos de prueba y `ex_referencia.vhd` (modelo de EX **solo para simular**, guía para la EX de entrega) |
| `docs/` | Propuesta de diseño, supuestos y control de cambios, revisión del código de la P7 |

## Acuerdos de trabajo
- `rtl/isa_pkg.vhd` es el contrato entre módulos: se cambia solo de común acuerdo y se anota en `docs/Supuestos_y_cambios.md`.
- Cada quien edita sus propios `.vhd`; el top de integración es de Juan.
- Cada quien puede tener su propio proyecto de Quartus para su tarjeta (asignación de pines distinta) usando los mismos `.vhd` de `rtl/`.
