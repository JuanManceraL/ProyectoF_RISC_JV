-- ============================================================
-- ex_referencia.vhd  --  MODELO DE REFERENCIA de la etapa EX, solo para simular
-- las etapas IF/ID y la unidad de riesgos mientras Juan termina su EX.
-- No reemplaza la EX de Juan: sirve para comparar resultados y para fijar
-- la interfaz que espera el resto del cauce (isa_pkg: idex_t, exwb_t).
--
-- Comportamiento que el resto del cauce supone de EX:
--   * Multiplexores de entrada de la UPA con anticipación desde EX/WB (ant_a, ant_b).
--   * MUL en dos ciclos (C-08): EX1 guarda los productos parciales con los
--     operandos YA anticipados; EX2 los suma. Durante EX1, mul_ocupado = 1
--     y a EX/WB entra una burbuja.
--   * Banderas N Z V C en un registro; los saltos las leen en EX.
--   * Branch y Destino se registran en EX/WB; con Branch = 1 la siguiente
--     instrucción que está en EX se descarta (no escribe ni cambia banderas).
-- ============================================================
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.isa_pkg.all;

entity ex_referencia is
  port (
    clk, reset  : in  std_logic;
    IDEX        : in  idex_t;
    ant_a, ant_b: in  std_logic;
    EXWB        : out exwb_t;
    mul_ocupado : out std_logic;
    banderas    : out std_logic_vector(3 downto 0)   -- N Z V C
  );
end entity;

architecture comportamiento of ex_referencia is
  signal exwb_r : exwb_t := EXWB_NOP;
  signal nzvc   : std_logic_vector(3 downto 0) := "0000";   -- N Z V C
  signal fase2  : std_logic := '0';                         -- 1 = MUL en EX2
  signal p0, p1 : unsigned(15 downto 0);                    -- productos parciales (EX1 -> EX2)
  signal a, b   : word16;
  signal res    : word16;
  signal n_nzvc : std_logic_vector(3 downto 0);
  signal salta  : std_logic;
  signal es_mul, ocupado : std_logic;
  signal m0 : unsigned(23 downto 0);
  signal m1 : unsigned(15 downto 0);
begin

  a <= exwb_r.DatoW when ant_a = '1' else IDEX.A;
  m0 <= unsigned(a) * unsigned(b(7 downto 0));
  m1 <= unsigned(a(7 downto 0)) * unsigned(b(15 downto 8));
  b <= exwb_r.DatoW when ant_b = '1' else IDEX.B;

  es_mul  <= '1' when IDEX.ctrl.SelOp = OP_MULT else '0';
  ocupado <= '1' when es_mul = '1' and fase2 = '0' and exwb_r.Branch = '0' else '0';
  mul_ocupado <= ocupado;

  -- UPA y banderas
  process (a, b, IDEX, nzvc, p0, p1)
    variable s : unsigned(16 downto 0);
    variable r : unsigned(15 downto 0);
    variable v, cy : std_logic;
    variable nb : std_logic_vector(3 downto 0);
  begin
    v := '0'; cy := '0'; r := (others => '0');
    case IDEX.ctrl.SelOp is
      when OP_SUMA =>
        s := ('0' & unsigned(a)) + ('0' & unsigned(b));
        r := s(15 downto 0); cy := s(16);
        v := (a(15) xnor b(15)) and (a(15) xor r(15));
      when OP_RESTA =>
        s := ('0' & unsigned(a)) - ('0' & unsigned(b));
        r := s(15 downto 0); cy := s(16);
        v := (a(15) xor b(15)) and (a(15) xor r(15));
      when OP_Y      => r := unsigned(a and b);
      when OP_O      => r := unsigned(a or b);
      when OP_PASA_B => r := unsigned(b);
      when OP_MULT   =>
        r := p0 + shift_left(p1, 8);
        cy := r(7);                        -- como MUL del 68HC11 (P7)
      when others => null;
    end case;
    res <= std_logic_vector(r);
    nb := nzvc;
    if IDEX.ctrl.EscBand = '1' then
      if r = 0 then nb(2) := '1'; else nb(2) := '0'; end if;
      case IDEX.ctrl.ModoBand is
        when BAND_NZVC => nb(3) := r(15); nb(1) := v; nb(0) := cy;
        when BAND_NZ   => nb(3) := r(15); nb(1) := '0';
        when BAND_ZC   => nb(0) := cy;
        when others    => null;
      end case;
    end if;
    n_nzvc <= nb;
  end process;

  -- Condición de salto (con las banderas actuales)
  with IDEX.ctrl.Salto select
    salta <= nzvc(2)                  when SALTO_BEQ,
             not nzvc(2)              when SALTO_BNE,
             nzvc(3) xor nzvc(1)      when SALTO_BLT,
             '1'                      when SALTO_SIEMPRE,
             '0'                      when others;

  process (clk)
  begin
    if rising_edge(clk) then
      if reset = '1' or exwb_r.Branch = '1' then
        exwb_r <= EXWB_NOP;  fase2 <= '0';
        if reset = '1' then nzvc <= "0000"; end if;
      elsif ocupado = '1' then
        -- EX1 de MUL: productos parciales con los operandos ya anticipados
        p0 <= m0(15 downto 0);
        p1 <= m1;
        fase2  <= '1';
        exwb_r <= EXWB_NOP;                -- burbuja hacia WB
      else
        fase2 <= '0';
        nzvc  <= n_nzvc;
        exwb_r.EscReg <= IDEX.ctrl.EscReg;
        exwb_r.rd     <= IDEX.rd;
        exwb_r.EscMem <= IDEX.ctrl.EscMem;
        exwb_r.DirW   <= IDEX.D3;
        if IDEX.ctrl.SelRes = '1' then exwb_r.DatoW <= a;   -- JAL: enlace = PC+1
        else                           exwb_r.DatoW <= res;
        end if;
        exwb_r.Branch  <= salta;
        exwb_r.Destino <= res;            -- en saltos, la UPA calcula el destino
      end if;
    end if;
  end process;

  EXWB <= exwb_r;
  banderas <= nzvc;

end architecture;
