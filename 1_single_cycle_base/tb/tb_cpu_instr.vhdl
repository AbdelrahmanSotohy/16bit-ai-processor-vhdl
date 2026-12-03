-- Testbench: runs the instruction-test program and checks every instruction cycle by cycle
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_cpu_instr is
    Generic (
        AI_EN : boolean := false       -- false = base processor, true = with the AI unit
    );
end tb_cpu_instr;

architecture Behavioral of tb_cpu_instr is

    -- the processor under test
    component cpu_top
        Generic (
            AI_EN     : boolean := true;
            PROG_SEL  : integer := 0;
            TEST_CASE : integer := 1
        );
        Port (
            clk          : in  STD_LOGIC;
            reset        : in  STD_LOGIC;
            PC_Out       : out STD_LOGIC_VECTOR(7 downto 0);
            Instr_Out    : out STD_LOGIC_VECTOR(15 downto 0);
            RegWrite_Out : out STD_LOGIC;
            WriteReg_Out : out STD_LOGIC_VECTOR(2 downto 0);
            WBData_Out   : out STD_LOGIC_VECTOR(15 downto 0);
            ALU_Out      : out STD_LOGIC_VECTOR(15 downto 0);
            AI_Out       : out STD_LOGIC_VECTOR(15 downto 0);
            Mem3_Out     : out STD_LOGIC_VECTOR(15 downto 0)
        );
    end component;

    signal clk          : STD_LOGIC := '0';
    signal reset        : STD_LOGIC := '1';
    signal sim_done     : boolean   := false;
    signal PC_Out       : STD_LOGIC_VECTOR(7 downto 0);
    signal Instr_Out    : STD_LOGIC_VECTOR(15 downto 0);
    signal RegWrite_Out : STD_LOGIC;
    signal WriteReg_Out : STD_LOGIC_VECTOR(2 downto 0);
    signal WBData_Out   : STD_LOGIC_VECTOR(15 downto 0);
    signal ALU_Out      : STD_LOGIC_VECTOR(15 downto 0);
    signal AI_Out       : STD_LOGIC_VECTOR(15 downto 0);
    signal Mem3_Out     : STD_LOGIC_VECTOR(15 downto 0);

    constant CLK_PERIOD : time := 10 ns;

    -- one expected step: PC, RegWrite, Rd, value, name, and whether it comes from the AI unit
    type Step is record
        pc   : STD_LOGIC_VECTOR(7 downto 0);
        rw   : STD_LOGIC;
        reg  : STD_LOGIC_VECTOR(2 downto 0);
        data : STD_LOGIC_VECTOR(15 downto 0);
        ai   : boolean;
        name : string(1 to 22);
    end record;
    type Step_Array is array (natural range <>) of Step;

    -- generated with tools/instr_test.py (reference model of the ISA)
    constant TRACE : Step_Array := (
        (x"00", '1', "001", x"3E12", false, "LOAD  R1, 0           "),
        (x"01", '1', "010", x"21D4", false, "LOAD  R2, 1           "),
        (x"02", '1', "011", x"FFFB", false, "ADDI  R3, R0, -5      "),
        (x"03", '1', "100", x"0007", false, "ADDI  R4, R0, 7       "),
        (x"04", '1', "101", x"0002", false, "ADD   R5, R3, R4      "),
        (x"05", '1', "110", x"FFF4", false, "SUB   R6, R3, R4      "),
        (x"06", '1', "111", x"2010", false, "AND   R7, R1, R2      "),
        (x"07", '1', "101", x"0001", false, "SLT   R5, R3, R4 (T)  "),
        (x"08", '1', "101", x"0000", false, "SLT   R5, R4, R3 (F)  "),
        (x"09", '1', "110", x"FFDD", false, "MUL   R6, R3, R4      "),
        (x"0A", '1', "111", x"E000", false, "SLL   R7, R4, 13      "),
        (x"0B", '1', "111", x"FE00", false, "SRA   R7, R7, 4 (neg) "),
        (x"0C", '1', "101", x"0003", false, "SRA   R5, R4, 1 (pos) "),
        (x"0D", '1', "101", x"6C24", true,  "VADD  R5, R1, R1      "),
        (x"0E", '1', "110", x"0009", true,  "DOT   R6, R1, R2      "),
        (x"0F", '1', "111", x"0000", true,  "RELU  R7, R3 (neg)    "),
        (x"10", '1', "111", x"0007", true,  "RELU  R7, R4 (pos)    "),
        (x"11", '1', "101", x"3012", true,  "VRELU R5, R1          "),
        (x"12", '0', "110", x"0000", false, "STORE R6, 3           "),
        (x"13", '1', "111", x"0009", true,  "LOAD  R7, 3           "),
        (x"14", '1', "000", x"000E", false, "ADD   R0, R4, R4      "),
        (x"15", '1', "101", x"0000", false, "ADD   R5, R0, R0      "),
        (x"16", '0', "100", x"0000", false, "BEQ   R4,R3 not taken "),
        (x"17", '0', "111", x"0000", false, "BEQ   R7,R6 taken     "),
        (x"1A", '0', "000", x"0000", false, "J     28              "),
        (x"1C", '1', "101", x"FFE0", false, "ADDI  R5, R0, -32     "),
        (x"1D", '1', "101", x"FFFF", false, "ADDI  R5, R5, 31      "),
        (x"1E", '0', "000", x"0000", false, "J     30 (halt)       ")
    );

