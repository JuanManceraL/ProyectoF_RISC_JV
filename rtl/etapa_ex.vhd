-- ============================================================
-- etapa_ex.vhd  --  RISC-AC16: etapa EX (ejecución)
-- Adaptada de la etapa EX de la Práctica 7 al contrato de isa_pkg.vhd.
--
-- Bloques internos:
--   1) Multiplexores de anticipación (EX/WB -> entradas A y B de la UPA)
--   2) Multiplicador segmentado de 2 ciclos (16x16 -> 16 bits bajos):
--        EX1: calcula y registra productos parciales con operandos ya anticipados,
--             activa mul_ocupado = 1 e inserta burbuja en EX/WB.
--        EX2: suma los productos parciales en la UPA y escribe EX/WB y banderas.
--   3) UPA de 16 bits (SUMA, RESTA, AND, OR, PASA_B, MULT)
--   4) Generador de banderas y registro CCR (N, Z, V, C)
--   5) Módulo de saltos (BEQ, BNE, BLT, JAL, JR)
--   6) Multiplexor de dato de escritura (resultado UPA o enlace PC+1 para JAL)
--   7) Registro de acoplo EX/WB con descarte por salto tomado
-- ============================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.isa_pkg.all;

entity etapa_ex is
  port (
    clk, reset  : in  std_logic;
    -- Desde el registro de acoplo ID/EX
    IDEX        : in  idex_t;
    -- Selectores de anticipación (desde unidad_riesgos)
    ant_a, ant_b: in  std_logic;
    -- Registro de acoplo EX/WB (registrado)
    EXWB        : out exwb_t;
    -- Hacia unidad_riesgos: '1' mientras MUL está en su primer ciclo (EX1)
    mul_ocupado : out std_logic;
    -- Observación / depuración: banderas actuales N Z V C
    banderas    : out std_logic_vector(3 downto 0)
  );
end entity;

architecture Behavioral of etapa_ex is

  -- Índices de las banderas en el registro CCR (N Z V C)
  constant BIT_N : integer := 3;
  constant BIT_Z : integer := 2;
  constant BIT_V : integer := 1;
  constant BIT_C : integer := 0;

  -- Señales desempaquetadas del registro de control (compatibilidad VHDL-93)
  signal sel_op    : std_logic_vector(2 downto 0);
  signal esc_band  : std_logic;
  signal modo_band : std_logic_vector(1 downto 0);
  signal salto_op  : std_logic_vector(2 downto 0);
  signal sel_res   : std_logic;

  -- Operandos después de la anticipación
  signal op_a, op_b : word16;

  -- Control y registros intermedios del multiplicador de 2 ciclos
  signal es_mul         : std_logic;
  signal mul_fase2      : std_logic := '0';
  signal mul_ocup_i     : std_logic;
  signal prod_parcial_0 : unsigned(23 downto 0);           -- op_a(15:0) * op_b(7:0)
  signal prod_parcial_1 : unsigned(15 downto 0);           -- op_a(7:0)  * op_b(15:8)
  signal mul_p0_reg     : unsigned(15 downto 0) := (others => '0');
  signal mul_p1_reg     : unsigned(7 downto 0)  := (others => '0');

  -- Salidas de la UPA
  signal result_upa : word16;
  signal n_upa      : std_logic;
  signal z_upa      : std_logic;
  signal v_upa      : std_logic;
  signal c_upa      : std_logic;

  -- Registro de banderas (CCR)
  signal reg_ccr  : std_logic_vector(3 downto 0) := (others => '0');
  signal next_ccr : std_logic_vector(3 downto 0);

  -- Salidas combinacionales hacia EX/WB
  signal branch_c : std_logic;
  signal dato_w_c : word16;

  -- Registro interno EX/WB (necesario para realimentar Branch y DatoW)
  signal exwb_r : exwb_t := EXWB_NOP;

