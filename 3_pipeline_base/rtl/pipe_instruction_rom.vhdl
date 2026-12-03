-- Instruction memory for the pipeline: the same programs plus a hazard test
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity pipe_instruction_rom is
    Generic (
        PROG_SEL : integer := 0                       -- which program is stored
    );
    Port (
        Address     : in  STD_LOGIC_VECTOR(7 downto 0);   -- PC
        Instruction : out STD_LOGIC_VECTOR(15 downto 0)
    );
end pipe_instruction_rom;

architecture Behavioral of pipe_instruction_rom is

    type ROM_Type is array (0 to 255) of STD_LOGIC_VECTOR(15 downto 0);

    -- AI program: the neuron y = ReLU(w . x + b) in 7 instructions
    constant AI_PROGRAM : ROM_Type := (
        0 => x"8200",   -- LOAD  R1, 0       R1 = weights (packed)
        1 => x"8401",   -- LOAD  R2, 1       R2 = inputs  (packed)
        2 => x"8602",   -- LOAD  R3, 2       R3 = bias
        3 => x"D850",   -- DOT   R4, R1, R2  R4 = w . x
        4 => x"0918",   -- ADD   R4, R4, R3  R4 = w . x + b
        5 => x"EB00",   -- RELU  R5, R4      R5 = max(0, R4)
        6 => x"9A03",   -- STORE R5, 3       mem[3] = y
        7 => x"B038",   -- J     7           halt
        others => x"0000"
    );

    -- Conventional program: the same neuron with scalar instructions only
    constant CONV_PROGRAM : ROM_Type := (
        0  => x"8200",  -- LOAD  R1, 0
        1  => x"8401",  -- LOAD  R2, 1
        2  => x"8602",  -- LOAD  R3, 2
        3  => x"684C",  -- SRA   R4, R1, 12   V3 of w
        4  => x"6A8C",  -- SRA   R5, R2, 12   V3 of x
        5  => x"7D28",  -- MUL   R6, R4, R5   sum = w3 * x3
        6  => x"5844",  -- SLL   R4, R1, 4
        7  => x"690C",  -- SRA   R4, R4, 12   V2 of w
        8  => x"5A84",  -- SLL   R5, R2, 4
        9  => x"6B4C",  -- SRA   R5, R5, 12   V2 of x
        10 => x"7928",  -- MUL   R4, R4, R5
        11 => x"0DA0",  -- ADD   R6, R6, R4   sum += w2 * x2
        12 => x"5848",  -- SLL   R4, R1, 8
        13 => x"690C",  -- SRA   R4, R4, 12   V1 of w
        14 => x"5A88",  -- SLL   R5, R2, 8
        15 => x"6B4C",  -- SRA   R5, R5, 12   V1 of x
        16 => x"7928",  -- MUL   R4, R4, R5
        17 => x"0DA0",  -- ADD   R6, R6, R4   sum += w1 * x1
        18 => x"584C",  -- SLL   R4, R1, 12
        19 => x"690C",  -- SRA   R4, R4, 12   V0 of w
        20 => x"5A8C",  -- SLL   R5, R2, 12
        21 => x"6B4C",  -- SRA   R5, R5, 12   V0 of x
        22 => x"7928",  -- MUL   R4, R4, R5
        23 => x"0DA0",  -- ADD   R6, R6, R4   sum += w0 * x0
        24 => x"0D98",  -- ADD   R6, R6, R3   sum += b
        25 => x"3F80",  -- SLT   R7, R6, R0   R7 = 1 if sum < 0
        26 => x"AE1C",  -- BEQ   R7, R0, 28   sum >= 0 -> skip the clear
        27 => x"0C00",  -- ADD   R6, R0, R0   sum < 0  -> y = 0
        28 => x"9C03",  -- STORE R6, 3        mem[3] = y
        29 => x"B0E8",  -- J     29           halt
        others => x"0000"
    );

    -- Instruction test: every instruction at least once, run with test 1 data
    constant TEST_PROGRAM : ROM_Type := (
        0  => x"8200",  -- LOAD  R1, 0        R1 = 3E12
        1  => x"8401",  -- LOAD  R2, 1        R2 = 21D4
        2  => x"463B",  -- ADDI  R3, R0, -5   R3 = FFFB (negative imm)
        3  => x"4807",  -- ADDI  R4, R0, 7    R4 = 0007
        4  => x"0AE0",  -- ADD   R5, R3, R4   R5 = 0002
        5  => x"1CE0",  -- SUB   R6, R3, R4   R6 = FFF4 (-12)
        6  => x"2E50",  -- AND   R7, R1, R2   R7 = 2010
        7  => x"3AE0",  -- SLT   R5, R3, R4   R5 = 1 (-5 < 7)
        8  => x"3B18",  -- SLT   R5, R4, R3   R5 = 0
        9  => x"7CE0",  -- MUL   R6, R3, R4   R6 = FFDD (-35)
        10 => x"5F0D",  -- SLL   R7, R4, 13   R7 = E000
        11 => x"6FC4",  -- SRA   R7, R7, 4    R7 = FE00 (sign kept)
        12 => x"6B01",  -- SRA   R5, R4, 1    R5 = 0003
        13 => x"CA48",  -- VADD  R5, R1, R1   R5 = 6C24 (V2: E+E wraps to C)
        14 => x"DC50",  -- DOT   R6, R1, R2   R6 = 0009
        15 => x"EEC0",  -- RELU  R7, R3       R7 = 0000 (negative input)
        16 => x"EF00",  -- RELU  R7, R4       R7 = 0007 (positive input)
        17 => x"FA40",  -- VRELU R5, R1       R5 = 3012 (V2 is negative, cleared)
        18 => x"9C03",  -- STORE R6, 3        mem[3] = 0009
        19 => x"8E03",  -- LOAD  R7, 3        R7 = 0009
        20 => x"0120",  -- ADD   R0, R4, R4   write to R0 is ignored
        21 => x"0A00",  -- ADD   R5, R0, R0   R5 = 0000 (R0 still 0)
        22 => x"A8DE",  -- BEQ   R4, R3, 30   7 /= -5 -> not taken
        23 => x"AF9A",  -- BEQ   R7, R6, 26   9 = 9   -> taken
        24 => x"4A01",  -- ADDI  R5, R0, 1    (skipped)
        25 => x"4A02",  -- ADDI  R5, R0, 2    (skipped)
        26 => x"B0E0",  -- J     28
        27 => x"4A03",  -- ADDI  R5, R0, 3    (skipped)
        28 => x"4A20",  -- ADDI  R5, R0, -32  R5 = FFE0 (smallest imm)
        29 => x"4B5F",  -- ADDI  R5, R5, 31   R5 = FFFF
        30 => x"B0F0",  -- J     30           halt
        others => x"0000"
    );

    -- Hazard test for the pipeline, run with test 1 data
    constant HAZARD_PROGRAM : ROM_Type := (
        0  => x"8200",  -- LOAD  R1, 0        R1 = 3E12
        1  => x"0448",  -- ADD   R2, R1, R1   load-use -> 1 stall, R2 = 7C24
        2  => x"4605",  -- ADDI  R3, R0, 5    R3 = 5
        3  => x"46C1",  -- ADDI  R3, R3, 1    forward EX/MEM, R3 = 6
        4  => x"46C1",  -- ADDI  R3, R3, 1    EX/MEM wins over MEM/WB, R3 = 7
        5  => x"00D8",  -- ADD   R0, R3, R3   write to R0: ignored, never forwarded
        6  => x"0818",  -- ADD   R4, R0, R3   R4 = 7 (R0 must read 0)
        7  => x"8A01",  -- LOAD  R5, 1        R5 = 21D4
        8  => x"9A04",  -- STORE R5, 4        load-use on store data -> 1 stall
        9  => x"8C04",  -- LOAD  R6, 4        R6 = 21D4 (reads what STORE wrote)
        10 => x"DE70",  -- DOT   R7, R1, R6   load-use -> 1 stall, R7 = 9
        11 => x"AF0E",  -- BEQ   R7, R4, 14   9 /= 7 -> not taken
        12 => x"4FFE",  -- ADDI  R7, R7, -2   R7 = 7
        13 => x"AF10",  -- BEQ   R7, R4, 16   7 = 7 -> taken, flush 2
        14 => x"4401",  -- ADDI  R2, R0, 1    (flushed)
        15 => x"4402",  -- ADDI  R2, R0, 2    (flushed)
        16 => x"B090",  -- J     18           flush 1
        17 => x"4403",  -- ADDI  R2, R0, 3    (flushed)
        18 => x"9E03",  -- STORE R7, 3        mem[3] = 7
        19 => x"B098",  -- J     19           halt
        others => x"0000"
    );

    -- pick the program once, from PROG_SEL
    function select_program(sel : integer) return ROM_Type is
    begin
        if sel = 1 then
            return CONV_PROGRAM;
        elsif sel = 2 then
            return TEST_PROGRAM;
        elsif sel = 3 then
            return HAZARD_PROGRAM;
        else
            return AI_PROGRAM;
        end if;
    end function;

    constant ROM : ROM_Type := select_program(PROG_SEL);

begin

    -- read with no clock
    Instruction <= ROM(to_integer(unsigned(Address)));

end Behavioral;
