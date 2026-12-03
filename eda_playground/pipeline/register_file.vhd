-- Register file: 8 registers of 16 bits, 2 read ports, 1 write port, R0 always 0
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity register_file is
    Port (
        clk        : in  STD_LOGIC;
        reset      : in  STD_LOGIC;
        RegWrite   : in  STD_LOGIC;                      -- 1 = write WriteData into WriteReg
        ReadReg1   : in  STD_LOGIC_VECTOR(2 downto 0);   -- Rs (instr [8:6])
        ReadReg2   : in  STD_LOGIC_VECTOR(2 downto 0);   -- Rt or Rd, picked by the RegSrc mux
        WriteReg   : in  STD_LOGIC_VECTOR(2 downto 0);   -- Rd (instr [11:9])
        WriteData  : in  STD_LOGIC_VECTOR(15 downto 0);  -- from the write-back mux
        ReadData1  : out STD_LOGIC_VECTOR(15 downto 0);
        ReadData2  : out STD_LOGIC_VECTOR(15 downto 0)
    );
end register_file;

architecture Behavioral of register_file is

    type Reg_Array is array (0 to 7) of STD_LOGIC_VECTOR(15 downto 0);
    signal Regs : Reg_Array := (others => (others => '0'));

begin

    -- Write port. Reset clears every register (asynchronous, like the Lab 2 PC).
    process(clk, reset)
    begin
        if reset = '1' then
            Regs <= (others => (others => '0'));
        elsif rising_edge(clk) then
            -- R0 is always zero, so ignore writes to it
            if RegWrite = '1' and WriteReg /= "000" then
                Regs(to_integer(unsigned(WriteReg))) <= WriteData;
            end if;
        end if;
    end process;

    -- Read ports, no clock needed. Reading R0 always gives 0.
    ReadData1 <= (others => '0') when ReadReg1 = "000"
                 else Regs(to_integer(unsigned(ReadReg1)));

    ReadData2 <= (others => '0') when ReadReg2 = "000"
                 else Regs(to_integer(unsigned(ReadReg2)));

end Behavioral;
