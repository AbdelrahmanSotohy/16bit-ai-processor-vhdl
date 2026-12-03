# 16-bit AI Processor (VHDL)

A custom 16-bit processor designed from scratch in VHDL, with extra instructions for
small neural-network maths. It was built for CEN-468 Computer Organization and Design
at Abu Dhabi University.

- **Try it in the browser:** https://abdelrahmansotohy.github.io/16bit-ai-processor/
- **Run the VHDL online (EDA Playground):** [single-cycle](https://www.edaplayground.com/x/BaLq) · [pipeline](https://www.edaplayground.com/x/ELKC)

## The design in short

- **16-bit instructions** with a 4-bit opcode, 8 registers (R0 is always 0), a 256-word
  instruction ROM and a 512-word data RAM.
- **16 instructions:** ADD, SUB, ADDI, MUL, AND, SLT, SLL, SRA, LOAD, STORE, BEQ and J,
  plus four AI instructions: **VADD**, **DOT**, **RELU** and **VRELU**. The AI instructions work
  on four signed 4-bit values packed into one register, so DOT does four multiplications
  and the additions in a single instruction.
- **The workload** is one neuron, `y = ReLU(w · x + b)`. Without the AI instructions it
  needs 29 instructions, mostly to unpack the 4-bit values. With them it needs 7.
- **Two versions of the processor:** single-cycle, and a 5-stage pipeline with forwarding,
  load-use stalls and branch flushing. Each comes as a base build and an AI build.

Everything was simulated in ModelSim and synthesized in Intel Quartus II 13.1 for a
Cyclone IV E (EP4CE115F29C7).

## What's in this repo

| Folder | What it is | Program it runs |
|---|---|---|
| `1_single_cycle_base` | Single-cycle processor, no AI unit | Conventional neuron (29 instructions) |
| `2_single_cycle_ai` | Single-cycle processor with the AI unit | AI neuron with DOT and RELU (7 instructions) |
| `3_pipeline_base` | 5-stage pipeline, no AI unit | Conventional neuron |
| `4_pipeline_ai` | 5-stage pipeline with the AI unit | AI neuron |
| `synthesis_reports` | Quartus summaries and the critical path for each version | – |
| `eda_playground` | The same design as single files for EDA Playground | – |
| `diagrams` | The design diagrams (draw.io) | – |

All four versions use the same VHDL. Only the generics `AI_EN` and `PROG_SEL` differ, and
they're already set in each project. Each version folder has `rtl/` (the processor),
`tb/` (the testbenches), a ModelSim project (`.mpf`) and a Quartus project (`.qpf`,
`.qsf`, `clock.sdc`).

## Running the simulation (ModelSim)

1. File > Open, set the file type to "Project Files", and open the `.mpf` in the folder.
2. Compile > Compile All.
3. Simulate > Start Simulation, open `work`, pick a testbench and click OK. Then type `run -all`.

The Transcript prints a PASS line for each check and "ALL TESTS PASSED" at the end.
To see the waveform, right-click the `dut` instance and choose Add Wave before `run -all`.

The main testbenches are:

- **Single-cycle folders:** `tb_cpu` runs the neuron on test 1 and test 2. `tb_cpu_instr`
  runs every instruction and checks each cycle. `tb_register_file`, `tb_alu`, `tb_ai_unit`,
  `tb_control_unit`, `tb_pc` and `tb_memories` are the unit tests (156 checks in total).
- **Pipeline folders:** `tb_pipeline` runs the neuron. `tb_pipeline_trace` runs the hazard
  test (stalls, forwarding and flushing). For the instruction test, type
  `vsim work.tb_pipeline_trace -GPROG_SEL=2` instead of using the menu.
  These two programs use DOT, so `tb_pipeline_trace` always runs with the AI unit on.

## Running the synthesis (Quartus II 13.1)

1. File > Open Project and pick the `.qpf`.
2. Processing > Start Compilation (a couple of minutes).
3. Look at Compilation Report > Flow Summary, and TimeQuest Timing Analyzer >
   Slow 1200mV 85C Model > Fmax Summary.

Clone or download it somewhere with a short path (Desktop or Downloads is fine). Quartus 13.1
fails if a file path gets longer than about 255 characters.

## Results

Test 1 uses w = (3, −2, 1, 2), x = (2, 1, −3, 4) and b = −2, so y = 7.
Test 2 gives a negative sum, so ReLU makes y = 0.

| Version | Cycles (test 1 / 2) | y | Fmax | Logic elements | Registers | Time for test 1 |
|---|---|---|---|---|---|---|
| 1 Single-cycle base | 28 / 29 | 7 / 0 | 55.42 MHz | 10,725 | 8,312 | 505 ns |
| 2 Single-cycle AI | 7 / 7 | 7 / 0 | 52.44 MHz | 10,918 | 8,312 | 133.5 ns |
| 3 Pipeline base | 34 / 33 | 7 / 0 | 64.66 MHz | 10,273 | 8,015 | 526 ns |
| 4 Pipeline AI | 11 / 11 | 7 / 0 | 66.05 MHz | 10,459 | 8,017 | 166.5 ns |

Time = cycles × (1 / Fmax).

The main things to notice:

- With the AI instructions the neuron takes 7 cycles instead of 28, so it runs about
  **3.8 times faster**, even though the AI unit lowers Fmax by about 5 % and adds only
  about 1.8 % more logic.
- Most of the area (and almost all of the 8,312 registers) is the data memory. Its read is
  combinational, which a single-cycle design needs, so Quartus can't put it in block RAM
  and builds it from flip-flops instead.
- In the base version the critical path goes through the ALU multiplier into the Zero flag
  and the PC. In the AI version it goes through DOT's multipliers and adder tree.
- The pipeline has a faster clock but needs 4 cycles to fill and flushes 2 instructions
  after a taken branch, so on a program this short it doesn't come out faster.

### synthesis_reports

One folder per version, each with:

- `flow_summary.txt`: logic elements, registers, memory bits, multipliers
- `fit_summary.txt`: the fitter's summary
- `fmax_summary.txt` and `sta_summary.txt`: maximum frequency and setup slack
- `critical_path.txt`: the slowest path, step by step

## Author

**Abdelrahman Sotohy**
[GitHub](https://github.com/AbdelrahmanSotohy) · [LinkedIn](https://www.linkedin.com/in/abdelrahman-sotohy-6986b8369/)

## Thanks

This was a group project, built together with my teammates **Abdelrahman Mohamed Mahmoud**
and **Youssef Mohamed Mahmoud**. Thank you both for the weekend meetings, the long
debugging sessions and the teamwork all the way to the final demo.

Thank you to **Dr. Mohammed Elsayed** for teaching the course, for a project brief that
made us think about hardware for AI, and for his guidance throughout the semester.

*CEN-468 Computer Organization and Design, Section 101, Group 8, Abu Dhabi University, Fall 2026*
