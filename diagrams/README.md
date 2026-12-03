# CEN-468 Group 8: Phase 1 design diagrams

These are the ten diagrams from our Phase 1 design of the 16-bit AI processor, made in
draw.io. Open them at https://app.diagrams.net (File > Open from > Device) or with the
draw.io desktop app. Some files have more than one page, shown as tabs at the bottom.

| File | What it shows |
|---|---|
| `1_Processor_block_diagram` | The whole processor: PC, instruction memory, control unit, register file, ALU, AI unit, data memory and the muxes between them |
| `2_Instruction_formats` | The four 16-bit formats (R, I/branch, load/store, jump) and their bit fields |
| `3_Instruction_set_and_opcodes` | All 16 instructions with their opcodes, the 12 normal ones and the 4 AI ones |
| `4_Register_and_memory_organization` | 8 registers (R0 is always 0), the 256-word ROM, the 512-word RAM, and how a register holds four 4-bit elements |
| `5_Main_datapath` | The datapath with the RegSrc, ALUSrc and write-back muxes |
| `6_Control_unit` | The control unit and the next-PC logic (PC + 1, BEQ and J) |
| `7_Control_and_data_signals` | The control table: every control signal for every opcode |
| `8_AI_vector_hardware` | Inside the AI unit: the lane adders for VADD, the four multipliers and the adder tree for DOT, and RELU / VRELU |
| `9_Execution_flow` | The active path for each kind of instruction (R-type, I-type, LOAD, STORE, BEQ, J, AI) |
| `10_AI_computation_demo` | The neuron example: the AI program and the conventional program side by side, with the test data |

The control signal names in the diagrams (RegWrite, RegSrc, ALUSrc, ALUOp, AIOp, MemRead,
MemWrite, WBSel, Branch, Jump) are the same names we used in the VHDL.
