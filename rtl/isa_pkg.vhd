-- ============================================================
-- isa_pkg.vhd  --  Proyecto final RISC-AC16 (Arquitectura de Computadoras)
-- "Contrato" entre los módulos de Valeria (IF, ID, riesgos) y Juan (EX, E/S):
--   formato de instrucción, códigos de operación, palabra de control,
--   decodificador, registros de acoplo y funciones para ensamblar.
-- Todo lo marcado S-xx / C-xx está en Proyecto\Estado\Supuestos_y_cambios.md.
-- Cambiar este archivo solo de común acuerdo.
-- ============================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

package isa_pkg is

  subtype word16  is std_logic_vector(15 downto 0);
  subtype instr32 is std_logic_vector(31 downto 0);
  subtype opcode8 is std_logic_vector(7 downto 0);
  subtype ridx    is std_logic_vector(2 downto 0);   -- R0..R7

  -- ---------- Formato de instrucción (S-10) ----------
  --  [31:24] opcode  [23:20] rd (dato en ST)  [19:16] rs1/base
  --  [15:12] rs2     [15:0]  inmediato / desplazamiento (con signo, S-11)
  -- Los campos de registro miden 4 bits; solo se usan los 3 bajos (R0..R7).

  -- ---------- Códigos de operación (tabla de Supuestos_y_cambios.md) ----------
  constant OP_ADD  : opcode8 := x"00";
  constant OP_SUB  : opcode8 := x"01";
  constant OP_AND  : opcode8 := x"02";
  constant OP_OR   : opcode8 := x"03";
  constant OP_MUL  : opcode8 := x"04";
  constant OP_ADDI : opcode8 := x"10";
  constant OP_LD   : opcode8 := x"20";
  constant OP_ST   : opcode8 := x"21";
  constant OP_BEQ  : opcode8 := x"30";
  constant OP_BNE  : opcode8 := x"31";
  constant OP_BLT  : opcode8 := x"32";
  constant OP_JAL  : opcode8 := x"33";
  constant OP_JR   : opcode8 := x"34";

  -- ---------- Valores legibles de los selectores (los de las cartas ASM) ----------
  -- SelB: segundo operando
  constant B_REG  : std_logic_vector(1 downto 0) := "00";  -- R[rs2] (o R[rd] en ST)
  constant B_INM  : std_logic_vector(1 downto 0) := "01";  -- inmediato con signo
  constant B_MEM  : std_logic_vector(1 downto 0) := "10";  -- dato leído en ID (RAM o switches)
  constant B_CERO : std_logic_vector(1 downto 0) := "11";  -- 0 (JR: destino = rs1 + 0)
  -- SelOp: operación de la UPA
  constant OP_SUMA   : std_logic_vector(2 downto 0) := "000";
  constant OP_RESTA  : std_logic_vector(2 downto 0) := "001";
  constant OP_Y      : std_logic_vector(2 downto 0) := "010";  -- AND
  constant OP_O      : std_logic_vector(2 downto 0) := "011";  -- OR
  constant OP_PASA_B : std_logic_vector(2 downto 0) := "100";
  constant OP_MULT   : std_logic_vector(2 downto 0) := "101";  -- multiplicador de 2 ciclos
  -- ModoBand: qué banderas actualiza
  constant BAND_NZVC : std_logic_vector(1 downto 0) := "00";
  constant BAND_NZ   : std_logic_vector(1 downto 0) := "01";   -- V <- 0, C sin cambio
  constant BAND_ZC   : std_logic_vector(1 downto 0) := "10";   -- MUL
  -- Salto: condición evaluada en EX con las banderas actuales
  constant SALTO_NO      : std_logic_vector(2 downto 0) := "000";
  constant SALTO_BEQ     : std_logic_vector(2 downto 0) := "001";  -- Z = 1
  constant SALTO_BNE     : std_logic_vector(2 downto 0) := "010";  -- Z = 0
  constant SALTO_BLT     : std_logic_vector(2 downto 0) := "011";  -- N xor V = 1
  constant SALTO_SIEMPRE : std_logic_vector(2 downto 0) := "100";  -- JAL, JR

  -- ---------- Palabra de control (nombres de las cartas ASM) ----------
  type ctrl_t is record
    -- usadas en ID
    SelA     : std_logic;                     -- 0 = R[rs1], 1 = PC+1
    SelB     : std_logic_vector(1 downto 0);  -- B_REG / B_INM / B_MEM / B_CERO
    PuertoBrd: std_logic;                     -- 1 = el puerto B lee rd (ST), 0 = rs2
    UsaBase  : std_logic;                     -- LD/ST: rs1 entra al sumador de dirección en ID
    LeeA     : std_logic;                     -- el operando A viene de un registro (riesgos)
    LeeB     : std_logic;                     -- el operando B viene de un registro (riesgos)
    -- usadas en EX
    SelOp    : std_logic_vector(2 downto 0);
    EscBand  : std_logic;
    ModoBand : std_logic_vector(1 downto 0);
    Salto    : std_logic_vector(2 downto 0);
    SelRes   : std_logic;                     -- 0 = resultado de la UPA, 1 = enlace (A = PC+1), JAL
    -- usadas en WB
    EscReg   : std_logic;
    EscMem   : std_logic;
  end record;

  constant CTRL_NOP : ctrl_t := (
    SelA => '0', SelB => B_REG, PuertoBrd => '0', UsaBase => '0', LeeA => '0', LeeB => '0',
    SelOp => OP_SUMA, EscBand => '0', ModoBand => BAND_NZVC, Salto => SALTO_NO, SelRes => '0',
    EscReg => '0', EscMem => '0');

  function decodificar(op : opcode8) return ctrl_t;

  -- ---------- Campos de la instrucción ----------
  function f_op  (i : instr32) return opcode8;
  function f_rd  (i : instr32) return ridx;
  function f_rs1 (i : instr32) return ridx;
  function f_rs2 (i : instr32) return ridx;
  function f_inm (i : instr32) return word16;

  -- ---------- Registro de acoplo ID/EX (lo escribe ID, lo lee EX) ----------
  type idex_t is record
    ctrl : ctrl_t;
    A    : word16;   -- R[rs1] o PC+1
    B    : word16;   -- R[rs2] / R[rd] (ST) / inmediato / dato de memoria / 0
    D3   : word16;   -- dirección efectiva (ST la usa en WB)
    idxA : ridx;     -- registro que dio A (anticipación)
    idxB : ridx;     -- registro que dio B (anticipación)
    rd   : ridx;     -- registro destino
  end record;
  constant IDEX_NOP : idex_t := (CTRL_NOP, (others => '0'), (others => '0'), (others => '0'),
                                 "000", "000", "000");

  -- ---------- Registro de acoplo EX/WB (lo escribe EX; propuesta para Juan, S-27) ----------
  type exwb_t is record
    EscReg  : std_logic;
    rd      : ridx;
    EscMem  : std_logic;
    DatoW   : word16;   -- dato a escribir en registro o memoria
    DirW    : word16;   -- dirección de memoria (ST)
    Branch  : std_logic;
    Destino : word16;   -- nuevo PC si Branch = 1
  end record;
  constant EXWB_NOP : exwb_t := ('0', "000", '0', (others => '0'), (others => '0'), '0', (others => '0'));

  -- ¿Debe la UPA tomar el operando de EX/WB? (anticipación, S-20)
  function anticipa(lee : std_logic; idx : ridx; w : exwb_t) return std_logic;

  -- ---------- Ensamblado (para escribir el programa en la ROM) ----------
  function asm_R(op : opcode8; rd, rs1, rs2 : integer) return instr32;  -- ADD rd, rs1, rs2
  function asm_I(op : opcode8; rd, rs1, k : integer) return instr32;    -- ADDI rd, rs1, #k
  function asm_M(op : opcode8; r, base, k : integer) return instr32;    -- LD rd, k(base) / ST rs, k(base)
  function asm_B(op : opcode8; rd, rs1, desp : integer) return instr32; -- Bcc desp / JAL rd, desp / JR rs1

