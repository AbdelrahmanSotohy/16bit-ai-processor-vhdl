-- Testbench: checks the pipeline finishes instructions in order with the right register writes
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_pipeline_trace is
    Generic (
        PROG_SEL : integer := 3
    );
end tb_pipeline_trace;

architecture Behavioral of tb_pipeline_trace is

    -- the pipelined processor under test
    component cpu_pipeline
        Generic (
            AI_EN     : boolean := true;
            PROG_SEL  : integer := 0;
            TEST_CASE : integer := 1
        );
        Port (
            clk             : in  STD_LOGIC;
            reset           : in  STD_LOGIC;
            PC_Out          : out STD_LOGIC_VECTOR(7 downto 0);
            ID_PC_Out       : out STD_LOGIC_VECTOR(7 downto 0);
            WB_Valid_Out    : out STD_LOGIC;
            WB_PC_Out       : out STD_LOGIC_VECTOR(7 downto 0);
            WB_RegWrite_Out : out STD_LOGIC;
            WB_Reg_Out      : out STD_LOGIC_VECTOR(2 downto 0);
            WB_Data_Out     : out STD_LOGIC_VECTOR(15 downto 0);
            Stall_Out       : out STD_LOGIC;
            BranchFlush_Out : out STD_LOGIC;
            JumpFlush_Out   : out STD_LOGIC;
            Mem3_Out        : out STD_LOGIC_VECTOR(15 downto 0)
        );
    end component;

    signal clk      : STD_LOGIC := '0';
    signal reset    : STD_LOGIC := '1';
    signal sim_done : boolean   := false;
    signal WB_Valid, WB_RegWrite, Stall : STD_LOGIC;
    signal WB_PC    : STD_LOGIC_VECTOR(7 downto 0);
    signal WB_Reg   : STD_LOGIC_VECTOR(2 downto 0);
    signal WB_Data  : STD_LOGIC_VECTOR(15 downto 0);
    signal Mem3     : STD_LOGIC_VECTOR(15 downto 0);

    constant CLK_PERIOD : time := 10 ns;

    type Step is record
        pc   : STD_LOGIC_VECTOR(7 downto 0);
        rw   : STD_LOGIC;
        reg  : STD_LOGIC_VECTOR(2 downto 0);
        data : STD_LOGIC_VECTOR(15 downto 0);
    end record;
    type Step_Array is array (natural range <>) of Step;

    -- instruction test (PROG_SEL = 2), ends with the halt J 30
    constant TRACE_INSTR : Step_Array := (
        (x"00", '1', "001", x"3E12"), (x"01", '1', "010", x"21D4"),
        (x"02", '1', "011", x"FFFB"), (x"03", '1', "100", x"0007"),
        (x"04", '1', "101", x"0002"), (x"05", '1', "110", x"FFF4"),
        (x"06", '1', "111", x"2010"), (x"07", '1', "101", x"0001"),
        (x"08", '1', "101", x"0000"), (x"09", '1', "110", x"FFDD"),
        (x"0A", '1', "111", x"E000"), (x"0B", '1', "111", x"FE00"),
        (x"0C", '1', "101", x"0003"), (x"0D", '1', "101", x"6C24"),
        (x"0E", '1', "110", x"0009"), (x"0F", '1', "111", x"0000"),
        (x"10", '1', "111", x"0007"), (x"11", '1', "101", x"3012"),
        (x"12", '0', "110", x"0000"), (x"13", '1', "111", x"0009"),
        (x"14", '1', "000", x"000E"), (x"15", '1', "101", x"0000"),
        (x"16", '0', "100", x"0000"), (x"17", '0', "111", x"0000"),
        (x"1A", '0', "000", x"0000"), (x"1C", '1', "101", x"FFE0"),
        (x"1D", '1', "101", x"FFFF"), (x"1E", '0', "000", x"0000")
    );

    -- hazard test (PROG_SEL = 3), ends with the halt J 19
    constant TRACE_HAZARD : Step_Array := (
        (x"00", '1', "001", x"3E12"),   -- LOAD  R1, 0
        (x"01", '1', "010", x"7C24"),   -- ADD   R2, R1, R1   (after 1 stall)
        (x"02", '1', "011", x"0005"),   -- ADDI  R3, R0, 5
        (x"03", '1', "011", x"0006"),   -- ADDI  R3, R3, 1
        (x"04", '1', "011", x"0007"),   -- ADDI  R3, R3, 1
        (x"05", '1', "000", x"000E"),   -- ADD   R0, R3, R3   (ignored)
        (x"06", '1', "100", x"0007"),   -- ADD   R4, R0, R3
        (x"07", '1', "101", x"21D4"),   -- LOAD  R5, 1
        (x"08", '0', "101", x"0000"),   -- STORE R5, 4        (after 1 stall)
        (x"09", '1', "110", x"21D4"),   -- LOAD  R6, 4
        (x"0A", '1', "111", x"0009"),   -- DOT   R7, R1, R6   (after 1 stall)
        (x"0B", '0', "111", x"0000"),   -- BEQ   not taken
        (x"0C", '1', "111", x"0007"),   -- ADDI  R7, R7, -2
        (x"0D", '0', "111", x"0000"),   -- BEQ   taken
        (x"10", '0', "000", x"0000"),   -- J     18
        (x"12", '0', "111", x"0000"),   -- STORE R7, 3
        (x"13", '0', "000", x"0000")    -- J     19 (halt)
    );

    -- pick the expected trace for the program being tested
    function get_trace(sel : integer) return Step_Array is
    begin
        if sel = 2 then
            return TRACE_INSTR;
        else
            return TRACE_HAZARD;
        end if;
    end function;

    constant TRACE : Step_Array := get_trace(PROG_SEL);

    -- what mem[3] should hold at the end
    function exp_mem3(sel : integer) return STD_LOGIC_VECTOR is
    begin
        if sel = 2 then return x"0009"; else return x"0007"; end if;
    end function;

