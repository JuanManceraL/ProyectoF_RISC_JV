-- ============================================================
-- etapa_if.vhd  --  RISC-AC16: etapa IF (lectura de la instrucción)
-- PC de 8 bits, ROM de 256 x 32 (S-03), incrementador y mux de salto.
-- Registro de acoplo IF/ID con bit de validez (C-06): una burbuja en IF/ID
-- es "valido = 0", no la instrucción en ceros (que es ADD R0,R0,R0 y
-- alteraría las banderas).
-- Prioridades: reset > salto (vaciar) > retener (detención) > avanzar.
-- Basada en la etapa IF de la Práctica 7.
-- ============================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.isa_pkg.all;
use work.programa_pkg.all;

entity etapa_if is
  generic (
    PROG : integer := 0           -- 0: Horner (entrega); 1: prueba de riesgos
  );
  port (
    clk, reset : in  std_logic;           -- reset síncrono, activo en alto
    retener    : in  std_logic;           -- unidad de riesgos: PC e IF/ID no cambian
    Branch     : in  std_logic;           -- desde EX/WB: salto tomado
    Destino    : in  word16;              -- desde EX/WB: nuevo PC
    -- registro IF/ID
    IFID_PC1    : out word16;             -- PC + 1 de la instrucción captada
    IFID_instr  : out instr32;
    IFID_valido : out std_logic;
    -- observación
    dbg_PC      : out word16
  );
end entity;

architecture comportamiento of etapa_if is
  signal pc     : unsigned(7 downto 0) := (others => '0');
  signal pc_inc : unsigned(7 downto 0);

  function elegir(p : integer) return rom_t is
  begin
    if p = 1 then return PRUEBA; else return PROGRAMA; end if;
  end function;
  constant ROM : rom_t := elegir(PROG);
begin

  pc_inc <= pc + 1;
  dbg_PC <= x"00" & std_logic_vector(pc);

  process (clk)
  begin
    if rising_edge(clk) then
      if reset = '1' then
        pc          <= (others => '0');
        IFID_PC1    <= (others => '0');
        IFID_instr  <= (others => '0');
        IFID_valido <= '0';
      elsif Branch = '1' then
        pc          <= unsigned(Destino(7 downto 0));
        IFID_valido <= '0';                -- la instrucción captada es del camino equivocado
      elsif retener = '0' then
        pc          <= pc_inc;
        IFID_PC1    <= x"00" & std_logic_vector(pc_inc);
        IFID_instr  <= ROM(to_integer(pc));
        IFID_valido <= '1';
      end if;                              -- retener = 1: todo conserva su valor
    end if;
  end process;

end architecture;
