-- Testbench: runs this version's program on the pipeline with test 1 and test 2 data, checks y, cycles, stalls and flushes
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_pipeline is
    Generic (
        AI_EN    : boolean := false;   -- false = base processor, true = with the AI unit
        PROG_SEL : integer := 1        -- 0 = AI program, 1 = conventional program
    );
end tb_pipeline;

architecture Behavioral of tb_pipeline is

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

    constant NUM_RUNS   : integer := 2;
    constant CLK_PERIOD : time    := 10 ns;
    constant MAX_CYCLES : integer := 200;

    type Bool_Array is array (1 to NUM_RUNS) of boolean;
    type Int_Array  is array (1 to NUM_RUNS) of integer;
    type Word_Array is array (1 to NUM_RUNS) of STD_LOGIC_VECTOR(15 downto 0);
    type Byte_Array is array (1 to NUM_RUNS) of STD_LOGIC_VECTOR(7 downto 0);
    type Bit_Array  is array (1 to NUM_RUNS) of STD_LOGIC;
    type Name_Array is array (1 to NUM_RUNS) of string(1 to 30);

    -- expected values: first list for the AI program (PROG_SEL = 0), second for the conventional one
    function pick(sel : integer; ai_prog, conv_prog : Int_Array) return Int_Array is
    begin
        if sel = 0 then return ai_prog; else return conv_prog; end if;
    end function;

    constant RUN_AI_EN   : Bool_Array := (AI_EN, AI_EN);
    constant RUN_PROG    : Int_Array  := (PROG_SEL, PROG_SEL);
    constant RUN_TEST    : Int_Array  := (1, 2);
    constant HALT_PC     : Int_Array  := pick(PROG_SEL, (7, 7), (29, 29));
    constant EXP_Y       : Word_Array := (x"0007", x"0000");
    constant EXP_CYCLES  : Int_Array  := pick(PROG_SEL, (11, 11), (34, 33));
    constant EXP_RETIRED : Int_Array  := pick(PROG_SEL, (7, 7), (28, 29));
    constant EXP_STALLS  : Int_Array  := (0, 0);
    constant EXP_BUBBLES : Int_Array  := pick(PROG_SEL, (0, 0), (2, 0));
    constant RUN_NAME    : Name_Array := ("test 1 data, expected y = 7   ", "test 2 data, expected y = 0   ");

    signal clk      : STD_LOGIC := '0';
    signal reset    : STD_LOGIC := '1';
    signal sim_done : boolean   := false;

    signal ID_PCs, WB_PCs           : Byte_Array;
    signal WB_Valids, Stalls        : Bit_Array;
    signal BranchFlushes, JumpFlushes : Bit_Array;
    signal Mem3s                    : Word_Array;

begin

    -- one processor per run, each with its own generics
    RUNS: for k in 1 to NUM_RUNS generate
        DUT: cpu_pipeline
            generic map (
                AI_EN     => RUN_AI_EN(k),
                PROG_SEL  => RUN_PROG(k),
                TEST_CASE => RUN_TEST(k)
            )
            port map (
                clk             => clk,
                reset           => reset,
                PC_Out          => open,
                ID_PC_Out       => ID_PCs(k),
                WB_Valid_Out    => WB_Valids(k),
                WB_PC_Out       => WB_PCs(k),
                WB_RegWrite_Out => open,
                WB_Reg_Out      => open,
                WB_Data_Out     => open,
                Stall_Out       => Stalls(k),
                BranchFlush_Out => BranchFlushes(k),
                JumpFlush_Out   => JumpFlushes(k),
                Mem3_Out        => Mem3s(k)
            );
    end generate;

    -- clock that stops when the test is finished
    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    -- count stalls, flushes and finished instructions every cycle until each run is done
    stimulus: process
        variable done     : Bool_Array := (others => false);
        variable cycles   : Int_Array  := (others => 0);
        variable retired  : Int_Array  := (others => 0);
        variable n_stall  : Int_Array  := (others => 0);
        variable bubbles  : Int_Array  := (others => 0);
        variable all_done : boolean;
        variable errors   : integer := 0;
        variable ok       : boolean;
    begin
        reset <= '1';
        wait for CLK_PERIOD * 2;
        wait until falling_edge(clk);
        reset <= '0';

        -- cycle 1 starts now (PC = 0 is being fetched)
        for cycle in 1 to MAX_CYCLES loop
            wait for 1 ns;                           -- middle of the cycle
            all_done := true;
            for k in 1 to NUM_RUNS loop
                if not done(k) then
                    if Stalls(k) = '1' then
                        n_stall(k) := n_stall(k) + 1;
                    end if;
                    if BranchFlushes(k) = '1' then
                        bubbles(k) := bubbles(k) + 2;
                    end if;
                    if JumpFlushes(k) = '1' and
                       to_integer(unsigned(ID_PCs(k))) /= HALT_PC(k) then
                        bubbles(k) := bubbles(k) + 1;
                    end if;
                    if WB_Valids(k) = '1' then
                        retired(k) := retired(k) + 1;
                        -- done when the instruction just before the halt reaches WB
                        if to_integer(unsigned(WB_PCs(k))) = HALT_PC(k) - 1 then
                            done(k)   := true;
                            cycles(k) := cycle;
                        end if;
                    end if;
                    if not done(k) then
                        all_done := false;
                    end if;
                end if;
            end loop;
            exit when all_done;
            wait until falling_edge(clk);
        end loop;

        -- let the last STOREs settle, then check
        wait until falling_edge(clk);

        report "================== tb_pipeline SUMMARY ==================";
        for k in 1 to NUM_RUNS loop
            ok := done(k) and Mem3s(k) = EXP_Y(k) and cycles(k) = EXP_CYCLES(k)
                  and retired(k) = EXP_RETIRED(k) and n_stall(k) = EXP_STALLS(k)
                  and bubbles(k) = EXP_BUBBLES(k);
            if ok then
                report "Run " & integer'image(k) & " (" & RUN_NAME(k) & "): mem[3] = " &
                       integer'image(to_integer(signed(Mem3s(k)))) &
                       ", cycles = " & integer'image(cycles(k)) &
                       ", instructions = " & integer'image(retired(k)) &
                       ", stalls = " & integer'image(n_stall(k)) &
                       ", flushed = " & integer'image(bubbles(k)) & "  PASS";
            else
                report "Run " & integer'image(k) & " (" & RUN_NAME(k) & "): mem[3] = " &
                       integer'image(to_integer(signed(Mem3s(k)))) &
                       " (exp " & integer'image(to_integer(signed(EXP_Y(k)))) & ")" &
                       ", cycles = " & integer'image(cycles(k)) &
                       " (exp " & integer'image(EXP_CYCLES(k)) & ")" &
                       ", instructions = " & integer'image(retired(k)) &
                       " (exp " & integer'image(EXP_RETIRED(k)) & ")" &
                       ", stalls = " & integer'image(n_stall(k)) &
                       " (exp " & integer'image(EXP_STALLS(k)) & ")" &
                       ", flushed = " & integer'image(bubbles(k)) &
                       " (exp " & integer'image(EXP_BUBBLES(k)) & ")" &
                       ", done = " & boolean'image(done(k)) & "  FAIL" severity error;
                errors := errors + 1;
            end if;
        end loop;

        if errors = 0 then
            report "tb_pipeline: ALL TESTS PASSED";
        else
            report "tb_pipeline: " & integer'image(errors) & " RUN(S) FAILED" severity error;
        end if;
        report "=========================================================";
        sim_done <= true;
        wait;
    end process;

end Behavioral;
