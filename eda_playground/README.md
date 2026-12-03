# CEN-468 Group 8: EDA Playground files

The same processor as our VHDL projects, split into one file per module so it can run on
EDA Playground (https://www.edaplayground.com) without installing anything.
There are two designs. Both are already saved on EDA Playground, so you can just open them and press Run:

- Single-cycle: https://www.edaplayground.com/x/BaLq
- Pipeline: https://www.edaplayground.com/x/ELKC

| Folder | Design | Top entity | What the testbench runs |
|---|---|---|---|
| `single_cycle` | Single-cycle processor | `tb_cpu` | 6 runs: the AI program and the conventional program on test 1 and test 2, plus the conventional program on the base processor (no AI unit) |
| `pipeline` | 5-stage pipeline (bonus) | `tb_pipeline` | 8 runs: both programs on both tests, the instruction test, the hazard test, and the base pipeline |

## How to run it

1. Open EDA Playground and log in. Set the language to **VHDL** and the simulator to
   **Aldec Riviera-PRO** (or GHDL).
2. Paste `design.vhd` into the right tab and `testbench.vhd` into the left tab.
3. Add every other `.vhd` file with the **+** button, using the same file name.
4. Set the top entity (`tb_cpu` or `tb_pipeline`) and press **Run**.
5. Tick "Open EPWave after run" to see the waveform.

The order of the files doesn't matter. Every module is used as a component, so they can be
compiled in any order.

## What you should see

The log prints a line for each run with y (stored in memory address 3), the number of cycles
and PASS, then "ALL TESTS PASSED".

- **Single-cycle:** the AI program finishes in 7 cycles, the conventional one in 28 (test 1)
  or 29 (test 2). y = 7 for test 1 and 0 for test 2.
- **Pipeline:** the AI program takes 11 cycles and the conventional one 34 / 33. The hazard
  test shows 3 stalls and 3 flushed instructions.

In EPWave, each run is its own processor instance, e.g. `RUNS(1)/DUT` is the AI program on
test 1. The time axis may be shown in femtoseconds; the testbench clock is 10 ns.
