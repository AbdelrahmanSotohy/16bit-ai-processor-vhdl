-- Data memory: 512 words of 16 bits, read without a clock, written on the clock edge
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity data_ram is
    Generic (
        TEST_CASE : integer := 1
    );
    Port (
        clk       : in  STD_LOGIC;
        MemRead   : in  STD_LOGIC;
        MemWrite  : in  STD_LOGIC;
        Address   : in  STD_LOGIC_VECTOR(8 downto 0);    -- instr [8:0]
        WriteData : in  STD_LOGIC_VECTOR(15 downto 0);   -- Read data 2 (Rd)
        ReadData  : out STD_LOGIC_VECTOR(15 downto 0);
        Mem3      : out STD_LOGIC_VECTOR(15 downto 0)    -- always shows mem[3] (y) for the testbench
    );
end data_ram;

architecture Behavioral of data_ram is

    type RAM_Type is array (0 to 511) of STD_LOGIC_VECTOR(15 downto 0);

    -- starting contents for each test case (the neuron's w, x and b)
    function init_ram(tc : integer) return RAM_Type is
        variable mem : RAM_Type := (others => (others => '0'));
    begin
        if tc = 1 then
            mem(0) := x"3E12";   -- weights  w3..w0 = 3, -2, 1, 2
            mem(1) := x"21D4";   -- inputs   x3..x0 = 2, 1, -3, 4
            mem(2) := x"FFFE";   -- bias     b = -2
        elsif tc = 2 then
            mem(0) := x"3E12";   -- weights  w3..w0 = 3, -2, 1, 2
            mem(1) := x"F32E";   -- inputs   x3..x0 = -1, 3, 2, -2
            mem(2) := x"0001";   -- bias     b = 1
        end if;
        return mem;
    end function;

    signal RAM : RAM_Type := init_ram(TEST_CASE);

begin

    -- write on the clock edge
    process(clk)
    begin
        if rising_edge(clk) then
            if MemWrite = '1' then
                RAM(to_integer(unsigned(Address))) <= WriteData;
            end if;
        end if;
    end process;

    -- read without a clock, 0 when MemRead is off
    ReadData <= RAM(to_integer(unsigned(Address))) when MemRead = '1'
                else x"0000";

    Mem3 <= RAM(3);

end Behavioral;
