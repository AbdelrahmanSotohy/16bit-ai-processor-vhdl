-- 16-bit ALU: ADD, SUB, MUL, SLL, SRA, AND and SLT, plus the Zero flag for BEQ
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity alu is
    Port (
        A      : in  STD_LOGIC_VECTOR(15 downto 0);   -- Read data 1 (Rs)
        B      : in  STD_LOGIC_VECTOR(15 downto 0);   -- Read data 2 or the sign-extended imm (ALUSrc)
        ALUOp  : in  STD_LOGIC_VECTOR(2 downto 0);
        Result : out STD_LOGIC_VECTOR(15 downto 0);
        Zero   : out STD_LOGIC
    );
end alu;

architecture Behavioral of alu is

    signal Res     : STD_LOGIC_VECTOR(15 downto 0);
    signal Product : signed(31 downto 0);             -- full 32-bit signed product
    signal ShAmt   : integer range 0 to 15;           -- shifts only use B[3:0], so 0 to 15

begin

    Product <= signed(A) * signed(B);
    ShAmt   <= to_integer(unsigned(B(3 downto 0)));

    -- pick the result for the current ALUOp
    process(A, B, ALUOp, Product, ShAmt)
    begin
        case ALUOp is
            when "000" =>   -- ADD
                Res <= std_logic_vector(signed(A) + signed(B));
            when "001" =>   -- SUB
                Res <= std_logic_vector(signed(A) - signed(B));
            when "010" =>   -- MUL, keep only the low 16 bits
                Res <= std_logic_vector(Product(15 downto 0));
            when "011" =>   -- SLL, zeros come in from the right
                Res <= std_logic_vector(shift_left(unsigned(A), ShAmt));
            when "100" =>   -- SRA, shift_right on a signed value copies the sign bit in
                Res <= std_logic_vector(shift_right(signed(A), ShAmt));
            when "101" =>   -- AND
                Res <= A and B;
            when "110" =>   -- SLT, compared as signed numbers
                if signed(A) < signed(B) then
                    Res <= x"0001";
                else
                    Res <= x"0000";
                end if;
            when others =>  -- 111 is not used
                Res <= x"0000";
        end case;
    end process;

    Result <= Res;
    Zero   <= '1' when Res = x"0000" else '0';

end Behavioral;
