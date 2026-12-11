# 3. Delay cells used as fanout buffers

## Symptom
After two rounds of post-route repair (51.55 ns), six setup paths still failed at max_ss. All
six started at one multiplier register, `execute1.multiply.m[105]`, and repair had improved them by
only 0.23 ns.

## Breaking down the worst path (max_ss)
I re-ran STA standalone (netlist + SDC + slow-corner liberty + extracted SPEF) with a small
OpenSTA script ([analysis/ss6/](../analysis/ss6/)) and confirmed it matched the signoff violator
list exactly.

| Segment | Delay | Cells |
|---|---|---|
| Launch clock | 10.24 ns | |
| Register clk→Q | 1.39 ns | 1 |
| **Fanout buffer tree** | **10.71 ns** | **14** |
| Logic (multiplier) | 38.69 ns | 74 |
| Slack | **−1.549 ns** | |

Seven of the 14 buffers were `sky130_fd_sc_hd__clkdlybuf4s25_1` and accounted for about
**6.7 ns**. The other seven ordinary buffers together took about 4.0 ns.

## Root cause
Counting cell types in each step's netlist:

| Flow step | `clkdlybuf4s25_1` count |
|---|---|
| Synthesis | 0 |
| repair_design after global placement | 48,242 |
| Final netlist | 48,016 (all named `fanout*`) |

- The repair step that fixes high-fanout nets picked the delay cell for **every** fanout buffer.
- The PDK's `drc_exclude.cells` excludes `clkdlybuf4s15`/`s18` but not `s25`/`s50`, so the tool was allowed to use them.
- Later timing repair could not undo this: it resized the cells but kept them in the same family.
- Every high-fanout net in the design was slowed. These six paths were just the ones without spare slack.

## Fix
```yaml
EXTRA_EXCLUDED_CELLS:
  - sky130_fd_sc_hd__clkdlybuf4s25_1
  - sky130_fd_sc_hd__clkdlybuf4s25_2
  - sky130_fd_sc_hd__clkdlybuf4s50_1
  - sky130_fd_sc_hd__clkdlybuf4s50_2
```
Resumed just before repair_design. Fanout buffers became `buf_1`, and hold fixing kept its own
`dlygate4sd3_1` cells. Result: **51.55 → 50.13 ns** with hold, DRC, LVS and antenna all clean.

## Takeaway
A one-line cell-type count of the netlist would have shown this on the first run.
I now check which cells the tools insert before tuning any timing knob.
