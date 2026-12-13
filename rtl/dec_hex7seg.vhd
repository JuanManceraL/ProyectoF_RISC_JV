-- ============================================================
-- dec_hex7seg.vhd -- Decodificador hexadecimal (4 bits -> 7 seg)
-- Activo en bajo (ánodo común, estándar Terasic DE10-Lite)
-- Mapeo de salida: seg(6 downto 0) = g f e d c b a
-- ============================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity dec_hex7seg is
  port (
    hex : in  std_logic_vector(3 downto 0);
    seg : out std_logic_vector(7 downto 0)
  );
end entity;

architecture combinacional of dec_hex7seg is
begin
  --                         gfedcba
  with hex select
    seg <= "11000000" when x"0",  -- 0
           "11111001" when x"1",  -- 1
           "10100100" when x"2",  -- 2
           "10110000" when x"3",  -- 3
           "10011001" when x"4",  -- 4
           "10010010" when x"5",  -- 5
           "10000010" when x"6",  -- 6
           "11111000" when x"7",  -- 7
           "10000000" when x"8",  -- 8
           "10010000" when x"9",  -- 9
           "10001000" when x"A",  -- A
           "10000011" when x"B",  -- b
           "11000110" when x"C",  -- C
           "10100001" when x"D",  -- d
           "10000110" when x"E",  -- E
           "10001110" when x"F",  -- F
           "11111111" when others;
end architecture;