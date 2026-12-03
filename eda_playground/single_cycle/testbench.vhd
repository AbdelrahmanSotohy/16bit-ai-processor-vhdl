-- Testbench: runs the AI and conventional neuron programs and checks y and the cycle counts
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_cpu is
end tb_cpu;

architecture Behavioral of tb_cpu is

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

    constant NUM_RUNS   : integer := 6;
    constant CLK_PERIOD : time    := 10 ns;
    constant MAX_CYCLES : integer := 100;      -- stop even if a program never halts

    -- settings and expected results of each run (see the table at the top)
    type Bool_Array is array (1 to NUM_RUNS) of boolean;
    type Int_Array  is array (1 to NUM_RUNS) of integer;
    type Word_Array is array (1 to NUM_RUNS) of STD_LOGIC_VECTOR(15 downto 0);
    type Byte_Array is array (1 to NUM_RUNS) of STD_LOGIC_VECTOR(7 downto 0);
    type Name_Array is array (1 to NUM_RUNS) of string(1 to 29);

    constant RUN_AI_EN  : Bool_Array := (true, true, true, true, false, false);
    constant RUN_PROG   : Int_Array  := (0, 0, 1, 1, 1, 1);
    constant RUN_TEST   : Int_Array  := (1, 2, 1, 2, 1, 2);
    constant EXP_Y      : Word_Array := (x"0007", x"0000", x"0007", x"0000", x"0007", x"0000");
    constant EXP_CYCLES : Int_Array  := (7, 7, 28, 29, 28, 29);
    constant EXP_HALT   : Int_Array  := (7, 7, 29, 29, 29, 29);   -- halt address
    constant RUN_NAME   : Name_Array := (
        "AI build,   AI program,   T1 ",
        "AI build,   AI program,   T2 ",
        "AI build,   conv program, T1 ",
        "AI build,   conv program, T2 ",
        "base build, conv program, T1 ",
        "base build, conv program, T2 ");

    signal clk      : STD_LOGIC := '0';
    signal reset    : STD_LOGIC := '1';
    signal sim_done : boolean   := false;

    -- what we watch from each processor
    signal PCs   : Byte_Array;
    signal Mem3s : Word_Array;

begin

    -- one processor per run, each with its own generics
    RUNS: for k in 1 to NUM_RUNS generate
        DUT: cpu_top
            generic map (
                AI_EN     => RUN_AI_EN(k),
                PROG_SEL  => RUN_PROG(k),
                TEST_CASE => RUN_TEST(k)
            )
            port map (
                clk          => clk,
                reset        => reset,
                PC_Out       => PCs(k),
                Instr_Out    => open,
                RegWrite_Out => open,
                WriteReg_Out => open,
                WBData_Out   => open,
                ALU_Out      => open,
                AI_Out       => open,
                Mem3_Out     => Mem3s(k)
            );
    end generate;

    -- 10 ns clock that stops once the checks are done
    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    -- reset, run until every processor halts, then check and print a summary
    stimulus: process
        variable prev_pc  : Byte_Array;
        variable halted   : Bool_Array := (others => false);
        variable cycles   : Int_Array  := (others => 0);
        variable all_done : boolean;
        variable errors   : integer := 0;
        variable ok       : boolean;
    begin
        -- reset for two clock periods, release it on a falling edge
        reset <= '1';
        wait for CLK_PERIOD * 2;
        wait until falling_edge(clk);
        reset <= '0';

        -- run until every processor has reached its halt instruction
        for cycle in 1 to MAX_CYCLES loop
            prev_pc := PCs;
            wait until rising_edge(clk);
            wait for 1 ns;
            all_done := true;
            for k in 1 to NUM_RUNS loop
                if not halted(k) then
                    if PCs(k) = prev_pc(k) then
                        -- halt found: the PC did not move, so this edge ran the J to itself
                        halted(k) := true;
                        cycles(k) := cycle - 1;
                    else
                        all_done := false;
                    end if;
                end if;
            end loop;
            exit when all_done;
        end loop;

        -- compare each run with its expected y, cycle count and halt address
        report "==================== tb_cpu SUMMARY ====================";
        for k in 1 to NUM_RUNS loop
            ok := halted(k)
                  and cycles(k) = EXP_CYCLES(k)
                  and to_integer(unsigned(PCs(k))) = EXP_HALT(k)
                  and Mem3s(k) = EXP_Y(k);
            if ok then
                report "Run " & integer'image(k) & " (" & RUN_NAME(k) & "): " &
                       "mem[3] = " & integer'image(to_integer(signed(Mem3s(k)))) &
                       ", cycles to halt = " & integer'image(cycles(k)) &
                       ", halt at PC " & integer'image(to_integer(unsigned(PCs(k)))) &
                       "  PASS";
            else
                report "Run " & integer'image(k) & " (" & RUN_NAME(k) & "): " &
                       "mem[3] = " & integer'image(to_integer(signed(Mem3s(k)))) &
                       " (expected " & integer'image(to_integer(signed(EXP_Y(k)))) & ")" &
                       ", cycles to halt = " & integer'image(cycles(k)) &
                       " (expected " & integer'image(EXP_CYCLES(k)) & ")" &
                       ", PC = " & integer'image(to_integer(unsigned(PCs(k)))) &
                       ", halted = " & boolean'image(halted(k)) &
                       "  FAIL" severity error;
                errors := errors + 1;
            end if;
        end loop;

        if errors = 0 then
            report "tb_cpu: ALL TESTS PASSED";
        else
            report "tb_cpu: " & integer'image(errors) & " RUN(S) FAILED" severity error;
        end if;
        report "=========================================================";

        sim_done <= true;
        wait;
    end process;

end Behavioral;
