-- 5-stage pipelined version of the processor (bonus): IF, ID, EX, MEM, WB
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity cpu_pipeline is
    Generic (
        AI_EN     : boolean := true;
        PROG_SEL  : integer := 0;       -- 0 AI, 1 conventional, 2 instr test, 3 hazard test
        TEST_CASE : integer := 1
    );
    Port (
        clk             : in  STD_LOGIC;
        reset           : in  STD_LOGIC;
        -- debug outputs so the testbench can count stalls, flushes and finished instructions
        PC_Out          : out STD_LOGIC_VECTOR(7 downto 0);    -- PC in IF
        ID_PC_Out       : out STD_LOGIC_VECTOR(7 downto 0);    -- PC of the instruction in ID
        WB_Valid_Out    : out STD_LOGIC;                       -- a real instruction is in WB
        WB_PC_Out       : out STD_LOGIC_VECTOR(7 downto 0);    -- its PC
        WB_RegWrite_Out : out STD_LOGIC;
        WB_Reg_Out      : out STD_LOGIC_VECTOR(2 downto 0);
        WB_Data_Out     : out STD_LOGIC_VECTOR(15 downto 0);
        Stall_Out       : out STD_LOGIC;                       -- load-use stall this cycle
        BranchFlush_Out : out STD_LOGIC;                       -- taken BEQ (2 bubbles)
        JumpFlush_Out   : out STD_LOGIC;                       -- J in ID   (1 bubble)
        Mem3_Out        : out STD_LOGIC_VECTOR(15 downto 0)
    );
end cpu_pipeline;