begin

  -- Señales de control de EX
  sel_op    <= IDEX.ctrl.SelOp;
  esc_band  <= IDEX.ctrl.EscBand;
  modo_band <= IDEX.ctrl.ModoBand;
  salto_op  <= IDEX.ctrl.Salto;
  sel_res   <= IDEX.ctrl.SelRes;

  -----------------------------------------------------
  -- 1) MUXES DE ANTICIPACIÓN (EX/WB -> entrada UPA)
  -----------------------------------------------------
  op_a <= exwb_r.DatoW when ant_a = '1' else IDEX.A;
  op_b <= exwb_r.DatoW when ant_b = '1' else IDEX.B;

  -----------------------------------------------------
  -- 2) MULTIPLICADOR DE 2 CICLOS (etapa combinacional EX1)
  --    (A * B)[15:0] = (A * B[7:0])[15:0] + ((A[7:0] * B[15:8])[7:0] << 8)
  --    El término A[15:8] * B[15:8] << 16 queda fuera de los 16 bits bajos.
  -----------------------------------------------------
  es_mul     <= '1' when sel_op = OP_MULT else '0';
  mul_ocup_i <= '1' when es_mul = '1' and mul_fase2 = '0' and exwb_r.Branch = '0' else '0';
  mul_ocupado <= mul_ocup_i;

  prod_parcial_0 <= unsigned(op_a) * unsigned(op_b(7 downto 0));
  prod_parcial_1 <= unsigned(op_a(7 downto 0)) * unsigned(op_b(15 downto 8));

  -----------------------------------------------------
  -- 3) UPA (16 bits)
  -----------------------------------------------------
  PROC_UPA: process(op_a, op_b, sel_op, mul_p0_reg, mul_p1_reg)
    variable v_sum : unsigned(16 downto 0);
    variable v_mul : unsigned(15 downto 0);
    variable v_res : word16;
    variable v_c   : std_logic;
    variable v_v   : std_logic;
  begin
    v_sum := (others => '0');
    v_mul := (others => '0');
    v_res := (others => '0');
    v_c   := '0';
    v_v   := '0';

    case sel_op is
      when OP_SUMA =>
        v_sum := ('0' & unsigned(op_a)) + ('0' & unsigned(op_b));
        v_res := std_logic_vector(v_sum(15 downto 0));
        v_c   := v_sum(16);
        v_v   := (op_a(15) and op_b(15) and (not v_res(15))) or
                 ((not op_a(15)) and (not op_b(15)) and v_res(15));

      when OP_RESTA =>
        v_sum := ('0' & unsigned(op_a)) - ('0' & unsigned(op_b));
        v_res := std_logic_vector(v_sum(15 downto 0));
        v_c   := v_sum(16);  -- borrow (como en la P7)
        v_v   := (op_a(15) and (not op_b(15)) and (not v_res(15))) or
                 ((not op_a(15)) and op_b(15) and v_res(15));

      when OP_Y =>
        v_res := op_a and op_b;

      when OP_O =>
        v_res := op_a or op_b;

      when OP_PASA_B =>
        v_res := op_b;

      when OP_MULT =>
        -- EX2: suma de los productos parciales registrados en EX1
        v_mul := mul_p0_reg + (mul_p1_reg & to_unsigned(0, 8));
        v_res := std_logic_vector(v_mul);
        v_c   := v_res(7);   -- convención del MUL del 68HC11 (P7)

      when others =>
        null;
    end case;

    result_upa <= v_res;
    n_upa      <= v_res(15);
    v_upa      <= v_v;
    c_upa      <= v_c;

    if v_res = x"0000" then
      z_upa <= '1';
    else
      z_upa <= '0';
    end if;
  end process;

  -----------------------------------------------------
  -- 4) GENERADOR DE BANDERAS
  -----------------------------------------------------
  PROC_GEN_BANDERAS: process(esc_band, modo_band, reg_ccr, n_upa, z_upa, v_upa, c_upa)
  begin
    next_ccr <= reg_ccr;
    if esc_band = '1' then
      case modo_band is
        when BAND_NZVC =>
          next_ccr(BIT_N) <= n_upa;
          next_ccr(BIT_Z) <= z_upa;
          next_ccr(BIT_V) <= v_upa;
          next_ccr(BIT_C) <= c_upa;

        when BAND_NZ =>
          next_ccr(BIT_N) <= n_upa;
          next_ccr(BIT_Z) <= z_upa;
          next_ccr(BIT_V) <= '0';
          -- BIT_C conserva su valor

        when BAND_ZC =>
          next_ccr(BIT_Z) <= z_upa;
          next_ccr(BIT_C) <= c_upa;
          -- BIT_N y BIT_V conservan su valor

        when others =>
          null;
      end case;
    end if;
  end process;

  -----------------------------------------------------
  -- 5) MÓDULO BRANCH (evalúa con las banderas actuales)
  -----------------------------------------------------
  PROC_BRANCH: process(salto_op, reg_ccr)
  begin
    branch_c <= '0';
    case salto_op is
      when SALTO_BEQ =>
        branch_c <= reg_ccr(BIT_Z);
      when SALTO_BNE =>
        branch_c <= not reg_ccr(BIT_Z);
      when SALTO_BLT =>
        branch_c <= reg_ccr(BIT_N) xor reg_ccr(BIT_V);
      when SALTO_SIEMPRE =>
        branch_c <= '1';
      when others =>
        branch_c <= '0';
    end case;
  end process;

  -----------------------------------------------------
  -- 6) MUX DE DATO DE ESCRITURA (UPA vs enlace JAL)
  -----------------------------------------------------
  dato_w_c <= op_a when sel_res = '1' else result_upa;

  -----------------------------------------------------
  -- 7) REGISTROS DE EX (CCR, etapa intermedia MUL y EX/WB)
  -----------------------------------------------------
  PROC_REGISTROS_EX: process(clk)
  begin
    if rising_edge(clk) then
      if reset = '1' then
        reg_ccr    <= (others => '0');
        mul_fase2  <= '0';
        mul_p0_reg <= (others => '0');
        mul_p1_reg <= (others => '0');
        exwb_r     <= EXWB_NOP;

      elsif exwb_r.Branch = '1' then
        -- Descarte de la instrucción en EX por salto tomado en el ciclo anterior
        mul_fase2 <= '0';
        exwb_r    <= EXWB_NOP;

      elsif mul_ocup_i = '1' then
        -- EX1 de MUL: captura productos parciales (con operandos ya anticipados)
        -- y envía una burbuja a WB sin modificar banderas
        mul_p0_reg <= prod_parcial_0(15 downto 0);
        mul_p1_reg <= prod_parcial_1(7 downto 0);
        mul_fase2  <= '1';
        exwb_r     <= EXWB_NOP;

      else
        -- Operación normal de 1 ciclo o ciclo EX2 de MUL
        mul_fase2      <= '0';
        reg_ccr        <= next_ccr;
        exwb_r.EscReg  <= IDEX.ctrl.EscReg;
        exwb_r.rd      <= IDEX.rd;
        exwb_r.EscMem  <= IDEX.ctrl.EscMem;
        exwb_r.DirW    <= IDEX.D3;
        exwb_r.DatoW   <= dato_w_c;
        exwb_r.Branch  <= branch_c;
        exwb_r.Destino <= result_upa;
      end if;
    end if;
  end process;

  EXWB     <= exwb_r;
  banderas <= reg_ccr;

end Behavioral;