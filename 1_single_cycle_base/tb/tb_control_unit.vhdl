-- Unit test of the control unit for all 16 opcodes
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_control_unit is
end tb_control_unit;

architecture Behavioral of tb_control_unit is

    -- the block under test
    component control_unit
        Port (
            Opcode   : in  STD_LOGIC_VECTOR(3 downto 0);
            RegWrite : out STD_LOGIC;
            RegSrc   : out STD_LOGIC;
            ALUSrc   : out STD_LOGIC;
            ALUOp    : out STD_LOGIC_VECTOR(2 downto 0);
            MemRead  : out STD_LOGIC;
            MemWrite : out STD_LOGIC;
            WBSel    : out STD_LOGIC_VECTOR(1 downto 0);
            AIOp     : out STD_LOGIC_VECTOR(1 downto 0);
            Branch   : out STD_LOGIC;
            Jump     : out STD_LOGIC
        );
    end component;

    signal Opcode   : STD_LOGIC_VECTOR(3 downto 0) := "0000";
    signal RegWrite, RegSrc, ALUSrc, MemRead, MemWrite, Branch, Jump : STD_LOGIC;
    signal ALUOp    : STD_LOGIC_VECTOR(2 downto 0);
    signal WBSel    : STD_LOGIC_VECTOR(1 downto 0);
    signal AIOp     : STD_LOGIC_VECTOR(1 downto 0);
    signal Actual   : STD_LOGIC_VECTOR(13 downto 0);

    type Row_Array  is array (0 to 15) of STD_LOGIC_VECTOR(13 downto 0);
    type Name_Array is array (0 to 15) of string(1 to 5);

    --                  RW RS AS ALUOp MR MW WB  AI  Br J
    constant EXPECTED : Row_Array := (
        0  => "1" & "0" & "0" & "000" & "0" & "0" & "00" & "00" & "0" & "0",  -- ADD
        1  => "1" & "0" & "0" & "001" & "0" & "0" & "00" & "00" & "0" & "0",  -- SUB
        2  => "1" & "0" & "0" & "101" & "0" & "0" & "00" & "00" & "0" & "0",  -- AND
        3  => "1" & "0" & "0" & "110" & "0" & "0" & "00" & "00" & "0" & "0",  -- SLT
        4  => "1" & "0" & "1" & "000" & "0" & "0" & "00" & "00" & "0" & "0",  -- ADDI
        5  => "1" & "0" & "1" & "011" & "0" & "0" & "00" & "00" & "0" & "0",  -- SLL
        6  => "1" & "0" & "1" & "100" & "0" & "0" & "00" & "00" & "0" & "0",  -- SRA
        7  => "1" & "0" & "0" & "010" & "0" & "0" & "00" & "00" & "0" & "0",  -- MUL
        8  => "1" & "0" & "0" & "000" & "1" & "0" & "01" & "00" & "0" & "0",  -- LOAD
        9  => "0" & "1" & "0" & "000" & "0" & "1" & "00" & "00" & "0" & "0",  -- STORE
        10 => "0" & "1" & "0" & "001" & "0" & "0" & "00" & "00" & "1" & "0",  -- BEQ
        11 => "0" & "0" & "0" & "000" & "0" & "0" & "00" & "00" & "0" & "1",  -- J
        12 => "1" & "0" & "0" & "000" & "0" & "0" & "10" & "00" & "0" & "0",  -- VADD
        13 => "1" & "0" & "0" & "000" & "0" & "0" & "10" & "01" & "0" & "0",  -- DOT
        14 => "1" & "0" & "0" & "000" & "0" & "0" & "10" & "10" & "0" & "0",  -- RELU
        15 => "1" & "0" & "0" & "000" & "0" & "0" & "10" & "11" & "0" & "0"   -- VRELU (proposed)
    );

    constant NAMES : Name_Array := (
        "ADD  ", "SUB  ", "AND  ", "SLT  ", "ADDI ", "SLL  ", "SRA  ", "MUL  ",
        "LOAD ", "STORE", "BEQ  ", "J    ", "VADD ", "DOT  ", "RELU ", "VRELU"
    );

    -- turn a vector into a '0'/'1' string so a FAIL message shows the bits
    function to_bits(v : STD_LOGIC_VECTOR) return string is
        variable s : string(1 to v'length);
        variable k : integer := 1;
    begin
        for i in v'range loop
            if v(i) = '1' then s(k) := '1'; else s(k) := '0'; end if;
            k := k + 1;
        end loop;
        return s;
    end function;

begin

    -- control unit wired to the test signals
    DUT: control_unit
        port map (
            Opcode   => Opcode,
            RegWrite => RegWrite,
            RegSrc   => RegSrc,
            ALUSrc   => ALUSrc,
            ALUOp    => ALUOp,
            MemRead  => MemRead,
            MemWrite => MemWrite,
            WBSel    => WBSel,
            AIOp     => AIOp,
            Branch   => Branch,
            Jump     => Jump
        );

    Actual <= RegWrite & RegSrc & ALUSrc & ALUOp & MemRead & MemWrite &
              WBSel & AIOp & Branch & Jump;

    -- try every opcode and compare all 14 outputs with its row
    stimulus: process
        variable errors : integer := 0;
    begin
        for op in 0 to 15 loop
            Opcode <= std_logic_vector(to_unsigned(op, 4));
            wait for 10 ns;
            if Actual /= EXPECTED(op) then
                report "FAIL " & NAMES(op) & ": got " & to_bits(Actual) &
                       " expected " & to_bits(EXPECTED(op)) severity error;
                errors := errors + 1;
            else
                report "PASS " & NAMES(op) & ": " & to_bits(Actual);
            end if;
        end loop;

        if errors = 0 then
            report "tb_control_unit: ALL TESTS PASSED";
        else
            report "tb_control_unit: " & integer'image(errors) & " TEST(S) FAILED"
                severity error;
        end if;
        wait;
    end process;

end Behavioral;
