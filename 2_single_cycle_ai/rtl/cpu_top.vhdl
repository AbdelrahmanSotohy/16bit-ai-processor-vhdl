-- Single-cycle 16-bit AI processor: connects all the modules together
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity cpu_top is
    Generic (
        AI_EN     : boolean := true;
        PROG_SEL  : integer := 0;
        TEST_CASE : integer := 1
    );
    Port (
        clk          : in  STD_LOGIC;
        reset        : in  STD_LOGIC;
        -- debug outputs, only so the testbench and waveforms can see inside
        PC_Out       : out STD_LOGIC_VECTOR(7 downto 0);    -- current PC
        Instr_Out    : out STD_LOGIC_VECTOR(15 downto 0);   -- current instruction
        RegWrite_Out : out STD_LOGIC;                       -- register write this cycle
        WriteReg_Out : out STD_LOGIC_VECTOR(2 downto 0);    -- which register
        WBData_Out   : out STD_LOGIC_VECTOR(15 downto 0);   -- value written back
        ALU_Out      : out STD_LOGIC_VECTOR(15 downto 0);   -- ALU result
        AI_Out       : out STD_LOGIC_VECTOR(15 downto 0);   -- AI unit result
        Mem3_Out     : out STD_LOGIC_VECTOR(15 downto 0)    -- mem[3], the neuron result y
    );
end cpu_top;

architecture Structural of cpu_top is

    -- 8-bit PC register
    component program_counter
        Port (
            clk    : in  STD_LOGIC;
            reset  : in  STD_LOGIC;
            NextPC : in  STD_LOGIC_VECTOR(7 downto 0);
            PC     : out STD_LOGIC_VECTOR(7 downto 0)
        );
    end component;

    -- PC + 1, BEQ and J targets, and the PC mux
    component pc_select
        Port (
            PC          : in  STD_LOGIC_VECTOR(7 downto 0);
            Instruction : in  STD_LOGIC_VECTOR(15 downto 0);
            Branch      : in  STD_LOGIC;
            Jump        : in  STD_LOGIC;
            Zero        : in  STD_LOGIC;
            PC_Plus1    : out STD_LOGIC_VECTOR(7 downto 0);
            NextPC      : out STD_LOGIC_VECTOR(7 downto 0)
        );
    end component;

    -- program memory (ROM)
    component instruction_rom
        Generic ( PROG_SEL : integer := 0 );
        Port (
            Address     : in  STD_LOGIC_VECTOR(7 downto 0);
            Instruction : out STD_LOGIC_VECTOR(15 downto 0)
        );
    end component;

    -- main decoder: opcode in, control signals out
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

    -- R0-R7, two reads and one write
    component register_file
        Port (
            clk        : in  STD_LOGIC;
            reset      : in  STD_LOGIC;
            RegWrite   : in  STD_LOGIC;
            ReadReg1   : in  STD_LOGIC_VECTOR(2 downto 0);
            ReadReg2   : in  STD_LOGIC_VECTOR(2 downto 0);
            WriteReg   : in  STD_LOGIC_VECTOR(2 downto 0);
            WriteData  : in  STD_LOGIC_VECTOR(15 downto 0);
            ReadData1  : out STD_LOGIC_VECTOR(15 downto 0);
            ReadData2  : out STD_LOGIC_VECTOR(15 downto 0)
        );
    end component;

    -- scalar ALU with the Zero flag
    component alu
        Port (
            A      : in  STD_LOGIC_VECTOR(15 downto 0);
            B      : in  STD_LOGIC_VECTOR(15 downto 0);
            ALUOp  : in  STD_LOGIC_VECTOR(2 downto 0);
            Result : out STD_LOGIC_VECTOR(15 downto 0);
            Zero   : out STD_LOGIC
        );
    end component;

    -- VADD, DOT, RELU, VRELU (proposed) on four 4-bit elements
    component ai_unit
        Port (
            A      : in  STD_LOGIC_VECTOR(15 downto 0);
            B      : in  STD_LOGIC_VECTOR(15 downto 0);
            AIOp   : in  STD_LOGIC_VECTOR(1 downto 0);
            Result : out STD_LOGIC_VECTOR(15 downto 0)
        );
    end component;

    -- data memory (RAM)
    component data_ram
        Generic ( TEST_CASE : integer := 1 );
        Port (
            clk       : in  STD_LOGIC;
            MemRead   : in  STD_LOGIC;
            MemWrite  : in  STD_LOGIC;
            Address   : in  STD_LOGIC_VECTOR(8 downto 0);
            WriteData : in  STD_LOGIC_VECTOR(15 downto 0);
            ReadData  : out STD_LOGIC_VECTOR(15 downto 0);
            Mem3      : out STD_LOGIC_VECTOR(15 downto 0)
        );
    end component;

    -- PC
    signal pc        : STD_LOGIC_VECTOR(7 downto 0);
    signal pc_plus1  : STD_LOGIC_VECTOR(7 downto 0);
    signal next_pc   : STD_LOGIC_VECTOR(7 downto 0);

    -- the instruction and its fields
    signal instr     : STD_LOGIC_VECTOR(15 downto 0);
    signal opcode    : STD_LOGIC_VECTOR(3 downto 0);    -- [15:12]
    signal rd        : STD_LOGIC_VECTOR(2 downto 0);    -- [11:9]
    signal rs        : STD_LOGIC_VECTOR(2 downto 0);    -- [8:6]
    signal rt        : STD_LOGIC_VECTOR(2 downto 0);    -- [5:3]
    signal imm6      : STD_LOGIC_VECTOR(5 downto 0);    -- [5:0]
    signal mem_addr  : STD_LOGIC_VECTOR(8 downto 0);    -- [8:0]

    -- control signals
    signal reg_write : STD_LOGIC;
    signal reg_src   : STD_LOGIC;
    signal alu_src   : STD_LOGIC;
    signal alu_op    : STD_LOGIC_VECTOR(2 downto 0);
    signal mem_read  : STD_LOGIC;
    signal mem_write : STD_LOGIC;
    signal wb_sel    : STD_LOGIC_VECTOR(1 downto 0);
    signal ai_op     : STD_LOGIC_VECTOR(1 downto 0);
    signal branch    : STD_LOGIC;
    signal jump      : STD_LOGIC;

    -- register file
    signal read_reg2  : STD_LOGIC_VECTOR(2 downto 0);   -- output of RegSrc mux
    signal read_data1 : STD_LOGIC_VECTOR(15 downto 0);
    signal read_data2 : STD_LOGIC_VECTOR(15 downto 0);
    signal wb_data    : STD_LOGIC_VECTOR(15 downto 0);  -- output of write-back mux

    -- ALU, AI unit and memory
    signal imm_ext    : STD_LOGIC_VECTOR(15 downto 0);  -- sign-extended imm
    signal alu_b      : STD_LOGIC_VECTOR(15 downto 0);  -- output of ALUSrc mux
    signal alu_result : STD_LOGIC_VECTOR(15 downto 0);
    signal alu_zero   : STD_LOGIC;
    signal ai_result  : STD_LOGIC_VECTOR(15 downto 0);
    signal mem_data   : STD_LOGIC_VECTOR(15 downto 0);
    signal mem3       : STD_LOGIC_VECTOR(15 downto 0);

    -- for Quartus only: "keep" stops synthesis trimming the hardware down to one program
    attribute keep : boolean;
    attribute keep of instr : signal is true;

