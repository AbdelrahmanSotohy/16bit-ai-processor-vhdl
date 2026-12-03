-- Next-PC logic: picks PC + 1, the BEQ address or the J address
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity pc_select is
    Port (
        PC          : in  STD_LOGIC_VECTOR(7 downto 0);
        Instruction : in  STD_LOGIC_VECTOR(15 downto 0);
        Branch      : in  STD_LOGIC;
        Jump        : in  STD_LOGIC;
        Zero        : in  STD_LOGIC;                     -- from the ALU
        PC_Plus1    : out STD_LOGIC_VECTOR(7 downto 0);
        NextPC      : out STD_LOGIC_VECTOR(7 downto 0)
    );
end pc_select;

architecture Behavioral of pc_select is

    signal PC1       : STD_LOGIC_VECTOR(7 downto 0);
    signal BEQ_Addr  : STD_LOGIC_VECTOR(7 downto 0);
    signal J_Addr    : STD_LOGIC_VECTOR(7 downto 0);
    signal PCSrc     : STD_LOGIC_VECTOR(1 downto 0);   -- 00 PC+1, 01 BEQ, 10 J

begin

    -- PC + 1, wraps from 255 back to 0
    PC1 <= std_logic_vector(unsigned(PC) + 1);

    -- BEQ jumps to an absolute 6-bit address (0 to 63), J takes instr[10:3]
    BEQ_Addr <= "00" & Instruction(5 downto 0);
    J_Addr   <= Instruction(10 downto 3);

    -- Jump wins, then a taken branch (Branch and Zero), otherwise PC + 1
    PCSrc <= "10" when Jump = '1' else
             "01" when (Branch = '1' and Zero = '1') else
             "00";

    -- the PC mux itself
    with PCSrc select
        NextPC <= J_Addr   when "10",
                  BEQ_Addr when "01",
                  PC1      when others;

    PC_Plus1 <= PC1;

end Behavioral;
