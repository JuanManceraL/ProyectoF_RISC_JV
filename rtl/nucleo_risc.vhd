-- ============================================================
-- nucleo_risc.vhd  --  RISC-AC16: núcleo completo del procesador
-- Interconecta etapa_if, etapa_id, etapa_ex y unidad_riesgos usando
-- los registros de acoplo de isa_pkg, pero expone solo puertos
-- std_logic / std_logic_vector para crear un símbolo (.bsf) en Quartus.
-- ============================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.isa_pkg.all;

entity nucleo_risc is
  generic (
    PROG : integer := 0   -- 0: Horner (entrega); 1: prueba de riesgos
  );
  port (
    clk      : in  std_logic;
    reset    : in  std_logic;                      -- síncrono, activo en alto
    switches : in  std_logic_vector(3 downto 0);   -- puerto de entrada F0h
	 enter 	 : in  std_logic;
    leds     : out std_logic_vector(7 downto 0);   -- puerto de salida F2h
    -- Puertos de observación (para displays o depuración)
    idx_dbg  : in  std_logic_vector(2 downto 0);   -- selecciona R0..R7 a observar
    dato_dbg : out std_logic_vector(15 downto 0);  -- contenido del registro R[idx_dbg]
    dbg_pc   : out std_logic_vector(7 downto 0);   -- PC actual (8 bits)
    banderas : out std_logic_vector(3 downto 0);   -- N Z V C
    causa    : out std_logic_vector(1 downto 0)    -- 00 normal, 01 MUL, 10 base, 11 ST->LD
  );
end entity;

architecture estructural of nucleo_risc is

  -- Conexiones IF -> ID (registro IF/ID)
  signal ifid_pc1    : word16;
  signal ifid_instr  : instr32;
  signal ifid_valido : std_logic;
  signal dbg_pc_16   : word16;

  -- Conexiones ID -> EX y EX -> WB/IF/ID (registros ID/EX y EX/WB)
  signal idex : idex_t;
  signal exwb : exwb_t;

  -- Señales hacia y desde la unidad de riesgos
  signal id_ctrl     : ctrl_t;
  signal id_rs1      : ridx;
  signal id_valido   : std_logic;
  signal mul_ocupado : std_logic;
  signal retener_if  : std_logic;
  signal retener_id  : std_logic;
  signal burbuja_id  : std_logic;
  signal ant_a       : std_logic;
  signal ant_b       : std_logic;

begin

  u_if : entity work.etapa_if
    generic map (
      PROG => PROG
    )
    port map (
      clk         => clk,
      reset       => reset,
      retener     => retener_if,
      Branch      => exwb.Branch,
      Destino     => exwb.Destino,
      IFID_PC1    => ifid_pc1,
      IFID_instr  => ifid_instr,
      IFID_valido => ifid_valido,
      dbg_PC      => dbg_pc_16
    );

  u_id : entity work.etapa_id
    port map (
      clk         => clk,
      reset       => reset,
      IFID_PC1    => ifid_pc1,
      IFID_instr  => ifid_instr,
      IFID_valido => ifid_valido,
      burbuja     => burbuja_id,
      retener     => retener_id,
      WB          => exwb,
      switches    => switches,
		enter			=> enter,
      leds        => leds,
      IDEX        => idex,
      id_ctrl     => id_ctrl,
      id_rs1      => id_rs1,
      id_valido   => id_valido,
      idx_dbg     => idx_dbg,
      dato_dbg    => dato_dbg
    );

  u_riesgos : entity work.unidad_riesgos
    port map (
      id_ctrl     => id_ctrl,
      id_rs1      => id_rs1,
      id_valido   => id_valido,
      IDEX        => idex,
      EXWB        => exwb,
      mul_ocupado => mul_ocupado,
      retener_if  => retener_if,
      retener_id  => retener_id,
      burbuja_id  => burbuja_id,
      ant_a       => ant_a,
      ant_b       => ant_b,
      causa       => causa
    );

  u_ex : entity work.etapa_ex
    port map (
      clk         => clk,
      reset       => reset,
      IDEX        => idex,
      ant_a       => ant_a,
      ant_b       => ant_b,
      EXWB        => exwb,
      mul_ocupado => mul_ocupado,
      banderas    => banderas
    );

  dbg_pc <= dbg_pc_16(7 downto 0);

end architecture;