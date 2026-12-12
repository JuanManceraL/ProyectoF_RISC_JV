-- Banco de pruebas del cauce completo: IF + ID + unidad de riesgos + EX de referencia.
-- Ejecuta el programa de Horner con x = SW y reporta cada cambio de los LEDs
-- y, ciclo por ciclo, lo que hay en cada etapa (para la traza a mano).
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.isa_pkg.all;

entity tb_nucleo is
  generic (X : integer := 2; CICLOS : integer := 70; PROG : integer := 0);
end entity;

architecture sim of tb_nucleo is
  signal clk : std_logic := '0';
  signal reset : std_logic := '1';
  signal sw : std_logic_vector(3 downto 0);
  signal leds : std_logic_vector(7 downto 0);
  signal ifid_pc1, dbg_pc, dato_dbg : word16;
  signal ifid_instr : instr32;
  signal ifid_valido, id_valido : std_logic;
  signal idex : idex_t;
  signal exwb : exwb_t;
  signal id_ctrl : ctrl_t;
  signal id_rs1 : ridx;
  signal ret_if, ret_id, burb, ant_a, ant_b, mul_oc : std_logic;
  signal causa : std_logic_vector(1 downto 0);
  signal nzvc : std_logic_vector(3 downto 0);
  signal idx_dbg : ridx := "100";   -- observar R4 (y)
  type esperado_t is array (1 to 7) of word16;
  constant ESP : esperado_t := (x"0010", x"0005", x"0005", x"0000", x"FFFD", x"0006", x"000E");
begin
  clk <= not clk after 5 ns;
  sw  <= std_logic_vector(to_unsigned(X, 4));

  u_if : entity work.etapa_if generic map (PROG) port map (clk, reset, ret_if, exwb.Branch, exwb.Destino,
                                        ifid_pc1, ifid_instr, ifid_valido, dbg_pc);
  u_id : entity work.etapa_id port map (clk, reset, ifid_pc1, ifid_instr, ifid_valido,
                                        burb, ret_id, exwb, sw, leds, idex,
                                        id_ctrl, id_rs1, id_valido, idx_dbg, dato_dbg);
  u_hz : entity work.unidad_riesgos port map (id_ctrl, id_rs1, id_valido, idex, exwb, mul_oc,
                                              ret_if, ret_id, burb, ant_a, ant_b, causa);
  u_ex : entity work.ex_referencia port map (clk, reset, idex, ant_a, ant_b, exwb, mul_oc, nzvc);

  process
    variable ciclo : integer := 0;
    variable led_ant : std_logic_vector(7 downto 0) := (others => '0');
    function h(v : std_logic_vector) return string is
      variable r : string(1 to v'length/4);
      constant dig : string(1 to 16) := "0123456789ABCDEF";
      variable k : integer;
    begin
      for i in 0 to v'length/4 - 1 loop
        k := to_integer(unsigned(v(v'left - 4*i downto v'left - 4*i - 3)));
        r(i+1) := dig(k+1);
      end loop;
      return r;
    end function;
    function causa_txt(c : std_logic_vector(1 downto 0)) return string is
    begin
      case c is
        when "01" => return "MUL ";
        when "10" => return "BASE";
        when "11" => return "STLD";
        when others => return "    ";
      end case;
    end function;
  begin
    wait until rising_edge(clk); wait until rising_edge(clk);
    reset <= '0';
    for k in 1 to CICLOS loop
      wait until rising_edge(clk); wait for 1 ns;
      ciclo := ciclo + 1;
      report "ciclo " & integer'image(ciclo) & "  PC=" & h(dbg_pc(7 downto 0)) &
             "  IF/ID=" & h(ifid_instr) & " v=" & std_logic'image(ifid_valido) &
             "  det=" & causa_txt(causa) &
             "  antA/B=" & std_logic'image(ant_a) & std_logic'image(ant_b) &
             "  WB: rd=R" & integer'image(to_integer(unsigned(exwb.rd))) &
             " esc=" & std_logic'image(exwb.EscReg) & " dato=" & h(exwb.DatoW) &
             " br=" & std_logic'image(exwb.Branch) &
             "  R4=" & h(dato_dbg) & "  NZVC=" & h(nzvc) & "  LEDs=" & h(leds);
      if leds /= led_ant then
        report ">>> LEDs = " & integer'image(to_integer(unsigned(leds))) &
               " en el ciclo " & integer'image(ciclo);
        led_ant := leds;
      end if;
    end loop;
    if PROG = 1 then
      for r in 1 to 7 loop
        idx_dbg <= std_logic_vector(to_unsigned(r, 3)); wait for 1 ns;
        report "R" & integer'image(r) & " = " & h(dato_dbg);
        assert dato_dbg = ESP(r) report "  ^ INCORRECTO" severity error;
      end loop;
      assert leds = x"06" report "LEDs incorrectos" severity error;
    end if;
    report "FIN" ;
    wait;
  end process;
end architecture;
