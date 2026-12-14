-- ============================================================
-- etapa_id.vhd  --  RISC-AC16: etapa ID (decodificación y lectura de operandos)
-- Contiene: decodificador (isa_pkg.decodificar), banco de registros R0..R7,
-- sumador de dirección efectiva (base + k), memoria de datos con E/S mapeada
-- y el registro de acoplo ID/EX.
--
-- Memoria de datos (S-03, S-07, S-24):
--   * RAM de 64 x 16 (C-07): la dirección usa 6 bits; 00h-03h guardan c0..c3.
--   * F0h-FFh es E/S: leer F0h da los switches SW[3:0]; escribir F2h, los LEDs.
--   * Dos puertos: lectura combinacional en ID y escritura síncrona desde WB.
--     Si WB escribe la misma dirección que ID lee, ID ve el dato nuevo.
-- La escritura de registros y de memoria llega desde EX/WB (etapa WB).
-- Prioridades del ID/EX: reset/salto (vaciar) > burbuja > retener > avanzar.
-- ============================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.isa_pkg.all;

entity etapa_id is
  port (
    clk, reset : in  std_logic;
    -- desde IF/ID
    IFID_PC1    : in  word16;
    IFID_instr  : in  instr32;
    IFID_valido : in  std_logic;
    -- desde la unidad de riesgos
    burbuja : in  std_logic;        -- ID/EX <- NOP (la instrucción se queda en ID)
    retener : in  std_logic;        -- ID/EX conserva su valor (MUL ocupa EX)
    -- desde EX/WB (etapa WB)
    WB : in exwb_t;
    -- E/S
    switches : in  std_logic_vector(3 downto 0);
    leds     : out std_logic_vector(7 downto 0);
    -- registro ID/EX
    IDEX : out idex_t;
    -- hacia la unidad de riesgos (combinacional)
    id_ctrl   : out ctrl_t;
    id_rs1    : out ridx;
    id_valido : out std_logic;
    -- observación
    idx_dbg  : in  ridx;
    dato_dbg : out word16;
	 -- botón Enter (por defecto '0' para mantener compatibilidad con tb_nucleo)
    enter    : in  std_logic := '0'
  );
end entity;

architecture comportamiento of etapa_id is

  type ram_t is array (0 to 63) of word16;
  constant RAM_INICIAL : ram_t := (0 => x"0001", 1 => x"0002", 2 => x"0003", 3 => x"0004",
                                   others => x"0000");
  signal ram     : ram_t := RAM_INICIAL;
  signal leds_r  : std_logic_vector(7 downto 0) := (others => '0');

  signal c       : ctrl_t;
  signal idx_b   : ridx;
  signal rA, rB  : word16;
  signal dir_ef  : word16;
  signal dato_mem: word16;
  signal opB     : word16;
  signal idex_r  : idex_t := IDEX_NOP;

  function es_es(d : std_logic_vector(7 downto 0)) return boolean is   -- ¿dirección de E/S?
  begin
    return d(7 downto 4) = "1111";
  end function;

begin

  -- ---------- Decodificación (una burbuja en IF/ID se decodifica como NOP) ----------
  c <= decodificar(f_op(IFID_instr)) when IFID_valido = '1' else CTRL_NOP;

  id_ctrl   <= c;
  id_rs1    <= f_rs1(IFID_instr);
  id_valido <= IFID_valido;

  -- ---------- Banco de registros ----------
  idx_b <= f_rd(IFID_instr) when c.PuertoBrd = '1' else f_rs2(IFID_instr);

  banco : entity work.banco_registros
    port map (clk => clk, reset => reset,
              idx_a => f_rs1(IFID_instr), idx_b => idx_b,
              dato_a => rA, dato_b => rB,
              esc => WB.EscReg, idx_w => WB.rd, dato_w => WB.DatoW,
              idx_dbg => idx_dbg, dato_dbg => dato_dbg);

  -- ---------- Dirección efectiva: R[base] + k ----------
  dir_ef <= std_logic_vector(unsigned(rA) + unsigned(f_inm(IFID_instr)));

  -- ---------- Lectura de memoria / E/S (puerto de lectura) ----------
  process (dir_ef, ram, switches, WB, enter)
    variable d : std_logic_vector(7 downto 0);
  begin
    d := dir_ef(7 downto 0);
    if es_es(d) then
      if d = x"F0" then dato_mem <= enter & "000" & x"00" & switches;
      else              dato_mem <= (others => '0');
      end if;
    elsif WB.EscMem = '1' and WB.DirW(7 downto 0) = d then
      dato_mem <= WB.DatoW;                                  -- escritura en curso
    else
      dato_mem <= ram(to_integer(unsigned(d(5 downto 0))));
    end if;
  end process;

  -- ---------- Segundo operando ----------
  with c.SelB select
    opB <= rB                    when B_REG,
           f_inm(IFID_instr)     when B_INM,
           dato_mem              when B_MEM,
           (others => '0')       when others;

  -- ---------- Escritura de memoria / LEDs (puerto de escritura, desde WB) ----------
  process (clk)
  begin
    if rising_edge(clk) then
      if reset = '1' then
        leds_r <= (others => '0');
      elsif WB.EscMem = '1' then
        if WB.DirW(7 downto 0) = x"F2" then
          leds_r <= WB.DatoW(7 downto 0);
        elsif not es_es(WB.DirW(7 downto 0)) then
          ram(to_integer(unsigned(WB.DirW(5 downto 0)))) <= WB.DatoW;
        end if;
      end if;
    end if;
  end process;
  leds <= leds_r;

  -- ---------- Registro de acoplo ID/EX ----------
  process (clk)
  begin
    if rising_edge(clk) then
      if reset = '1' or WB.Branch = '1' or burbuja = '1' then
        idex_r <= IDEX_NOP;
      elsif retener = '0' then
        idex_r.ctrl <= c;
        if c.SelA = '1' then idex_r.A <= IFID_PC1; else idex_r.A <= rA; end if;
        idex_r.B    <= opB;
        idex_r.D3   <= dir_ef;
        if c.LeeA = '1' then idex_r.idxA <= f_rs1(IFID_instr); else idex_r.idxA <= "000"; end if;
        if c.LeeB = '1' then idex_r.idxB <= idx_b;             else idex_r.idxB <= "000"; end if;
        idex_r.rd   <= f_rd(IFID_instr);
      end if;
    end if;
  end process;
  IDEX <= idex_r;

end architecture;
