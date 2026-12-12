-- ============================================================
-- banco_registros.vhd  --  RISC-AC16: registros R0..R7 de 16 bits (S-04)
-- Dos puertos de lectura (A y B) y uno de escritura (desde WB).
-- R0 siempre vale 0: se ignora cualquier escritura a R0.
-- Write-through (S-21): si WB escribe el mismo registro que se está leyendo
-- en ese ciclo, la lectura entrega el valor nuevo (como en la P7, Savage Fig. 7.64).
-- ============================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.isa_pkg.all;

entity banco_registros is
  port (
    clk, reset : in  std_logic;                 -- reset síncrono, activo en alto
    -- lectura (combinacional)
    idx_a, idx_b : in  ridx;
    dato_a, dato_b : out word16;
    -- escritura (desde WB)
    esc     : in  std_logic;
    idx_w   : in  ridx;
    dato_w  : in  word16;
    -- observación (LEDs / simulación)
    idx_dbg  : in  ridx;
    dato_dbg : out word16
  );
end entity;

architecture comportamiento of banco_registros is
  type regs_t is array (0 to 7) of word16;
  signal R : regs_t := (others => (others => '0'));

  function leer(idx : ridx; regs : regs_t; e : std_logic; iw : ridx; dw : word16)
    return word16 is
  begin
    if idx = "000" then
      return (others => '0');                      -- R0 = 0
    elsif e = '1' and iw = idx then
      return dw;                                   -- write-through
    else
      return regs(to_integer(unsigned(idx)));
    end if;
  end function;
begin

  dato_a   <= leer(idx_a,   R, esc, idx_w, dato_w);
  dato_b   <= leer(idx_b,   R, esc, idx_w, dato_w);
  dato_dbg <= leer(idx_dbg, R, '0', idx_w, dato_w);

  process (clk)
  begin
    if rising_edge(clk) then
      if reset = '1' then
        R <= (others => (others => '0'));
      elsif esc = '1' and idx_w /= "000" then
        R(to_integer(unsigned(idx_w))) <= dato_w;
      end if;
    end if;
  end process;

end architecture;
