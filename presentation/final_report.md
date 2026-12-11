# ECEN 689 Final Report — Team 4 — Microwatt on sky130

Frozen chip run: `RUN_CHIP_PTD47_H3600` (path in `FROZEN_RUN.txt`, GDS md5 `2f053a64e7f5df4c8de56aa9c533e910`).
Every chip number below comes from that run. Core numbers come from the core macro it was built from
(`core_macro_metrics.json` / `core_macro_provenance.txt` in this package).

## 1. Design

**Core macro (`microwatt_top`, I16/D16 caches):** 2900 × 3600 µm, `CLOCK_PERIOD: 47`. The flow settings
that were added on top of the course config, in the order we found them:

| Setting | Why |
|---|---|
| `DRT_ANTENNA_REPAIR_ITERS: 10` | Lab 10 core ended with antenna violations; the default 3 repair iterations ran out while still converging |
| `RUN_POST_GRT_RESIZER_TIMING: true`, setup margin 2.0, hold margin 0.15 | the default flow stops repairing setup after CTS; routing adds delay afterwards |
| `EXTRA_EXCLUDED_CELLS: clkdlybuf4s25_1/2, clkdlybuf4s50_1/2` | repair_design was using these *delay* cells as fanout buffers (see Journey #1) |
| `PL_TIMING_DRIVEN: true` | global placement did not know which paths were critical (Journey #2) |
| `RUN_ANTENNA_REPAIR: false` | avoids an OpenROAD crash in global routing; the 10-iteration DRT loop does the antenna repair instead (Journey #3) |

**Why this clock:** achieved period = `CLOCK_PERIOD` + max(0, −WNS at max_ss). With the target at 50 ns
the period can never go below 50, so we tightened it. That only paid off once placement became
timing-driven: a 48 ns target without it routed to 50.18 ns. With timing-driven placement the 48 ns
target closed with +1.224 ns to spare, so we tightened once more to 47 ns, which closed with +0.868 ns.

**Why this floorplan:** we also hardened a 3400 µm-tall core with the same settings at 48 ns. Its chip
was 4.7% smaller (3160 × 4080), but it needed an extra met3 track-alignment fix and its core kept 4 antenna
nets the repair loop could not fix. Since this design goes to tapeout, we froze the 3600 µm version, which
is antenna-clean and runs 1 ns faster.

**Chip worksheet (H = 3600):** core at (130, 130); die height = H + 677 → **4280**; SRAM row y = H + 290 =
**3890** (both SRAMs, x = 2050 and 2600, same side as the core's Wishbone data pins); met5 keepout top =
H + 140 = **3740**. Chip config = the Lab 11 chip config with `CLOCK_PERIOD: 47` and
`DRT_ANTENNA_REPAIR_ITERS: 10`.

## 2. Results

| Item | Value |
|---|---|
| Die W × H | **3160 × 4280 µm** (inside 3166.63 × 4766.63) |
| Achieved SS clock | **47.00 ns = 21.28 MHz** (core max_ss setup WNS +0.868 ns at the 47 ns target) |
| Benchmark | `BENCHMARK PASS checksum=500 cycles=419` (`sim_final.log`) → 419 × 47 ns = 19.7 µs |
| Chip KLayout DRC | **0** |
| Chip LVS | **Circuits match uniquely** |
| Antenna (core / chip) | 0 / 0 |
| Core power (signoff, 47 ns) | 326.2 mW |

**Chip 9-corner timing** (`timing_summary.rpt`; ns):

| Corner | Hold WS | Reg-to-reg hold WS | Hold vio (r2r) | Setup WS | Setup vio |
|---|---|---|---|---|---|
| nom_tt_025C_1v80 | 0.955 | 0.955 | 0 (0) | 27.100 | 0 |
| nom_ss_100C_1v60 | 0.107 | 2.037 | 0 (0) | 19.277 | 0 |
| nom_ff_n40C_1v95 | 0.474 | 0.474 | 0 (0) | 30.353 | 0 |
| min_tt_025C_1v80 | 1.346 | 1.346 | 0 (0) | 27.742 | 0 |
| min_ss_100C_1v60 | 0.898 | 2.362 | 0 (0) | 20.357 | 0 |
| min_ff_n40C_1v95 | 0.731 | 0.731 | 0 (0) | 30.797 | 0 |
| max_tt_025C_1v80 | 0.514 | 0.514 | 0 (0) | 26.422 | 0 |
| max_ss_100C_1v60 | −0.692 | 1.763 | 2 (0) | 18.179 | 0 |
| max_ff_n40C_1v95 | 0.153 | 0.153 | 0 (0) | 29.875 | 0 |

**Waivers:** none needed. Reg-to-reg hold is clean on all 9 corners, including ff (+0.153). The 2 hold
violations are input-port paths (Lab 11 D5 case), both at max_ss: `rst` −0.692 and `ext_irq` −0.264.
(The core macro alone reported 8 max_ss hold violations on `wb_insn_dat_r` inputs, against its assumed
input delay; with the real SRAM driving them in the chip they are gone.)

**KLayout vs Magic DRC:** KLayout (the signoff deck) reports 0. Magic reports 245 DRC + 4 illegal overlaps;
all are inside the `CF_SRAM_1024x32` hard macro, whose GDS uses layers Magic does not know (67/68/69
datatype 10, see `error.log`). The same count appears in our Lab 11 chip.

## 3. Journey — three worst problems

**#1 — Setup would not close below ~51.5 ns (Labs 10–12).**
*Symptom:* two rounds of post-route resizing gained only 0.76 ns; 6 paths still failed at max_ss.
*Log that betrayed it:* the cell list of the failing paths in the max_ss `max.rpt`, and the repair_design
report: all ~48k fanout buffers inserted by repair_design were `clkdlybuf4s25_1`, a delay cell. The PDK's
`drc_exclude.cells` excludes clkdlybuf4s15/18 but not s25/s50.
*Fix:* `EXTRA_EXCLUDED_CELLS` for the four clkdlybuf4s25/s50 variants → fanout buffers became `buf_1`;
51.55 → 50.13 ns (−1.42 ns), the largest single gain of the project.

**#2 — Tightening the target did nothing (Lab 12).**
*Symptom:* `CLOCK_PERIOD: 48` looked closed after CTS (WNS −2.69 repaired to +0.11) but routed to
50.18 ns, no better than the 50 ns target.
*Log that betrayed it:* the max_ss critical path in the signoff `max.rpt` was a multiplier path through
15 buffer stages (~9.8 ns of wire/buffer delay), and `resolved.json` showed `PL_TIMING_DRIVEN: false`.
Every round so far had restarted after placement, so the resizer could resize and buffer cells but never
move them.
*Fix:* restart from global placement with `PL_TIMING_DRIVEN: true`. Post-CTS showed 0 setup violations
and, this time, signoff agreed: max_ss WNS +1.224 → 48.00 ns. max_ss slew violations fell 36%. The
leftover slack let us tighten the target to 47 ns: +0.868 → **47.00 ns**.

**#3 — OpenROAD crashed in global routing (Lab 12).**
*Symptom:* the timing-driven run died in global routing, twice.
*Log that betrayed it:* the grt job log: `[GRT-0183] heap underflow during 3D maze routing`, raised inside
GRT's antenna-diode repair, first on net `clknet_leaf_4334_clk`, then (with a larger antenna margin) on
`core_0.mmu_0.tlb`.
*Fix:* `RUN_ANTENNA_REPAIR: false` to skip the GRT-stage diode pass and leave antennas to the detailed
router's repair loop (10 iterations). That loop took the 47 ns core from 4658 antenna violations to 0. The chip
needed the same lesson: our first 48 ns chip, built with the default 3 iterations, was left with one
chip-level antenna net (`data_sel[0]`), so every later chip, including this frozen one, uses
`DRT_ANTENNA_REPAIR_ITERS: 10` in the chip config (chip antenna 0).

## 4. Figure

![Labeled die shot](../docs/images/die_annotated.png)

`die_annotated.png`: core macro (cyan), both SRAMs (yellow), glue logic (green), die outline 3160 × 4280 µm,
rendered from the frozen run's `final/gds/chip_top.gds`.
