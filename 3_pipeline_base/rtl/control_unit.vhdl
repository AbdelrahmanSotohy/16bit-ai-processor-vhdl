-- Control unit: turns the 4-bit opcode into all the control signals
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity control_unit is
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
end control_unit;

architecture Behavioral of control_unit is
begin

    process(Opcode)
    begin
        -- start with everything 0, so each case only sets its 1s (and no latches)
        RegWrite <= '0';
        RegSrc   <= '0';
        ALUSrc   <= '0';
        ALUOp    <= "000";
        MemRead  <= '0';
        MemWrite <= '0';
        WBSel    <= "00";
        AIOp     <= "00";
        Branch   <= '0';
        Jump     <= '0';

        case Opcode is
            when "0000" =>              -- ADD
                RegWrite <= '1';  ALUOp <= "000";
            when "0001" =>              -- SUB
                RegWrite <= '1';  ALUOp <= "001";
            when "0010" =>              -- AND
                RegWrite <= '1';  ALUOp <= "101";
            when "0011" =>              -- SLT
                RegWrite <= '1';  ALUOp <= "110";
            when "0100" =>              -- ADDI
                RegWrite <= '1';  ALUSrc <= '1';  ALUOp <= "000";
            when "0101" =>              -- SLL
                RegWrite <= '1';  ALUSrc <= '1';  ALUOp <= "011";
            when "0110" =>              -- SRA
                RegWrite <= '1';  ALUSrc <= '1';  ALUOp <= "100";
            when "0111" =>              -- MUL
                RegWrite <= '1';  ALUOp <= "010";
            when "1000" =>              -- LOAD
                RegWrite <= '1';  MemRead <= '1';  WBSel <= "01";
            when "1001" =>              -- STORE, Rd is the data to store
                RegSrc <= '1';  MemWrite <= '1';
            when "1010" =>              -- BEQ, subtract and let PC-select check Zero
                RegSrc <= '1';  ALUOp <= "001";  Branch <= '1';
            when "1011" =>              -- J
                Jump <= '1';
            when "1100" =>              -- VADD
                RegWrite <= '1';  WBSel <= "10";  AIOp <= "00";
            when "1101" =>              -- DOT
                RegWrite <= '1';  WBSel <= "10";  AIOp <= "01";
            when "1110" =>              -- RELU
                RegWrite <= '1';  WBSel <= "10";  AIOp <= "10";
            when "1111" =>              -- VRELU (proposed)
                RegWrite <= '1';  WBSel <= "10";  AIOp <= "11";
            when others =>              -- only reached for 'U' or 'X' in simulation,
                null;                   -- so keep the all-0 defaults
        end case;
    end process;

end Behavioral;