architecture Structural of cpu_pipeline is

    -- program memory (copy of the ROM with the extra hazard test)
    component pipe_instruction_rom
        Generic ( PROG_SEL : integer := 0 );
        Port (
            Address     : in  STD_LOGIC_VECTOR(7 downto 0);
            Instruction : out STD_LOGIC_VECTOR(15 downto 0)
        );
    end component;

    -- the same blocks as the single-cycle processor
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

    -- load-use stall detection
    component hazard_unit
        Port (
            ID_Opcode  : in  STD_LOGIC_VECTOR(3 downto 0);
            ID_Rs      : in  STD_LOGIC_VECTOR(2 downto 0);
            ID_R2      : in  STD_LOGIC_VECTOR(2 downto 0);
            EX_MemRead : in  STD_LOGIC;
            EX_Rd      : in  STD_LOGIC_VECTOR(2 downto 0);
            Stall      : out STD_LOGIC
        );
    end component;

    -- picks where the EX operands come from
    component forwarding_unit
        Port (
            EX_Rs        : in  STD_LOGIC_VECTOR(2 downto 0);
            EX_R2        : in  STD_LOGIC_VECTOR(2 downto 0);
            MEM_RegWrite : in  STD_LOGIC;
            MEM_Rd       : in  STD_LOGIC_VECTOR(2 downto 0);
            WB_RegWrite  : in  STD_LOGIC;
            WB_Rd        : in  STD_LOGIC_VECTOR(2 downto 0);
            ForwardA     : out STD_LOGIC_VECTOR(1 downto 0);
            ForwardB     : out STD_LOGIC_VECTOR(1 downto 0)
        );
    end component;

    component alu
        Port (
            A      : in  STD_LOGIC_VECTOR(15 downto 0);
            B      : in  STD_LOGIC_VECTOR(15 downto 0);
            ALUOp  : in  STD_LOGIC_VECTOR(2 downto 0);
            Result : out STD_LOGIC_VECTOR(15 downto 0);
            Zero   : out STD_LOGIC
        );
    end component;

    component ai_unit
        Port (
            A      : in  STD_LOGIC_VECTOR(15 downto 0);
            B      : in  STD_LOGIC_VECTOR(15 downto 0);
            AIOp   : in  STD_LOGIC_VECTOR(1 downto 0);
            Result : out STD_LOGIC_VECTOR(15 downto 0)
        );
    end component;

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

    -- IF stage
    signal pc         : STD_LOGIC_VECTOR(7 downto 0) := (others => '0');
    signal pc_plus1   : STD_LOGIC_VECTOR(7 downto 0);
    signal if_instr   : STD_LOGIC_VECTOR(15 downto 0);

    -- for Quartus only: keep the instruction bus so synthesis does not trim the hardware
    attribute keep : boolean;
    attribute keep of if_instr : signal is true;

    -- IF/ID pipeline register
    signal if_id_instr : STD_LOGIC_VECTOR(15 downto 0) := (others => '0');
    signal if_id_pc    : STD_LOGIC_VECTOR(7 downto 0)  := (others => '0');
    signal if_id_valid : STD_LOGIC := '0';

    -- ID stage
    signal id_opcode    : STD_LOGIC_VECTOR(3 downto 0);
    signal id_rd        : STD_LOGIC_VECTOR(2 downto 0);
    signal id_rs        : STD_LOGIC_VECTOR(2 downto 0);
    signal id_rt        : STD_LOGIC_VECTOR(2 downto 0);
    signal id_r2        : STD_LOGIC_VECTOR(2 downto 0);   -- after RegSrc mux
    signal id_imm_ext   : STD_LOGIC_VECTOR(15 downto 0);
    signal id_j_addr    : STD_LOGIC_VECTOR(7 downto 0);
    signal id_rf_data1  : STD_LOGIC_VECTOR(15 downto 0);  -- from register file
    signal id_rf_data2  : STD_LOGIC_VECTOR(15 downto 0);
    signal id_data1     : STD_LOGIC_VECTOR(15 downto 0);  -- after WB -> ID bypass
    signal id_data2     : STD_LOGIC_VECTOR(15 downto 0);
    -- control signals decoded in ID
    signal id_reg_write, id_reg_src, id_alu_src : STD_LOGIC;
    signal id_mem_read, id_mem_write            : STD_LOGIC;
    signal id_branch, id_jump                   : STD_LOGIC;
    signal id_alu_op  : STD_LOGIC_VECTOR(2 downto 0);
    signal id_wb_sel  : STD_LOGIC_VECTOR(1 downto 0);
    signal id_ai_op   : STD_LOGIC_VECTOR(1 downto 0);
    -- hazard control
    signal stall        : STD_LOGIC;   -- load-use stall
    signal jump_taken   : STD_LOGIC;   -- J in ID
    signal branch_taken : STD_LOGIC;   -- BEQ taken in EX

    -- ID/EX pipeline register
    signal id_ex_reg_write, id_ex_alu_src         : STD_LOGIC := '0';
    signal id_ex_mem_read, id_ex_mem_write        : STD_LOGIC := '0';
    signal id_ex_branch                           : STD_LOGIC := '0';
    signal id_ex_alu_op   : STD_LOGIC_VECTOR(2 downto 0)  := (others => '0');
    signal id_ex_wb_sel   : STD_LOGIC_VECTOR(1 downto 0)  := (others => '0');
    signal id_ex_ai_op    : STD_LOGIC_VECTOR(1 downto 0)  := (others => '0');
    signal id_ex_data1    : STD_LOGIC_VECTOR(15 downto 0) := (others => '0');
    signal id_ex_data2    : STD_LOGIC_VECTOR(15 downto 0) := (others => '0');
    signal id_ex_imm_ext  : STD_LOGIC_VECTOR(15 downto 0) := (others => '0');
    signal id_ex_rs       : STD_LOGIC_VECTOR(2 downto 0)  := (others => '0');
    signal id_ex_r2       : STD_LOGIC_VECTOR(2 downto 0)  := (others => '0');
    signal id_ex_rd       : STD_LOGIC_VECTOR(2 downto 0)  := (others => '0');
    signal id_ex_mem_addr : STD_LOGIC_VECTOR(8 downto 0)  := (others => '0');
    signal id_ex_beq_addr : STD_LOGIC_VECTOR(7 downto 0)  := (others => '0');
    signal id_ex_pc       : STD_LOGIC_VECTOR(7 downto 0)  := (others => '0');
    signal id_ex_valid    : STD_LOGIC := '0';

    -- EX stage
    signal forward_a, forward_b : STD_LOGIC_VECTOR(1 downto 0);
    signal ex_a        : STD_LOGIC_VECTOR(15 downto 0);   -- forwarded Rs value
    signal ex_b        : STD_LOGIC_VECTOR(15 downto 0);   -- forwarded R2 value
    signal ex_alu_b    : STD_LOGIC_VECTOR(15 downto 0);   -- after ALUSrc mux
    signal ex_alu_res  : STD_LOGIC_VECTOR(15 downto 0);
    signal ex_zero     : STD_LOGIC;
    signal ex_ai_res   : STD_LOGIC_VECTOR(15 downto 0);
    signal ex_result   : STD_LOGIC_VECTOR(15 downto 0);   -- ALU or AI result

    -- EX/MEM pipeline register
    signal ex_mem_reg_write, ex_mem_mem_read, ex_mem_mem_write : STD_LOGIC := '0';
    signal ex_mem_wb_sel     : STD_LOGIC_VECTOR(1 downto 0)  := (others => '0');
    signal ex_mem_result     : STD_LOGIC_VECTOR(15 downto 0) := (others => '0');
    signal ex_mem_store_data : STD_LOGIC_VECTOR(15 downto 0) := (others => '0');
    signal ex_mem_mem_addr   : STD_LOGIC_VECTOR(8 downto 0)  := (others => '0');
    signal ex_mem_rd         : STD_LOGIC_VECTOR(2 downto 0)  := (others => '0');
    signal ex_mem_pc         : STD_LOGIC_VECTOR(7 downto 0)  := (others => '0');
    signal ex_mem_valid      : STD_LOGIC := '0';

    -- MEM stage
    signal mem_read_data : STD_LOGIC_VECTOR(15 downto 0);
    signal mem3          : STD_LOGIC_VECTOR(15 downto 0);

    -- MEM/WB pipeline register
    signal mem_wb_reg_write : STD_LOGIC := '0';
    signal mem_wb_wb_sel    : STD_LOGIC_VECTOR(1 downto 0)  := (others => '0');
    signal mem_wb_result    : STD_LOGIC_VECTOR(15 downto 0) := (others => '0');
    signal mem_wb_mem_data  : STD_LOGIC_VECTOR(15 downto 0) := (others => '0');
    signal mem_wb_rd        : STD_LOGIC_VECTOR(2 downto 0)  := (others => '0');
    signal mem_wb_pc        : STD_LOGIC_VECTOR(7 downto 0)  := (others => '0');
    signal mem_wb_valid     : STD_LOGIC := '0';

    -- WB stage
    signal wb_data : STD_LOGIC_VECTOR(15 downto 0);

