-- ============================================================
-- unidad_riesgos.vhd  --  RISC-AC16: detección de riesgos y anticipación (S-28)
--
-- Detenciones (Savage secc. 7.5.2; P&H secc. 4.7):
--   1) MUL ocupa EX dos ciclos (C-08): mientras EX está en EX1 se congelan
--      IF, IF/ID e ID/EX (la EX mete una burbuja en EX/WB).
--   2) LD/ST cuya base (rs1) la escribe la instrucción que está en EX (S-23):
--      la dirección se calcula en ID y la anticipación llega hasta EX.
--   3) LD justo después de un ST (S-25), comparación conservadora.
--   En 2) y 3) la instrucción se queda en ID: se retiene IF e IF/ID y se
--   inserta una burbuja en ID/EX.
-- Anticipación (Savage secc. 7.5.3, p. 239): EX/WB -> entradas de la UPA.
-- Los saltos tomados no pasan por aquí: Branch (EX/WB) vacía IF/ID, ID/EX y EX/WB.
-- ============================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.isa_pkg.all;

entity unidad_riesgos is
  port (
    -- instrucción en ID
    id_ctrl   : in  ctrl_t;
    id_rs1    : in  ridx;
    id_valido : in  std_logic;
    -- instrucción en EX (registro ID/EX) y en WB (registro EX/WB)
    IDEX      : in  idex_t;
    EXWB      : in  exwb_t;
    mul_ocupado : in std_logic;          -- desde EX: MUL en su primer ciclo
    -- salidas de control del cauce
    retener_if : out std_logic;          -- PC e IF/ID no cambian
    retener_id : out std_logic;          -- ID/EX no cambia
    burbuja_id : out std_logic;          -- ID/EX <- NOP
    -- selectores de anticipación (para los multiplexores de entrada de la UPA)
    ant_a, ant_b : out std_logic;
    -- observación: causa de la detención (00 ninguna, 01 MUL, 10 base, 11 ST->LD)
    causa : out std_logic_vector(1 downto 0)
  );
end entity;

architecture comportamiento of unidad_riesgos is
  signal riesgo_base, riesgo_st_ld : std_logic;
begin

  riesgo_base <= '1' when id_valido = '1' and id_ctrl.UsaBase = '1'
                          and IDEX.ctrl.EscReg = '1' and IDEX.rd = id_rs1 and id_rs1 /= "000"
                 else '0';

  riesgo_st_ld <= '1' when id_valido = '1' and id_ctrl.SelB = B_MEM and IDEX.ctrl.EscMem = '1'
                  else '0';

  process (mul_ocupado, riesgo_base, riesgo_st_ld)
  begin
    retener_if <= '0';  retener_id <= '0';  burbuja_id <= '0';  causa <= "00";
    if mul_ocupado = '1' then
      retener_if <= '1';  retener_id <= '1';  causa <= "01";
    elsif riesgo_base = '1' then
      retener_if <= '1';  burbuja_id <= '1';  causa <= "10";
    elsif riesgo_st_ld = '1' then
      retener_if <= '1';  burbuja_id <= '1';  causa <= "11";
    end if;
  end process;

  ant_a <= anticipa(IDEX.ctrl.LeeA, IDEX.idxA, EXWB);
  ant_b <= anticipa(IDEX.ctrl.LeeB, IDEX.idxB, EXWB);

end architecture;
