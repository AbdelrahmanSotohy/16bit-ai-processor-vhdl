-- Forwarding unit for the pipeline: picks where each EX operand comes from
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity forwarding_unit is
    Port (
        EX_Rs        : in  STD_LOGIC_VECTOR(2 downto 0);   -- ID/EX.Rs
        EX_R2        : in  STD_LOGIC_VECTOR(2 downto 0);   -- ID/EX.R2
        MEM_RegWrite : in  STD_LOGIC;                      -- EX/MEM.RegWrite
        MEM_Rd       : in  STD_LOGIC_VECTOR(2 downto 0);   -- EX/MEM.Rd
        WB_RegWrite  : in  STD_LOGIC;                      -- MEM/WB.RegWrite
        WB_Rd        : in  STD_LOGIC_VECTOR(2 downto 0);   -- MEM/WB.Rd
        ForwardA     : out STD_LOGIC_VECTOR(1 downto 0);
        ForwardB     : out STD_LOGIC_VECTOR(1 downto 0)
    );
end forwarding_unit;

architecture Behavioral of forwarding_unit is
begin

    -- check EX/MEM first, it holds the newer value. R0 is never forwarded (always 0).
    process(EX_Rs, EX_R2, MEM_RegWrite, MEM_Rd, WB_RegWrite, WB_Rd)
    begin
        -- operand A (Rs)
        if MEM_RegWrite = '1' and MEM_Rd /= "000" and MEM_Rd = EX_Rs then
            ForwardA <= "10";
        elsif WB_RegWrite = '1' and WB_Rd /= "000" and WB_Rd = EX_Rs then
            ForwardA <= "01";
        else
            ForwardA <= "00";
        end if;

        -- operand B (R2 = Rt, or Rd for STORE / BEQ)
        if MEM_RegWrite = '1' and MEM_Rd /= "000" and MEM_Rd = EX_R2 then
            ForwardB <= "10";
        elsif WB_RegWrite = '1' and WB_Rd /= "000" and WB_Rd = EX_R2 then
            ForwardB <= "01";
        else
            ForwardB <= "00";
        end if;
    end process;

end Behavioral;