begin

    -- instruction test program with test 1 data
    DUT: cpu_top
        generic map (
            AI_EN     => AI_EN,
            PROG_SEL  => 2,
            TEST_CASE => 1
        )
        port map (
            clk          => clk,
            reset        => reset,
            PC_Out       => PC_Out,
            Instr_Out    => Instr_Out,
            RegWrite_Out => RegWrite_Out,
            WriteReg_Out => WriteReg_Out,
            WBData_Out   => WBData_Out,
            ALU_Out      => ALU_Out,
            AI_Out       => AI_Out,
            Mem3_Out     => Mem3_Out
        );

    -- clock that stops when the test is finished
    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    -- walk through TRACE one cycle at a time, then check the halt and mem[3]
    stimulus: process
        variable errors   : integer := 0;
        variable exp_data : STD_LOGIC_VECTOR(15 downto 0);
        variable ok       : boolean;
    begin
        reset <= '1';
        wait for CLK_PERIOD * 2;
        wait until falling_edge(clk);
        reset <= '0';

        for i in TRACE'range loop
            -- look in the middle of the cycle, when everything has settled
            wait for 1 ns;

            -- in the base build, AI instructions write back 0
            if TRACE(i).ai and not AI_EN then
                exp_data := x"0000";
            else
                exp_data := TRACE(i).data;
            end if;

            ok := PC_Out = TRACE(i).pc and RegWrite_Out = TRACE(i).rw;
            if TRACE(i).rw = '1' then
                ok := ok and WriteReg_Out = TRACE(i).reg and WBData_Out = exp_data;
            end if;

            if ok and TRACE(i).rw = '1' then
                report "PASS PC " & integer'image(to_integer(unsigned(PC_Out))) &
                       "  " & TRACE(i).name & " -> R" &
                       integer'image(to_integer(unsigned(WriteReg_Out))) & " = " &
                       integer'image(to_integer(signed(WBData_Out)));
            elsif ok then
                report "PASS PC " & integer'image(to_integer(unsigned(PC_Out))) &
                       "  " & TRACE(i).name & " (no register write)";
            else
                report "FAIL step " & integer'image(i) & " " & TRACE(i).name &
                       ": PC = " & integer'image(to_integer(unsigned(PC_Out))) &
                       " (exp " & integer'image(to_integer(unsigned(TRACE(i).pc))) & ")" &
                       ", RegWrite = " & std_logic'image(RegWrite_Out) &
                       ", R" & integer'image(to_integer(unsigned(WriteReg_Out))) &
                       " = " & integer'image(to_integer(signed(WBData_Out))) &
                       " (exp " & integer'image(to_integer(signed(exp_data))) & ")"
                       severity error;
                errors := errors + 1;
            end if;

            wait until falling_edge(clk);   -- next instruction
        end loop;

        -- after the halt the PC must stay at 30, and mem[3] = 9 from STORE
        wait until falling_edge(clk);
        if PC_Out /= x"1E" then
            report "FAIL processor did not stay at the halt (PC = " &
                   integer'image(to_integer(unsigned(PC_Out))) & ")" severity error;
            errors := errors + 1;
        else
            report "PASS PC stays at 30 (halt)";
        end if;

        if (AI_EN and Mem3_Out /= x"0009") or (not AI_EN and Mem3_Out /= x"0000") then
            report "FAIL mem[3] = " & integer'image(to_integer(signed(Mem3_Out)))
                   severity error;
            errors := errors + 1;
        else
            report "PASS mem[3] = " & integer'image(to_integer(signed(Mem3_Out))) &
                   " (STORE R6, 3)";
        end if;

        if errors = 0 then
            report "tb_cpu_instr (AI_EN = " & boolean'image(AI_EN) & "): ALL TESTS PASSED";
        else
            report "tb_cpu_instr (AI_EN = " & boolean'image(AI_EN) & "): " &
                   integer'image(errors) & " TEST(S) FAILED" severity error;
        end if;
        sim_done <= true;
        wait;
    end process;

end Behavioral;
