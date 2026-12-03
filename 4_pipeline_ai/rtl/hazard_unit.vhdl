-- Hazard unit for the pipeline: stalls one cycle on a load-use hazard
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity hazard_unit is
    Port (
        ID_Opcode  : in  STD_LOGIC_VECTOR(3 downto 0);   -- IF/ID instruction
        ID_Rs      : in  STD_LOGIC_VECTOR(2 downto 0);
        ID_R2      : in  STD_LOGIC_VECTOR(2 downto 0);   -- after the RegSrc mux
        EX_MemRead : in  STD_LOGIC;                      -- ID/EX.MemRead (= LOAD)
        EX_Rd      : in  STD_LOGIC_VECTOR(2 downto 0);   -- ID/EX.Rd
        Stall      : out STD_LOGIC
    );
end hazard_unit;

architecture Behavioral of hazard_unit is

    signal uses_rs : STD_LOGIC;
    signal uses_r2 : STD_LOGIC;

begin

    -- only check registers the instruction really reads (no false stalls)
    with ID_Opcode select
        uses_rs <= '0' when "1000",     -- LOAD, bits 8:6 are part of the address
                   '0' when "1001",     -- STORE, same
                   '0' when "1011",     -- J
                   '1' when others;

    with ID_Opcode select
        uses_r2 <= '1' when "0000",     -- ADD
                   '1' when "0001",     -- SUB
                   '1' when "0010",     -- AND
                   '1' when "0011",     -- SLT
                   '1' when "0111",     -- MUL
                   '1' when "1001",     -- STORE (data = Rd)
                   '1' when "1010",     -- BEQ   (compares Rd)
                   '1' when "1100",     -- VADD
                   '1' when "1101",     -- DOT
                   '0' when others;

    -- stall when a LOAD in EX writes a register the ID instruction reads
    Stall <= '1' when EX_MemRead = '1' and EX_Rd /= "000" and
                      ((uses_rs = '1' and EX_Rd = ID_Rs) or
                       (uses_r2 = '1' and EX_Rd = ID_R2))
             else '0';

end Behavioral;
