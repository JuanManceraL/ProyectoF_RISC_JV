-- Banco de pruebas del banco de registros: escritura, R0 = 0, write-through.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.isa_pkg.all;

entity tb_banco_registros is end entity;

architecture sim of tb_banco_registros is
  signal clk : std_logic := '0';
  signal reset, esc : std_logic := '0';
  signal ia, ib, iw, idbg : ridx := "000";
  signal da, db, dw, ddbg : word16 := (others => '0');
begin
  clk <= not clk after 5 ns;
  dut : entity work.banco_registros port map (clk, reset, ia, ib, da, db, esc, iw, dw, idbg, ddbg);

  process
  begin
    reset <= '1'; wait until rising_edge(clk); reset <= '0';
    -- escribir R3 = 1234h
    esc <= '1'; iw <= "011"; dw <= x"1234";
    ia <= "011"; ib <= "001";
    wait for 1 ns;
    assert da = x"1234" report "write-through en A fallo" severity error;
    assert db = x"0000" report "R1 deberia ser 0" severity error;
    wait until rising_edge(clk); wait for 1 ns;
    esc <= '0';
    wait for 1 ns;
    assert da = x"1234" report "R3 no se guardo" severity error;
    -- intentar escribir R0
    esc <= '1'; iw <= "000"; dw <= x"FFFF"; ia <= "000";
    wait for 1 ns;
    assert da = x"0000" report "R0 debe leerse 0 aun en write-through" severity error;
    wait until rising_edge(clk); wait for 1 ns; esc <= '0'; wait for 1 ns;
    assert da = x"0000" report "R0 se modifico" severity error;
    -- puerto B y observacion
    esc <= '1'; iw <= "111"; dw <= x"00AB"; wait until rising_edge(clk); wait for 1 ns; esc <= '0';
    ib <= "111"; idbg <= "111"; wait for 1 ns;
    assert db = x"00AB" and ddbg = x"00AB" report "R7 / puerto de observacion" severity error;
    report "tb_banco_registros: FIN" severity note;
    wait;
  end process;
end architecture;