end package;

package body isa_pkg is

  function f_op (i : instr32) return opcode8 is begin return i(31 downto 24); end function;
  function f_rd (i : instr32) return ridx    is begin return i(22 downto 20); end function;
  function f_rs1(i : instr32) return ridx    is begin return i(18 downto 16); end function;
  function f_rs2(i : instr32) return ridx    is begin return i(14 downto 12); end function;
  function f_inm(i : instr32) return word16  is begin return i(15 downto 0);  end function;

  function decodificar(op : opcode8) return ctrl_t is
    variable c : ctrl_t := CTRL_NOP;
  begin
    case op is
      when OP_ADD | OP_SUB | OP_AND | OP_OR | OP_MUL =>          -- formato R
        c.LeeA := '1';  c.LeeB := '1';  c.SelB := B_REG;
        c.EscBand := '1';  c.EscReg := '1';
        if    op = OP_ADD then c.SelOp := OP_SUMA;   c.ModoBand := BAND_NZVC;
        elsif op = OP_SUB then c.SelOp := OP_RESTA;  c.ModoBand := BAND_NZVC;
        elsif op = OP_AND then c.SelOp := OP_Y;      c.ModoBand := BAND_NZ;
        elsif op = OP_OR  then c.SelOp := OP_O;      c.ModoBand := BAND_NZ;
        else                   c.SelOp := OP_MULT;   c.ModoBand := BAND_ZC;
        end if;
      when OP_ADDI =>                                             -- formato I
        c.LeeA := '1';  c.SelB := B_INM;  c.SelOp := OP_SUMA;
        c.EscBand := '1';  c.ModoBand := BAND_NZVC;  c.EscReg := '1';
      when OP_LD =>                                               -- formato M
        c.UsaBase := '1';  c.SelB := B_MEM;  c.SelOp := OP_PASA_B;  c.EscReg := '1';
      when OP_ST =>
        c.UsaBase := '1';  c.PuertoBrd := '1';  c.LeeB := '1';  c.SelB := B_REG;
        c.SelOp := OP_PASA_B;  c.EscMem := '1';
      when OP_BEQ | OP_BNE | OP_BLT =>                            -- formato B
        c.SelA := '1';  c.SelB := B_INM;  c.SelOp := OP_SUMA;     -- destino = PC+1 + desp
        if    op = OP_BEQ then c.Salto := SALTO_BEQ;
        elsif op = OP_BNE then c.Salto := SALTO_BNE;
        else                   c.Salto := SALTO_BLT;
        end if;
      when OP_JAL =>
        c.SelA := '1';  c.SelB := B_INM;  c.SelOp := OP_SUMA;
        c.Salto := SALTO_SIEMPRE;  c.SelRes := '1';  c.EscReg := '1';   -- rd <- PC+1
      when OP_JR =>
        c.LeeA := '1';  c.SelB := B_CERO;  c.SelOp := OP_SUMA;   -- destino = rs1 + 0
        c.Salto := SALTO_SIEMPRE;
      when others =>
        c := CTRL_NOP;
    end case;
    return c;
  end function;

  function anticipa(lee : std_logic; idx : ridx; w : exwb_t) return std_logic is
  begin
    if lee = '1' and w.EscReg = '1' and w.rd = idx and idx /= "000" then
      return '1';
    end if;
    return '0';
  end function;

  -- ---------- Ensamblado ----------
  function u16(k : integer) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned(k mod 65536, 16));   -- negativos en complemento a 2
  end function;
  function r4(r : integer) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned(r, 4));
  end function;

  function asm_R(op : opcode8; rd, rs1, rs2 : integer) return instr32 is
  begin return op & r4(rd) & r4(rs1) & r4(rs2) & x"000"; end function;
  function asm_I(op : opcode8; rd, rs1, k : integer) return instr32 is
  begin return op & r4(rd) & r4(rs1) & u16(k); end function;
  function asm_M(op : opcode8; r, base, k : integer) return instr32 is
  begin return op & r4(r) & r4(base) & u16(k); end function;
  function asm_B(op : opcode8; rd, rs1, desp : integer) return instr32 is
  begin return op & r4(rd) & r4(rs1) & u16(desp); end function;

end package body;