begin

    -- IF: fetch the instruction at the PC
    IMem: pipe_instruction_rom
        generic map ( PROG_SEL => PROG_SEL )
        port map ( Address => pc, Instruction => if_instr );

    pc_plus1 <= std_logic_vector(unsigned(pc) + 1);

    -- PC register. A taken branch wins, then a stall, then a jump, else PC + 1
    PC_Reg: process(clk, reset)
    begin
        if reset = '1' then
            pc <= (others => '0');
        elsif rising_edge(clk) then
            if branch_taken = '1' then
                pc <= id_ex_beq_addr;           -- BEQ target (from EX)
            elsif stall = '1' then
                pc <= pc;                       -- stall: fetch the same instruction again
            elsif jump_taken = '1' then
                pc <= id_j_addr;                -- J target (from ID)
            else
                pc <= pc_plus1;
            end if;
        end if;
    end process;

    -- IF/ID register: flushed on a taken branch or a jump, held during a stall
    IF_ID: process(clk, reset)
    begin
        if reset = '1' then
            if_id_instr <= (others => '0');
            if_id_pc    <= (others => '0');
            if_id_valid <= '0';
        elsif rising_edge(clk) then
            if branch_taken = '1' or (jump_taken = '1' and stall = '0') then
                -- flush, the fetched instruction is on the wrong path
                if_id_instr <= (others => '0');   -- NOP
                if_id_pc    <= (others => '0');
                if_id_valid <= '0';
            elsif stall = '1' then
                null;                             -- hold the same instruction
            else
                if_id_instr <= if_instr;
                if_id_pc    <= pc;
                if_id_valid <= '1';
            end if;
        end if;
    end process;

    -- ID: split the instruction into its fields, sign-extend imm[5:0]
    id_opcode  <= if_id_instr(15 downto 12);
    id_rd      <= if_id_instr(11 downto 9);
    id_rs      <= if_id_instr(8 downto 6);
    id_rt      <= if_id_instr(5 downto 3);
    id_imm_ext <= std_logic_vector(resize(signed(if_id_instr(5 downto 0)), 16));
    id_j_addr  <= if_id_instr(10 downto 3);

    -- decode once in ID, the control signals then travel with the instruction
    CU: control_unit
        port map (
            Opcode   => id_opcode,
            RegWrite => id_reg_write,
            RegSrc   => id_reg_src,
            ALUSrc   => id_alu_src,
            ALUOp    => id_alu_op,
            MemRead  => id_mem_read,
            MemWrite => id_mem_write,
            WBSel    => id_wb_sel,
            AIOp     => id_ai_op,
            Branch   => id_branch,
            Jump     => id_jump
        );

    -- RegSrc mux: 0 = Rt, 1 = Rd (STORE, BEQ)
    id_r2 <= id_rd when id_reg_src = '1' else id_rt;

    -- register file: read in ID, written in the WB stage
    RF: register_file
        port map (
            clk       => clk,
            reset     => reset,
            RegWrite  => mem_wb_reg_write,
            ReadReg1  => id_rs,
            ReadReg2  => id_r2,
            WriteReg  => mem_wb_rd,
            WriteData => wb_data,
            ReadData1 => id_rf_data1,
            ReadData2 => id_rf_data2
        );

    -- WB -> ID bypass: hand the value WB is writing right now straight to ID
    id_data1 <= wb_data when (mem_wb_reg_write = '1' and mem_wb_rd /= "000"
                              and mem_wb_rd = id_rs) else id_rf_data1;
    id_data2 <= wb_data when (mem_wb_reg_write = '1' and mem_wb_rd /= "000"
                              and mem_wb_rd = id_r2) else id_rf_data2;

    -- stall one cycle if ID needs the register a LOAD in EX is still fetching
    HU: hazard_unit
        port map (
            ID_Opcode  => id_opcode,
            ID_Rs      => id_rs,
            ID_R2      => id_r2,
            EX_MemRead => id_ex_mem_read,
            EX_Rd      => id_ex_rd,
            Stall      => stall
        );

    -- J is decided in ID, its target is in the instruction
    jump_taken <= id_jump;

    -- ID/EX register: a stall or a taken branch turns this slot into a bubble
    ID_EX: process(clk, reset)
    begin
        if reset = '1' then
            id_ex_reg_write <= '0';  id_ex_alu_src <= '0';
            id_ex_mem_read  <= '0';  id_ex_mem_write <= '0';
            id_ex_branch    <= '0';
            id_ex_alu_op    <= (others => '0');
            id_ex_wb_sel    <= (others => '0');
            id_ex_ai_op     <= (others => '0');
            id_ex_valid     <= '0';
        elsif rising_edge(clk) then
            -- data and register numbers are always copied
            id_ex_data1    <= id_data1;
            id_ex_data2    <= id_data2;
            id_ex_imm_ext  <= id_imm_ext;
            id_ex_rs       <= id_rs;
            id_ex_r2       <= id_r2;
            id_ex_rd       <= id_rd;
            id_ex_mem_addr <= if_id_instr(8 downto 0);
            id_ex_beq_addr <= "00" & if_id_instr(5 downto 0);
            id_ex_pc       <= if_id_pc;

            if branch_taken = '1' or stall = '1' then
                -- bubble: all control signals 0, so nothing gets written
                id_ex_reg_write <= '0';  id_ex_alu_src <= '0';
                id_ex_mem_read  <= '0';  id_ex_mem_write <= '0';
                id_ex_branch    <= '0';
                id_ex_alu_op    <= (others => '0');
                id_ex_wb_sel    <= (others => '0');
                id_ex_ai_op     <= (others => '0');
                id_ex_valid     <= '0';
            else
                id_ex_reg_write <= id_reg_write;
                id_ex_alu_src   <= id_alu_src;
                id_ex_mem_read  <= id_mem_read;
                id_ex_mem_write <= id_mem_write;
                id_ex_branch    <= id_branch;
                id_ex_alu_op    <= id_alu_op;
                id_ex_wb_sel    <= id_wb_sel;
                id_ex_ai_op     <= id_ai_op;
                id_ex_valid     <= if_id_valid;
            end if;
        end if;
    end process;

    -- EX: find out where Rs and R2 should come from
    FU: forwarding_unit
        port map (
            EX_Rs        => id_ex_rs,
            EX_R2        => id_ex_r2,
            MEM_RegWrite => ex_mem_reg_write,
            MEM_Rd       => ex_mem_rd,
            WB_RegWrite  => mem_wb_reg_write,
            WB_Rd        => mem_wb_rd,
            ForwardA     => forward_a,
            ForwardB     => forward_b
        );

    -- forwarding muxes: 00 = register file value, 10 = EX/MEM, 01 = MEM/WB
    with forward_a select
        ex_a <= ex_mem_result when "10",
                wb_data       when "01",
                id_ex_data1   when others;

    with forward_b select
        ex_b <= ex_mem_result when "10",
                wb_data       when "01",
                id_ex_data2   when others;

    -- ALUSrc mux: forwarded register or the immediate
    ex_alu_b <= id_ex_imm_ext when id_ex_alu_src = '1' else ex_b;

    -- ALU, its Zero flag decides BEQ here in EX
    ALU_Unit: alu
        port map (
            A      => ex_a,
            B      => ex_alu_b,
            ALUOp  => id_ex_alu_op,
            Result => ex_alu_res,
            Zero   => ex_zero
        );

    -- AI unit only when AI_EN = true, same as the single-cycle version
    AI_Gen: if AI_EN generate
        AI: ai_unit
            port map (
                A      => ex_a,
                B      => ex_b,
                AIOp   => id_ex_ai_op,
                Result => ex_ai_res
            );
    end generate;

    No_AI_Gen: if not AI_EN generate
        ex_ai_res <= (others => '0');
    end generate;

    -- only one result moves on: the AI result for AI instructions, else the ALU result
    ex_result <= ex_ai_res when id_ex_wb_sel = "10" else ex_alu_res;

    -- BEQ is taken when Branch and Zero are both 1
    branch_taken <= id_ex_branch and ex_zero;

    -- EX/MEM register
    EX_MEM: process(clk, reset)
    begin
        if reset = '1' then
            ex_mem_reg_write <= '0';
            ex_mem_mem_read  <= '0';
            ex_mem_mem_write <= '0';
            ex_mem_wb_sel    <= (others => '0');
            ex_mem_valid     <= '0';
        elsif rising_edge(clk) then
            ex_mem_reg_write  <= id_ex_reg_write;
            ex_mem_mem_read   <= id_ex_mem_read;
            ex_mem_mem_write  <= id_ex_mem_write;
            ex_mem_wb_sel     <= id_ex_wb_sel;
            ex_mem_result     <= ex_result;
            ex_mem_store_data <= ex_b;            -- forwarded Rd value for STORE
            ex_mem_mem_addr   <= id_ex_mem_addr;
            ex_mem_rd         <= id_ex_rd;
            ex_mem_pc         <= id_ex_pc;
            ex_mem_valid      <= id_ex_valid;
        end if;
    end process;

    -- MEM: the data memory works with the EX/MEM values
    DMem: data_ram
        generic map ( TEST_CASE => TEST_CASE )
        port map (
            clk       => clk,
            MemRead   => ex_mem_mem_read,
            MemWrite  => ex_mem_mem_write,
            Address   => ex_mem_mem_addr,
            WriteData => ex_mem_store_data,
            ReadData  => mem_read_data,
            Mem3      => mem3
        );

    -- MEM/WB register
    MEM_WB: process(clk, reset)
    begin
        if reset = '1' then
            mem_wb_reg_write <= '0';
            mem_wb_wb_sel    <= (others => '0');
            mem_wb_valid     <= '0';
        elsif rising_edge(clk) then
            mem_wb_reg_write <= ex_mem_reg_write;
            mem_wb_wb_sel    <= ex_mem_wb_sel;
            mem_wb_result    <= ex_mem_result;
            mem_wb_mem_data  <= mem_read_data;
            mem_wb_rd        <= ex_mem_rd;
            mem_wb_pc        <= ex_mem_pc;
            mem_wb_valid     <= ex_mem_valid;
        end if;
    end process;

    -- WB: write-back mux, 01 = memory, otherwise the ALU or AI result
    wb_data <= mem_wb_mem_data when mem_wb_wb_sel = "01" else mem_wb_result;

    -- debug outputs
    PC_Out          <= pc;
    ID_PC_Out       <= if_id_pc;
    WB_Valid_Out    <= mem_wb_valid;
    WB_PC_Out       <= mem_wb_pc;
    WB_RegWrite_Out <= mem_wb_reg_write;
    WB_Reg_Out      <= mem_wb_rd;
    WB_Data_Out     <= wb_data;
    Stall_Out       <= stall;
    BranchFlush_Out <= branch_taken;
    JumpFlush_Out   <= jump_taken and not stall and not branch_taken;
    Mem3_Out        <= mem3;

end Structural;
