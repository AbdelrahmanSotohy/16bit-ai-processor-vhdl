-- Unit test of the instruction ROM and the data RAM
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_memories is
end tb_memories;

architecture Behavioral of tb_memories is

    -- the two blocks under test
    component instruction_rom
        Generic ( PROG_SEL : integer := 0 );
        Port (
            Address     : in  STD_LOGIC_VECTOR(7 downto 0);
            Instruction : out STD_LOGIC_VECTOR(15 downto 0)
        );
    end component;

    component data_ram
        Generic ( TEST_CASE : integer := 1 );
        Port (
            clk       : in  STD_LOGIC;
            MemRead   : in  STD_LOGIC;
            MemWrite  : in  STD_LOGIC;
            Address   : in  STD_LOGIC_VECTOR(8 downto 0);
            WriteData : in  STD_LOGIC_VECTOR(15 downto 0);
            ReadData  : out STD_LOGIC_VECTOR(15 downto 0);
            Mem3      : out STD_LOGIC_VECTOR(15 downto 0)
        );
    end component;

    signal clk       : STD_LOGIC := '0';
    signal sim_done  : boolean := false;
    constant CLK_PERIOD : time := 10 ns;

    -- two ROMs, one with each demo program
    signal ROM_Addr  : STD_LOGIC_VECTOR(7 downto 0) := x"00";
    signal AI_Instr  : STD_LOGIC_VECTOR(15 downto 0);
    signal CV_Instr  : STD_LOGIC_VECTOR(15 downto 0);

    -- RAM test signals
    signal MemRead   : STD_LOGIC := '1';
    signal MemWrite  : STD_LOGIC := '0';
    signal RAM_Addr  : STD_LOGIC_VECTOR(8 downto 0) := (others => '0');
    signal WriteData : STD_LOGIC_VECTOR(15 downto 0) := x"0000";
    signal ReadData  : STD_LOGIC_VECTOR(15 downto 0);
    signal Mem3      : STD_LOGIC_VECTOR(15 downto 0);

    type Word_Array is array (natural range <>) of STD_LOGIC_VECTOR(15 downto 0);
    -- the expected words of both programs (the Phase 1 hex)
    constant AI_HEX : Word_Array(0 to 7) := (
        x"8200", x"8401", x"8602", x"D850", x"0918", x"EB00", x"9A03", x"B038");
    constant CV_HEX : Word_Array(0 to 29) := (
        x"8200", x"8401", x"8602", x"684C", x"6A8C", x"7D28", x"5844", x"690C",
        x"5A84", x"6B4C", x"7928", x"0DA0", x"5848", x"690C", x"5A88", x"6B4C",
        x"7928", x"0DA0", x"584C", x"690C", x"5A8C", x"6B4C", x"7928", x"0DA0",
        x"0D98", x"3F80", x"AE1C", x"0C00", x"9C03", x"B0E8");

begin

    -- ROM with the AI program
    ROM_AI: instruction_rom
        generic map ( PROG_SEL => 0 )
        port map ( Address => ROM_Addr, Instruction => AI_Instr );

    -- ROM with the conventional program
    ROM_CV: instruction_rom
        generic map ( PROG_SEL => 1 )
        port map ( Address => ROM_Addr, Instruction => CV_Instr );

    -- RAM loaded with test 1 data
    RAM: data_ram
        generic map ( TEST_CASE => 1 )
        port map (
            clk       => clk,
            MemRead   => MemRead,
            MemWrite  => MemWrite,
            Address   => RAM_Addr,
            WriteData => WriteData,
            ReadData  => ReadData,
            Mem3      => Mem3
        );

    -- clock that stops when the test is finished
    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    -- ROM checks first, then the RAM read and write checks
    stimulus: process
        variable errors : integer := 0;

        procedure check(ok : in boolean; msg : in string) is
        begin
            if ok then
                report "PASS " & msg;
            else
                report "FAIL " & msg severity error;
                errors := errors + 1;
            end if;
        end procedure;

    begin
        -- ROM: no clock is used at all, the output follows the address
        for i in 0 to 29 loop
            ROM_Addr <= std_logic_vector(to_unsigned(i, 8));
            wait for 1 ns;
            check(CV_Instr = CV_HEX(i), "conv ROM word " & integer'image(i));
            if i <= 7 then
                check(AI_Instr = AI_HEX(i), "AI ROM word " & integer'image(i));
            end if;
        end loop;
        ROM_Addr <= x"FF";
        wait for 1 ns;
        check(AI_Instr = x"0000" and CV_Instr = x"0000", "unused ROM word is NOP");

        -- RAM: the test data is there, and reads need no clock
        wait until falling_edge(clk);
        RAM_Addr <= "000000000";  wait for 1 ns;
        check(ReadData = x"3E12", "RAM[0] = 3E12 (weights)");
        RAM_Addr <= "000000001";  wait for 1 ns;
        check(ReadData = x"21D4", "RAM[1] = 21D4 (inputs)");
        RAM_Addr <= "000000010";  wait for 1 ns;
        check(ReadData = x"FFFE", "RAM[2] = FFFE (bias)");
        check(Mem3 = x"0000", "Mem3 starts at 0");

        -- MemRead = 0 gives 0
        MemRead <= '0';  wait for 1 ns;
        check(ReadData = x"0000", "MemRead = 0 -> ReadData = 0");
        MemRead <= '1';

        -- RAM write: set it up on a falling edge, then check before and after the rising edge
        wait until falling_edge(clk);
        RAM_Addr  <= "000000011";
        WriteData <= x"0007";
        MemWrite  <= '1';
        wait for 2 ns;                       -- still before the rising edge
        check(ReadData = x"0000", "no write before the clock edge");
        wait until rising_edge(clk);
        wait for 1 ns;
        check(ReadData = x"0007", "RAM[3] = 0007 after the clock edge");
        check(Mem3 = x"0007", "Mem3 debug output follows RAM[3]");

        -- MemWrite = 0 must not write
        wait until falling_edge(clk);
        MemWrite  <= '0';
        WriteData <= x"BEEF";
        wait until rising_edge(clk);
        wait for 1 ns;
        check(ReadData = x"0007", "MemWrite = 0 keeps RAM[3]");

        -- highest address
        wait until falling_edge(clk);
        RAM_Addr  <= "111111111";
        WriteData <= x"A5A5";
        MemWrite  <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;
        MemWrite  <= '0';
        check(ReadData = x"A5A5", "RAM[511] write/read");
        RAM_Addr <= "000000000";  wait for 1 ns;
        check(ReadData = x"3E12", "RAM[0] unchanged by other writes");

        if errors = 0 then
            report "tb_memories: ALL TESTS PASSED";
        else
            report "tb_memories: " & integer'image(errors) & " TEST(S) FAILED"
                severity error;
        end if;
        sim_done <= true;
        wait;
    end process;

end Behavioral;
