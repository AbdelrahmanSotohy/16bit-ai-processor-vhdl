-- AI unit: VADD, DOT, RELU and VRELU on four signed 4-bit elements per register
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity ai_unit is
    Port (
        A      : in  STD_LOGIC_VECTOR(15 downto 0);   -- Rs
        B      : in  STD_LOGIC_VECTOR(15 downto 0);   -- Rt
        AIOp   : in  STD_LOGIC_VECTOR(1 downto 0);
        Result : out STD_LOGIC_VECTOR(15 downto 0)
    );
end ai_unit;

architecture Behavioral of ai_unit is

    -- VADD: four separate 4-bit adders
    signal Sum0, Sum1, Sum2, Sum3 : unsigned(3 downto 0);
    signal VADD_Res : STD_LOGIC_VECTOR(15 downto 0);

    -- DOT: four 4x4 signed products (8 bits each) and the adder tree
    signal P0, P1, P2, P3 : signed(7 downto 0);
    signal Level1_A : signed(15 downto 0);            -- P0 + P1
    signal Level1_B : signed(15 downto 0);            -- P2 + P3
    signal DOT_Res  : STD_LOGIC_VECTOR(15 downto 0);  -- Level1_A + Level1_B

    signal RELU_Res  : STD_LOGIC_VECTOR(15 downto 0);
    signal VRELU_Res : STD_LOGIC_VECTOR(15 downto 0);

begin

    -- VADD: four separate 4-bit adds, each element wraps around on its own
    Sum0 <= unsigned(A(3 downto 0))   + unsigned(B(3 downto 0));
    Sum1 <= unsigned(A(7 downto 4))   + unsigned(B(7 downto 4));
    Sum2 <= unsigned(A(11 downto 8))  + unsigned(B(11 downto 8));
    Sum3 <= unsigned(A(15 downto 12)) + unsigned(B(15 downto 12));
    VADD_Res <= std_logic_vector(Sum3) & std_logic_vector(Sum2) &
                std_logic_vector(Sum1) & std_logic_vector(Sum0);

    -- DOT: multiply V0..V3 of A and B as signed 4-bit numbers
    P0 <= signed(A(3 downto 0))   * signed(B(3 downto 0));
    P1 <= signed(A(7 downto 4))   * signed(B(7 downto 4));
    P2 <= signed(A(11 downto 8))  * signed(B(11 downto 8));
    P3 <= signed(A(15 downto 12)) * signed(B(15 downto 12));

    -- adder tree level 1. resize() on a signed value sign-extends it to 16 bits.
    Level1_A <= resize(P0, 16) + resize(P1, 16);
    Level1_B <= resize(P2, 16) + resize(P3, 16);
    -- level 2 gives the dot product (at most 4 x 64 = 256, so it always fits)
    DOT_Res  <= std_logic_vector(Level1_A + Level1_B);

    -- RELU on the whole 16-bit value: the sign bit alone decides
    RELU_Res <= x"0000" when A(15) = '1' else A;

    -- VRELU (proposed): each element checks its own sign bit (15, 11, 7, 3)
    VRELU_Res(15 downto 12) <= "0000" when A(15) = '1' else A(15 downto 12);
    VRELU_Res(11 downto 8)  <= "0000" when A(11) = '1' else A(11 downto 8);
    VRELU_Res(7 downto 4)   <= "0000" when A(7)  = '1' else A(7 downto 4);
    VRELU_Res(3 downto 0)   <= "0000" when A(3)  = '1' else A(3 downto 0);

    -- output mux, AIOp picks one of the four results
    with AIOp select
        Result <= VADD_Res  when "00",
                  DOT_Res   when "01",
                  RELU_Res  when "10",
                  VRELU_Res when "11",
                  x"0000"   when others;   -- only reached for 'U' or 'X' in simulation

end Behavioral;
