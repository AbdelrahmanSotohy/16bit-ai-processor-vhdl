-- 8-bit program counter, reset to 0, loads the next PC on every clock edge
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity program_counter is
    Port (
        clk    : in  STD_LOGIC;
        reset  : in  STD_LOGIC;
        NextPC : in  STD_LOGIC_VECTOR(7 downto 0);
        PC     : out STD_LOGIC_VECTOR(7 downto 0)
    );
end program_counter;

architecture Behavioral of program_counter is

    signal PC_Reg : STD_LOGIC_VECTOR(7 downto 0) := (others => '0');

begin

    -- asynchronous reset to address 0, like the PC in Lab 2
    process(clk, reset)
    begin
        if reset = '1' then
            PC_Reg <= (others => '0');
        elsif rising_edge(clk) then
            PC_Reg <= NextPC;
        end if;
    end process;

    PC <= PC_Reg;

end Behavioral;