begin

    -- AI build, test 1 data
    DUT: cpu_pipeline
        generic map ( AI_EN => true, PROG_SEL => PROG_SEL, TEST_CASE => 1 )
        port map (
            clk             => clk,
            reset           => reset,
            PC_Out          => open,
            ID_PC_Out       => open,
            WB_Valid_Out    => WB_Valid,
            WB_PC_Out       => WB_PC,
            WB_RegWrite_Out => WB_RegWrite,
            WB_Reg_Out      => WB_Reg,
            WB_Data_Out     => WB_Data,
            Stall_Out       => Stall,
            BranchFlush_Out => open,
            JumpFlush_Out   => open,
            Mem3_Out        => Mem3
        );

    -- clock that stops when the test is finished
    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    -- every time a real instruction reaches WB, compare it with the next trace step
    stimulus: process
        variable idx    : integer := 0;
        variable errors : integer := 0;
        variable ok     : boolean;
    begin
        reset <= '1';
        wait for CLK_PERIOD * 2;
        wait until falling_edge(clk);
        reset <= '0';

        for cycle in 1 to 200 loop
            wait for 1 ns;
            if WB_Valid = '1' and idx <= TRACE'high then
                ok := WB_PC = TRACE(idx).pc and WB_RegWrite = TRACE(idx).rw;
                if TRACE(idx).rw = '1' then
                    ok := ok and WB_Reg = TRACE(idx).reg and WB_Data = TRACE(idx).data;
                end if;
                if ok then
                    report "PASS cycle " & integer'image(cycle) & ": PC " &
                           integer'image(to_integer(unsigned(WB_PC))) & " retired" &
                           ", RegWrite = " & std_logic'image(WB_RegWrite) &
                           ", R" & integer'image(to_integer(unsigned(WB_Reg))) &
                           " = " & integer'image(to_integer(signed(WB_Data)));
                else
                    report "FAIL cycle " & integer'image(cycle) & ": PC " &
                           integer'image(to_integer(unsigned(WB_PC))) &
                           " (exp " & integer'image(to_integer(unsigned(TRACE(idx).pc))) & ")" &
                           ", R" & integer'image(to_integer(unsigned(WB_Reg))) &
                           " = " & integer'image(to_integer(signed(WB_Data))) &
                           " (exp R" & integer'image(to_integer(unsigned(TRACE(idx).reg))) &
                           " = " & integer'image(to_integer(signed(TRACE(idx).data))) & ")"
                           severity error;
                    errors := errors + 1;
                end if;
                idx := idx + 1;
            end if;
            exit when idx > TRACE'high;
            wait until falling_edge(clk);
        end loop;

        if idx <= TRACE'high then
            report "FAIL only " & integer'image(idx) & " instructions retired" severity error;
            errors := errors + 1;
        end if;

        wait until falling_edge(clk);
        if Mem3 /= exp_mem3(PROG_SEL) then
            report "FAIL mem[3] = " & integer'image(to_integer(signed(Mem3))) severity error;
            errors := errors + 1;
        else
            report "PASS mem[3] = " & integer'image(to_integer(signed(Mem3)));
        end if;

        if errors = 0 then
            report "tb_pipeline_trace (PROG_SEL = " & integer'image(PROG_SEL) &
                   "): ALL TESTS PASSED";
        else
            report "tb_pipeline_trace (PROG_SEL = " & integer'image(PROG_SEL) & "): " &
                   integer'image(errors) & " TEST(S) FAILED" severity error;
        end if;
        sim_done <= true;
        wait;
    end process;

end Behavioral;