begin

    -- PC register and the next-PC logic
    PC_Reg: program_counter
        port map (
            clk    => clk,
            reset  => reset,
            NextPC => next_pc,
            PC     => pc
        );

    -- PCSel: J target, BEQ target (Branch and Zero) or PC + 1
    PC_Sel: pc_select
        port map (
            PC          => pc,
            Instruction => instr,
            Branch      => branch,
            Jump        => jump,
            Zero        => alu_zero,
            PC_Plus1    => pc_plus1,
            NextPC      => next_pc
        );

    -- fetch the instruction at the PC
    IMem: instruction_rom
        generic map ( PROG_SEL => PROG_SEL )
        port map (
            Address     => pc,
            Instruction => instr
        );

    -- split the instruction into its fields (our "instruction register" is only wires)
    opcode   <= instr(15 downto 12);
    rd       <= instr(11 downto 9);
    rs       <= instr(8 downto 6);
    rt       <= instr(5 downto 3);
    imm6     <= instr(5 downto 0);
    mem_addr <= instr(8 downto 0);

    -- decode the opcode
    CU: control_unit
        port map (
            Opcode   => opcode,
            RegWrite => reg_write,
            RegSrc   => reg_src,
            ALUSrc   => alu_src,
            ALUOp    => alu_op,
            MemRead  => mem_read,
            MemWrite => mem_write,
            WBSel    => wb_sel,
            AIOp     => ai_op,
            Branch   => branch,
            Jump     => jump
        );

    -- RegSrc mux on read register 2: 0 = Rt, 1 = Rd (STORE and BEQ need Rd)
    read_reg2 <= rd when reg_src = '1' else rt;

    -- read Rs and Rt/Rd, write Rd at the end of the cycle
    RF: register_file
        port map (
            clk       => clk,
            reset     => reset,
            RegWrite  => reg_write,
            ReadReg1  => rs,
            ReadReg2  => read_reg2,
            WriteReg  => rd,
            WriteData => wb_data,
            ReadData1 => read_data1,
            ReadData2 => read_data2
        );

    -- sign-extend: copy imm[5] into the top 10 bits
    imm_ext <= std_logic_vector(resize(signed(imm6), 16));

    -- ALUSrc mux: 0 = Read data 2, 1 = the immediate (ADDI, SLL, SRA)
    alu_b <= imm_ext when alu_src = '1' else read_data2;

    -- ALU, its Zero flag goes to PC-select for BEQ
    ALU_Unit: alu
        port map (
            A      => read_data1,
            B      => alu_b,
            ALUOp  => alu_op,
            Result => alu_result,
            Zero   => alu_zero
        );

    -- AI unit, only built when AI_EN = true. It sees the same two registers as the ALU.
    AI_Gen: if AI_EN generate
        AI: ai_unit
            port map (
                A      => read_data1,
                B      => read_data2,
                AIOp   => ai_op,
                Result => ai_result
            );
    end generate;

    -- base processor: no AI hardware, AI instructions just write 0
    No_AI_Gen: if not AI_EN generate
        ai_result <= (others => '0');
    end generate;

    -- data memory: the address comes from instr[8:0], STORE writes Read data 2 (Rd)
    DMem: data_ram
        generic map ( TEST_CASE => TEST_CASE )
        port map (
            clk       => clk,
            MemRead   => mem_read,
            MemWrite  => mem_write,
            Address   => mem_addr,
            WriteData => read_data2,
            ReadData  => mem_data,
            Mem3      => mem3
        );

    -- write-back mux (WBSel): 00 = ALU, 01 = memory, 10 = AI unit
    with wb_sel select
        wb_data <= alu_result when "00",
                   mem_data   when "01",
                   ai_result  when "10",
                   x"0000"    when others;

    -- debug outputs
    PC_Out       <= pc;
    Instr_Out    <= instr;
    RegWrite_Out <= reg_write;
    WriteReg_Out <= rd;
    WBData_Out   <= wb_data;
    ALU_Out      <= alu_result;
    AI_Out       <= ai_result;
    Mem3_Out     <= mem3;

end Structural;
