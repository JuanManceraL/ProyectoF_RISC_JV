-- ============================================================
-- programa_pkg.vhd  --  RISC-AC16: contenido de la ROM de programa
-- Programa de prueba: polinomio por la regla de Horner
--     y = ((c0*x + c1)*x + c2)*x + c3,  x = SW[3:0],  c0..c3 en RAM[0..3]
-- Cada vuelta manda y parcial a los LEDs (dirección F2h).
-- Con x = 2 y c = 1, 2, 3, 4  ->  LEDs: 4, 11, 26.
--
-- Orden de instrucciones elegido para no depender de la base de un LD/ST
-- calculada por la instrucción inmediata anterior (S-23):
--   - la máscara (línea 1) separa ADDI R1 del LD que usa R1;
--   - c0 se lee con base R0 (línea 5);
--   - en el ciclo se lee c[i+1] = 1(R3) ANTES de incrementar R3 (líneas 7-8).
-- Desplazamientos de salto: destino - (dirección + 1).
-- ============================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.isa_pkg.all;

package programa_pkg is
  type rom_t is array (0 to 255) of instr32;
  constant PROGRAMA : rom_t := (
     -- ============================================================
	-- Fase 1: capturar c0, c1, c2, c3 y x (4 bits c/u: 0..15)
	--         Puerto F0h: bit 15 = Enter, bits [3:0] = SW[3:0]
	-- ============================================================
	 0 => asm_I(OP_ADDI, 1, 0, 16#F0#),   --       ADDI R1, R0, #F0h    ; base de E/S
	 1 => asm_I(OP_ADDI, 6, 0, 16#8000#), --       ADDI R6, R0, #8000h  ; mascara Enter (bit 15)
	 2 => asm_I(OP_ADDI, 3, 0, 0),        --       ADDI R3, R0, #0      ; indice RAM (0..4)
	 3 => asm_I(OP_ADDI, 7, 0, 5),        --       ADDI R7, R0, #5      ; 5 datos: c0..c3 y x

	 4 => asm_M(OP_LD,   5, 1, 0),        -- ESP1: LD   R5, 0(R1)       ; lee Enter y SW[3:0]
	 5 => asm_R(OP_AND,  2, 5, 6),        --       AND  R2, R5, R6      ; prueba bit 15 -> actualiza Z
	 6 => asm_B(OP_BEQ,  0, 0, -3),       --       BEQ  ESP1            ; si Enter=0, espera (4 - 7)

	 7 => asm_I(OP_ADDI, 4, 0, 16#0F#),   --       ADDI R4, R0, #0Fh    ; mascara SW[3:0] (0..15)
	 8 => asm_R(OP_AND,  4, 5, 4),        --       AND  R4, R5, R4      ; R4 <- valor limpio (0..15)
	 9 => asm_M(OP_ST,   4, 3, 0),        --       ST   R4, 0(R3)       ; RAM[R3] <- dato
	10 => asm_M(OP_ST,   4, 1, 2),        --       ST   R4, 2(R1)       ; LEDs <- confirmacion visual
	11 => asm_I(OP_ADDI, 3, 3, 1),        --       ADDI R3, R3, #1      ; siguiente posicion

	12 => asm_M(OP_LD,   5, 1, 0),        -- ESP0: LD   R5, 0(R1)       ; lee F0h
	13 => asm_R(OP_AND,  2, 5, 6),        --       AND  R2, R5, R6      ; prueba bit 15 -> actualiza Z
	14 => asm_B(OP_BNE,  0, 0, -3),       --       BNE  ESP0            ; espera a soltar boton (12 - 15)

	15 => asm_I(OP_ADDI, 7, 7, -1),       --       ADDI R7, R7, #-1     ; faltantes - 1 -> actualiza Z
	16 => asm_B(OP_BNE,  0, 0, -13),      --       BNE  ESP1            ; si faltan datos, repite (4 - 17)

	-- ============================================================
	-- Fase 2: evaluar Horner con RAM[0..3] y x = RAM[4]
	-- ============================================================
	17 => asm_M(OP_LD,   2, 0, 4),        --       LD   R2, 4(R0)       ; x <- RAM[4]
	18 => asm_I(OP_ADDI, 3, 0, 0),        --       ADDI R3, R0, #0      ; i <- 0
	19 => asm_M(OP_LD,   4, 0, 0),        --       LD   R4, 0(R0)       ; y <- c0
	20 => asm_I(OP_ADDI, 6, 0, 3),        --       ADDI R6, R0, #3      ; contador <- 3
	21 => asm_M(OP_LD,   5, 3, 1),        -- LAZO: LD   R5, 1(R3)       ; R5 <- c[i+1]
	22 => asm_I(OP_ADDI, 3, 3, 1),        --       ADDI R3, R3, #1      ; i <- i + 1
	23 => asm_R(OP_MUL,  4, 4, 2),        --       MUL  R4, R4, R2      ; y <- y * x
	24 => asm_R(OP_ADD,  4, 4, 5),        --       ADD  R4, R4, R5      ; y <- y + c[i]
	25 => asm_M(OP_ST,   4, 1, 2),        --       ST   R4, 2(R1)       ; LEDs <- y
	26 => asm_I(OP_ADDI, 6, 6, -1),       --       ADDI R6, R6, #-1     ; contador - 1
	27 => asm_B(OP_BNE,  0, 0, -7),       --       BNE  LAZO            ; 21 - 28
	28 => asm_B(OP_JAL,  0, 0, -1),       -- FIN:  JAL  R0, FIN         ; se bloquea en el resultado
    others => (others => '0'));

  -- Programa de PRUEBA DE RIESGOS (no es el de la entrega): fuerza cada caso
  -- de la unidad de riesgos y usa los nemónicos que Horner no usa.
  -- Esperado al final: R1=0010h R2=0005h R3=0005h R4=0000h R5=FFFDh R6=0006h
  --                    R7=000Eh  M[10h]=0005h  LEDs=06h
  constant PRUEBA : rom_t := (
	  0 => asm_I(OP_ADDI, 1, 0, 16#10#),   --      ADDI R1, R0, #10h
     1 => asm_M(OP_LD,   2, 1, 0),        --      LD   R2, 0(R1)    ; detencion: base R1 recien calculada
     2 => asm_I(OP_ADDI, 2, 0, 5),        --      ADDI R2, R0, #5
     3 => asm_M(OP_ST,   2, 1, 0),        --      ST   R2, 0(R1)    ; dato R2 por anticipacion
     4 => asm_M(OP_LD,   3, 1, 0),        --      LD   R3, 0(R1)    ; detencion ST->LD; lee 5
     5 => asm_R(OP_SUB,  4, 3, 2),        --      SUB  R4, R3, R2   ; 0, Z=1
     6 => asm_B(OP_BEQ,  0, 0, 1),        --      BEQ  +1           ; se toma
     7 => asm_I(OP_ADDI, 4, 0, 99),       --      ADDI R4, R0, #99  ; NO debe ejecutarse
     8 => asm_I(OP_ADDI, 5, 0, -3),       --      ADDI R5, R0, #-3
     9 => asm_R(OP_SUB,  0, 5, 2),        --      SUB  R0, R5, R2   ; CMP -3, 5 -> N=1, V=0
    10 => asm_B(OP_BLT,  0, 0, 1),        --      BLT  +1           ; se toma
    11 => asm_I(OP_ADDI, 4, 0, 77),       --      ADDI R4, R0, #77  ; NO debe ejecutarse
    12 => asm_R(OP_OR,   6, 2, 3),        --      OR   R6, R2, R3   ; 5
    13 => asm_B(OP_JAL,  7, 0, 2),        --      JAL  R7, SUB1     ; R7 <- 14
    14 => asm_M(OP_ST,   6, 1, 16#E2#),   --      ST   R6, E2h(R1)  ; LEDs (10h+E2h = F2h) <- 6
    15 => asm_B(OP_JAL,  0, 0, 2),        --      JAL  R0, FIN
    16 => asm_I(OP_ADDI, 6, 6, 1),        -- SUB1: ADDI R6, R6, #1
    17 => asm_B(OP_JR,   0, 7, 0),        --      JR   R7
    18 => asm_B(OP_JAL,  0, 0, -1),       -- FIN: JAL  R0, FIN
    others => (others => '0'));
end package;
