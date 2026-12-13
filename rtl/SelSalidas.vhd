-- ============================================================
-- dec_hex7seg.vhd -- Decodificador hexadecimal (4 bits -> 7 seg)
-- Activo en bajo (ánodo común, estándar Terasic DE10-Lite)
-- Mapeo de salida: seg(6 downto 0) = g f e d c b a
-- ============================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity SelSalidas is
  port (
    swDec : in  std_logic_vector(1 downto 0); --Pueden ser hasta 3
	 leds : in  std_logic_vector(7 downto 0);
	 datoDgb : in  std_logic_vector(15 downto 0);
	 pcDgb : in  std_logic_vector(7 downto 0);
    disp1 : out std_logic_vector(3 downto 0);
	 disp2 : out std_logic_vector(3 downto 0);
	 disp3 : out std_logic_vector(3 downto 0);
	 disp4 : out std_logic_vector(3 downto 0);
	 disp5 : out std_logic_vector(3 downto 0);
	 disp6 : out std_logic_vector(3 downto 0)
  );
end entity;

architecture combinacional of SelSalidas is
begin
  
  process(swDec, leds, datoDgb, pcDgb)
  begin
	if swDec = "00" then
		disp1 <= leds(7 downto 4);
		disp2 <= leds(3 downto 0);
		disp3 <= X"0";
		disp4 <= X"0";
		disp5 <= pcDgb(7 downto 4);
		disp6 <= pcDgb(3 downto 0);
	elsif swDec = "01" then
		disp1 <= pcDgb(7 downto 4);
		disp2 <= pcDgb(3 downto 0);
		disp3 <= datoDgb(15 downto 12);
		disp4 <= datoDgb(11 downto 8);
		disp5 <= datoDgb(7 downto 4);
		disp6 <= datoDgb(3 downto 0);
	elsif swDec = "10" then
		disp1 <= X"0";
		disp2 <= X"0";
		disp3 <= datoDgb(15 downto 12);
		disp4 <= datoDgb(11 downto 8);
		disp5 <= datoDgb(7 downto 4);
		disp6 <= datoDgb(3 downto 0);
	elsif swDec = "11" then
		disp1 <= X"0";
		disp2 <= X"1";
		disp3 <= X"2";
		disp4 <= X"3";
		disp5 <= X"5";
		disp6 <= X"a";
	end if;
  end process;

end architecture;