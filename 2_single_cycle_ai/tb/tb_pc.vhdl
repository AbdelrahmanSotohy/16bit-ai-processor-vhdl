-- Unit test of the program counter and the next-PC logic
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_pc is
end tb_pc;

architecture Behavioral of tb_pc is

    -- the two blocks under test
    component program_counter
        Port (
            clk    : in  STD_LOGIC;
            reset  : in  STD_LOGIC;
            NextPC : in  STD_LOGIC_VECTOR(7 downto 0);
            PC     : out STD_LOGIC_VECTOR(7 downto 0)
        );
    end component;

    component pc_select
        Port (
            PC          : in  STD_LOGIC_VECTOR(7 downto 0);
            Instruction : in  STD_LOGIC_VECTOR(15 downto 0);
            Branch      : in  STD_LOGIC;
            Jump        : in  STD_LOGIC;
            Zero        : in  STD_LOGIC;
            PC_Plus1    : out STD_LOGIC_VECTOR(7 downto 0);
            NextPC      : out STD_LOGIC_VECTOR(7 downto 0)
        );
    end component;

    signal clk      : STD_LOGIC := '0';
    signal reset    : STD_LOGIC := '1';
    signal sim_done : boolean := false;
    constant CLK_PERIOD : time := 10 ns;

    -- program counter test
    signal PC_In, PC_Out : STD_LOGIC_VECTOR(7 downto 0) := x"00";

    -- pc_select test
    signal PC          : STD_LOGIC_VECTOR(7 downto 0) := x"00";
    signal Instruction : STD_LOGIC_VECTOR(15 downto 0) := x"0000";
    signal Branch, Jump, Zero : STD_LOGIC := '0';
    signal PC_Plus1, NextPC   : STD_LOGIC_VECTOR(7 downto 0);

begin

    -- PC register on its own
    PCR: program_counter
        port map (clk => clk, reset => reset, NextPC => PC_In, PC => PC_Out);

    -- PC-select on its own (it has no clock)
    PCS: pc_select
        port map (
            PC          => PC,
            Instruction => Instruction,
            Branch      => Branch,
            Jump        => Jump,
            Zero        => Zero,
            PC_Plus1    => PC_Plus1,
            NextPC      => NextPC
        );

    -- clock that stops when the test is finished
    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    -- PC register checks first, then the PC-select cases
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
        -- program_counter
        reset <= '1';
        PC_In <= x"55";
        wait for CLK_PERIOD * 2;
        check(PC_Out = x"00", "PC held at 0 during reset");
        wait until falling_edge(clk);
        reset <= '0';
        wait for 1 ns;
        check(PC_Out = x"00", "PC still 0 before the first edge");
        wait until rising_edge(clk);
        wait for 1 ns;
        check(PC_Out = x"55", "PC loads NextPC on rising edge");
        PC_In <= x"07";
        wait for 2 ns;
        check(PC_Out = x"55", "PC does not change between edges");
        wait until rising_edge(clk);
        wait for 1 ns;
        check(PC_Out = x"07", "PC loads second value");
        reset <= '1';
        wait for 1 ns;
        check(PC_Out = x"00", "asynchronous reset");
        reset <= '0';

        -- pc_select (no clock needed): PC + 1
        PC <= x"05";  Instruction <= x"0000";  Branch <= '0';  Jump <= '0';  Zero <= '0';
        wait for 1 ns;
        check(PC_Plus1 = x"06" and NextPC = x"06", "PC + 1");

        PC <= x"FF";
        wait for 1 ns;
        check(NextPC = x"00", "PC + 1 wraps 255 -> 0");

        -- BEQ R7, R0, 28 (0xAE1C): taken when Zero = 1
        PC <= x"1A";  Instruction <= x"AE1C";  Branch <= '1';  Zero <= '1';
        wait for 1 ns;
        check(NextPC = x"1C", "BEQ taken -> 28");

        -- same BEQ not taken when Zero = 0
        Zero <= '0';
        wait for 1 ns;
        check(NextPC = x"1B", "BEQ not taken -> PC + 1 = 27");

        -- Zero = 1 but not a branch -> PC + 1
        Branch <= '0';  Zero <= '1';
        wait for 1 ns;
        check(NextPC = x"1B", "Zero without Branch -> PC + 1");

        -- J 7 (0xB038)
        PC <= x"07";  Instruction <= x"B038";  Branch <= '0';  Jump <= '1';  Zero <= '0';
        wait for 1 ns;
        check(NextPC = x"07", "J 7 (halt) -> 7");

        -- J 29 (0xB0E8)
        PC <= x"1D";  Instruction <= x"B0E8";
        wait for 1 ns;
        check(NextPC = x"1D", "J 29 (halt) -> 29");

        -- J to a large address uses bits [10:3]: J 200 = 0xB640
        Instruction <= x"B640";
        wait for 1 ns;
        check(NextPC = x"C8", "J 200 uses instr[10:3]");

        -- Jump has priority over a branch
        Branch <= '1';  Zero <= '1';
        wait for 1 ns;
        check(NextPC = x"C8", "Jump has priority over Branch");

        if errors = 0 then
            report "tb_pc: ALL TESTS PASSED";
        else
            report "tb_pc: " & integer'image(errors) & " TEST(S) FAILED" severity error;
        end if;
        sim_done <= true;
        wait;
    end process;

end Behavioral;
