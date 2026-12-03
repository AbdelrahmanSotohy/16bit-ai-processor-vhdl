-- Unit test of the AI unit
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_ai_unit is
end tb_ai_unit;

architecture Behavioral of tb_ai_unit is

    -- the block under test
    component ai_unit
        Port (
            A      : in  STD_LOGIC_VECTOR(15 downto 0);
            B      : in  STD_LOGIC_VECTOR(15 downto 0);
            AIOp   : in  STD_LOGIC_VECTOR(1 downto 0);
            Result : out STD_LOGIC_VECTOR(15 downto 0)
        );
    end component;

    signal A, B   : STD_LOGIC_VECTOR(15 downto 0) := x"0000";
    signal AIOp   : STD_LOGIC_VECTOR(1 downto 0) := "00";
    signal Result : STD_LOGIC_VECTOR(15 downto 0);

    type Test_Vector is record
        op  : STD_LOGIC_VECTOR(1 downto 0);
        a   : STD_LOGIC_VECTOR(15 downto 0);
        b   : STD_LOGIC_VECTOR(15 downto 0);
        res : STD_LOGIC_VECTOR(15 downto 0);
    end record;
    type Test_Array is array (natural range <>) of Test_Vector;

    constant TESTS : Test_Array := (
        -- VADD (elements V3 V2 V1 V0)
        ("00", x"1234", x"1111", x"2345"),   -- simple, no wrap
        ("00", x"0700", x"0300", x"0A00"),   -- 7+3 = A in V2, V3 stays 0
        ("00", x"00F0", x"0010", x"0000"),   -- F+1 wraps to 0, no carry into V2
        ("00", x"3E12", x"3E12", x"6C24"),   -- E+E = 1C -> C, V3 is 3+3 = 6
        ("00", x"FFFF", x"1111", x"0000"),   -- every element wraps
        -- DOT (signed 4-bit elements)
        ("01", x"3E12", x"21D4", x"0009"),   -- test 1: 3*2 + -2*1 + 1*-3 + 2*4 = 9
        ("01", x"3E12", x"F32E", x"FFF5"),   -- test 2: 3*-1 + -2*3 + 1*2 + 2*-2 = -11
        ("01", x"8888", x"8888", x"0100"),   -- (-8*-8)*4 = 256 (largest)
        ("01", x"8888", x"7777", x"FF20"),   -- (-8*7)*4 = -224
        ("01", x"1111", x"0000", x"0000"),   -- times zero
        ("01", x"0001", x"000F", x"FFFF"),   -- 1 * -1 = -1
        -- RELU (whole 16-bit value)
        ("10", x"0007", x"0000", x"0007"),   -- positive passes
        ("10", x"FFF5", x"0000", x"0000"),   -- negative -> 0
        ("10", x"0000", x"0000", x"0000"),   -- zero stays 0
        ("10", x"7FFF", x"0000", x"7FFF"),   -- largest positive
        ("10", x"8000", x"0000", x"0000"),   -- most negative
        -- VRELU (proposed), per element
        ("11", x"3E12", x"0000", x"3012"),   -- V2 (E = -2) cleared
        ("11", x"F7F7", x"0000", x"0707"),   -- V3 and V1 cleared
        ("11", x"8000", x"0000", x"0000"),   -- -8 cleared
        ("11", x"7070", x"0000", x"7070")    -- positive and zero elements are kept
    );

begin

    -- AI unit wired to the test signals
    DUT: ai_unit
        port map (A => A, B => B, AIOp => AIOp, Result => Result);

    -- apply each vector and compare the result
    stimulus: process
        variable errors : integer := 0;
    begin
        for i in TESTS'range loop
            AIOp <= TESTS(i).op;
            A    <= TESTS(i).a;
            B    <= TESTS(i).b;
            wait for 10 ns;
            if Result /= TESTS(i).res then
                report "FAIL test " & integer'image(i) &
                       ": AIOp=" & integer'image(to_integer(unsigned(TESTS(i).op))) &
                       " result=" & integer'image(to_integer(signed(Result))) &
                       " expected=" & integer'image(to_integer(signed(TESTS(i).res)))
                       severity error;
                errors := errors + 1;
            else
                report "PASS test " & integer'image(i) &
                       ": AIOp=" & integer'image(to_integer(unsigned(TESTS(i).op))) &
                       " result=" & integer'image(to_integer(signed(Result)));
            end if;
        end loop;

        if errors = 0 then
            report "tb_ai_unit: ALL TESTS PASSED";
        else
            report "tb_ai_unit: " & integer'image(errors) & " TEST(S) FAILED" severity error;
        end if;
        wait;
    end process;

end Behavioral;
