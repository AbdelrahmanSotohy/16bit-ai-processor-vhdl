-- Unit test of the register file
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_register_file is
end tb_register_file;

architecture Behavioral of tb_register_file is

    -- the block under test
    component register_file
        Port (
            clk        : in  STD_LOGIC;
            reset      : in  STD_LOGIC;
            RegWrite   : in  STD_LOGIC;
            ReadReg1   : in  STD_LOGIC_VECTOR(2 downto 0);
            ReadReg2   : in  STD_LOGIC_VECTOR(2 downto 0);
            WriteReg   : in  STD_LOGIC_VECTOR(2 downto 0);
            WriteData  : in  STD_LOGIC_VECTOR(15 downto 0);
            ReadData1  : out STD_LOGIC_VECTOR(15 downto 0);
            ReadData2  : out STD_LOGIC_VECTOR(15 downto 0)
        );
    end component;

    signal clk       : STD_LOGIC := '0';
    signal reset     : STD_LOGIC := '1';
    signal RegWrite  : STD_LOGIC := '0';
    signal ReadReg1  : STD_LOGIC_VECTOR(2 downto 0) := "000";
    signal ReadReg2  : STD_LOGIC_VECTOR(2 downto 0) := "000";
    signal WriteReg  : STD_LOGIC_VECTOR(2 downto 0) := "000";
    signal WriteData : STD_LOGIC_VECTOR(15 downto 0) := x"0000";
    signal ReadData1 : STD_LOGIC_VECTOR(15 downto 0);
    signal ReadData2 : STD_LOGIC_VECTOR(15 downto 0);

    constant CLK_PERIOD : time := 10 ns;
    signal sim_done : boolean := false;

begin

    -- connect the register file to the test signals
    DUT: register_file
        port map (
            clk       => clk,
            reset     => reset,
            RegWrite  => RegWrite,
            ReadReg1  => ReadReg1,
            ReadReg2  => ReadReg2,
            WriteReg  => WriteReg,
            WriteData => WriteData,
            ReadData1 => ReadData1,
            ReadData2 => ReadData2
        );

    -- clock that stops when the test is finished
    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    -- each numbered step below checks one behaviour
    stimulus: process
        variable errors : integer := 0;

        -- write one register on the next rising edge
        procedure write_reg(r : in integer; d : in STD_LOGIC_VECTOR(15 downto 0)) is
        begin
            wait until falling_edge(clk);
            RegWrite  <= '1';
            WriteReg  <= std_logic_vector(to_unsigned(r, 3));
            WriteData <= d;
            wait until rising_edge(clk);
            wait for 1 ns;
            RegWrite  <= '0';
        end procedure;

        -- read register r on port 1 and port 2 and compare
        procedure check_reg(r : in integer; exp : in STD_LOGIC_VECTOR(15 downto 0);
                            msg : in string) is
        begin
            ReadReg1 <= std_logic_vector(to_unsigned(r, 3));
            ReadReg2 <= std_logic_vector(to_unsigned(r, 3));
            wait for 1 ns;
            if ReadData1 /= exp or ReadData2 /= exp then
                report "FAIL " & msg & ": R" & integer'image(r) &
                       " port1=" & integer'image(to_integer(unsigned(ReadData1))) &
                       " port2=" & integer'image(to_integer(unsigned(ReadData2))) &
                       " expected " & integer'image(to_integer(unsigned(exp)))
                       severity error;
                errors := errors + 1;
            else
                report "PASS " & msg & ": R" & integer'image(r);
            end if;
        end procedure;

    begin
        -- 1. reset
        reset <= '1';
        wait for CLK_PERIOD * 2;
        reset <= '0';
        for r in 0 to 7 loop
            check_reg(r, x"0000", "after reset");
        end loop;

        -- 2. write a different value into R1..R7, read back
        for r in 1 to 7 loop
            write_reg(r, std_logic_vector(to_unsigned(r * 4369, 16)));   -- 0x1111 * r
        end loop;
        for r in 1 to 7 loop
            check_reg(r, std_logic_vector(to_unsigned(r * 4369, 16)), "write/read");
        end loop;

        -- 3. two different registers on the two ports at the same time
        ReadReg1 <= "010";
        ReadReg2 <= "101";
        wait for 1 ns;
        if ReadData1 /= x"2222" or ReadData2 /= x"5555" then
            report "FAIL two ports read different registers" severity error;
            errors := errors + 1;
        else
            report "PASS two ports read R2 and R5 together";
        end if;

        -- 4. RegWrite = '0' must not change anything
        wait until falling_edge(clk);
        WriteReg  <= "011";
        WriteData <= x"ABCD";
        RegWrite  <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        check_reg(3, x"3333", "RegWrite=0 keeps old value");

        -- 5. R0 ignores writes and reads 0
        write_reg(0, x"FFFF");
        check_reg(0, x"0000", "R0 hardwired to 0");

        -- 6. negative value
        write_reg(6, x"8001");
        check_reg(6, x"8001", "negative value");

        -- 7. reset again clears everything
        reset <= '1';
        wait for 1 ns;
        reset <= '0';
        for r in 0 to 7 loop
            check_reg(r, x"0000", "second reset");
        end loop;

        if errors = 0 then
            report "tb_register_file: ALL TESTS PASSED";
        else
            report "tb_register_file: " & integer'image(errors) & " TEST(S) FAILED"
                severity error;
        end if;
        sim_done <= true;
        wait;
    end process;

end Behavioral;
