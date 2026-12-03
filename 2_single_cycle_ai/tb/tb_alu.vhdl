-- Unit test of the ALU
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_alu is
end tb_alu;

architecture Behavioral of tb_alu is

    -- the block under test
    component alu
        Port (
            A      : in  STD_LOGIC_VECTOR(15 downto 0);
            B      : in  STD_LOGIC_VECTOR(15 downto 0);
            ALUOp  : in  STD_LOGIC_VECTOR(2 downto 0);
            Result : out STD_LOGIC_VECTOR(15 downto 0);
            Zero   : out STD_LOGIC
        );
    end component;

    signal A, B   : STD_LOGIC_VECTOR(15 downto 0) := x"0000";
    signal ALUOp  : STD_LOGIC_VECTOR(2 downto 0) := "000";
    signal Result : STD_LOGIC_VECTOR(15 downto 0);
    signal Zero   : STD_LOGIC;

    -- one test vector: operation, A, B, expected result, expected Zero
    type Test_Vector is record
        op   : STD_LOGIC_VECTOR(2 downto 0);
        a    : STD_LOGIC_VECTOR(15 downto 0);
        b    : STD_LOGIC_VECTOR(15 downto 0);
        res  : STD_LOGIC_VECTOR(15 downto 0);
        zero : STD_LOGIC;
    end record;
    type Test_Array is array (natural range <>) of Test_Vector;

    constant TESTS : Test_Array := (
        -- ADD
        ("000", x"0005", x"0003", x"0008", '0'),   --  5 +  3 =  8
        ("000", x"FFFB", x"0003", x"FFFE", '0'),   -- -5 +  3 = -2
        ("000", x"FFFF", x"0001", x"0000", '1'),   -- -1 +  1 =  0 (Zero)
        ("000", x"7FFF", x"0001", x"8000", '0'),   -- overflow wraps
        -- SUB
        ("001", x"0009", x"0009", x"0000", '1'),   --  9 -  9 =  0 (Zero, BEQ)
        ("001", x"0003", x"0007", x"FFFC", '0'),   --  3 -  7 = -4
        ("001", x"FFF6", x"FFFB", x"FFFB", '0'),   -- -10 - -5 = -5
        -- MUL (low 16 bits, signed)
        ("010", x"0007", x"0006", x"002A", '0'),   --  7 *  6 =  42
        ("010", x"FFFB", x"0007", x"FFDD", '0'),   -- -5 *  7 = -35
        ("010", x"FFFE", x"FFFD", x"0006", '0'),   -- -2 * -3 =   6
        ("010", x"0100", x"0100", x"0000", '1'),   -- 256*256 = 65536 -> low 16 bits 0
        ("010", x"0000", x"1234", x"0000", '1'),   --  0 * x  =   0
        -- SLL (shift amount = B[3:0])
        ("011", x"0007", x"000D", x"E000", '0'),   -- 7 << 13
        ("011", x"3E12", x"0004", x"E120", '0'),   -- 3E12 << 4
        ("011", x"1234", x"0000", x"1234", '0'),   -- shift by 0
        ("011", x"0001", x"FFFF", x"8000", '0'),   -- B = -1 -> amount 15
        -- SRA (keeps the sign)
        ("100", x"E000", x"0004", x"FE00", '0'),   -- negative stays negative
        ("100", x"3E12", x"000C", x"0003", '0'),   -- positive: V3 = 3
        ("100", x"E120", x"000C", x"FFFE", '0'),   -- negative V3 = -2
        ("100", x"8000", x"000F", x"FFFF", '0'),   -- shift by 15
        ("100", x"0007", x"0001", x"0003", '0'),
        -- AND
        ("101", x"3E12", x"21D4", x"2010", '0'),
        ("101", x"F0F0", x"0F0F", x"0000", '1'),
        -- SLT (signed)
        ("110", x"FFFB", x"0007", x"0001", '0'),   -- -5 < 7  -> 1
        ("110", x"0007", x"FFFB", x"0000", '1'),   --  7 < -5 -> 0
        ("110", x"0005", x"0005", x"0000", '1'),   --  equal  -> 0
        ("110", x"FFF5", x"0000", x"0001", '0'),   -- -11 < 0 -> 1 (used by conv. program)
        -- unused op 111 -> 0
        ("111", x"1234", x"5678", x"0000", '1')
    );

begin

    -- ALU wired to the test signals
    DUT: alu
        port map (A => A, B => B, ALUOp => ALUOp, Result => Result, Zero => Zero);

    -- apply each vector, wait, and compare Result and Zero
    stimulus: process
        variable errors : integer := 0;
    begin
        for i in TESTS'range loop
            ALUOp <= TESTS(i).op;
            A     <= TESTS(i).a;
            B     <= TESTS(i).b;
            wait for 10 ns;
            if Result /= TESTS(i).res or Zero /= TESTS(i).zero then
                report "FAIL test " & integer'image(i) &
                       ": ALUOp=" & integer'image(to_integer(unsigned(TESTS(i).op))) &
                       " result=" & integer'image(to_integer(signed(Result))) &
                       " expected=" & integer'image(to_integer(signed(TESTS(i).res))) &
                       " zero=" & std_logic'image(Zero)
                       severity error;
                errors := errors + 1;
            else
                report "PASS test " & integer'image(i) &
                       ": ALUOp=" & integer'image(to_integer(unsigned(TESTS(i).op))) &
                       " A=" & integer'image(to_integer(signed(TESTS(i).a))) &
                       " B=" & integer'image(to_integer(signed(TESTS(i).b))) &
                       " result=" & integer'image(to_integer(signed(Result)));
            end if;
        end loop;

        if errors = 0 then
            report "tb_alu: ALL TESTS PASSED";
        else
            report "tb_alu: " & integer'image(errors) & " TEST(S) FAILED" severity error;
        end if;
        wait;
    end process;

end Behavioral;
