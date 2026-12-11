# Lab 12 individual report (whole project)
Name: Brian Hsieh
NetID: <user>
Team: 4

## 1. What I personally did in this project
Besides my squad role in each lab, I ran the whole flow myself from Lab 8 to Lab 12, so I could check every step against my own run and pick up where the team needed it.

- **Lab 8 (config + synthesis):** compiled the core with GHDL, built `microwatt_top.vhdl` for menu S (FPU off, 16/16 cache lines), ran the multiplier testbench and a break test, and synthesized it: 4,036,619 µm², under the 5.8M limit. Menu L (64/64) gave 6,222,448 µm² and did not fit.
- **Lab 9 (verification squad):** wrote a parameterized placement script and swept the core height from 2800 to 4050 µm, then took 3200 through global routing to test routability (0 overflow on every layer). I cross-checked my logs against a teammate's runs of the same heights, found why our utilization table did not match the formula, and recomputed it.
- **Lab 10 (report analyst):** drafted the report questions and also ran the full CTS → routing → signoff flow on my own H3600 run, extracted the macro kit, and wrote the analysis of the antenna violations left after routing.
- **Lab 11 (assembly pilot):** re-ran the core from detailed routing with more antenna-repair iterations to get a clean macro (antenna 5/6 → 0/0), moved our runs to the team storage, assembled the chip (52.31 ns at the slow corner, all signoff clean), traced all 245 Magic DRC markers into the vendor SRAMs, and wrote the die-shot render script.
- **Lab 12 (my biggest contribution):** I owned the timing optimization and the freeze preparation. The run we are freezing runs at **47.00 ns (21.28 MHz), 10.2% faster than our Lab 11 chip**, and passes every Lab 12 gate. I got there in six rounds, changing one or two settings per round so each result could be explained:
  - R1–R2: setup repair after global routing plus a 2 ns margin (about 0.8 ns gained).
  - R3: stopped the tools from using the delay cell `clkdlybuf4s25_1` as a fanout buffer (50.13 ns, the largest single gain).
  - R4: tightened the target to 48 ns, which did not help (50.18 ns) and pointed me at placement.
  - R5–R6: timing-driven global placement met 48 ns with 1.2 ns to spare, and a 47 ns target then closed at 47.00 ns.

  I also ran every round on a shorter 3400 µm core and debugged its chip-level KLayout error. For the freeze I built three gate-passing chip candidates, each with `answers.txt` from real command output, a labeled die shot and a draft FINAL_REPORT, plus a packaging folder any teammate can use to submit.

## 2. Problems I encountered

**Worst day: tightening the clock bought nothing (Lab 12, R4).**
I had tightened the target from 50 to 48 ns, and the post-CTS estimate looked like it would close: the worst max_ss slack went from −2.69 to +0.11 after repair. After about a day of routing and signoff, the result came back at 50.18 ns, slightly worse than the 50 ns run I already had, with new ff hold violations and two antenna nets on top.

**Lab 8: my first GHDL compile failed before compiling anything:**
```
FATAL:   container creation failed: mount /var/tmp/<user>->/var/tmp/<user> error: while mounting /var/tmp/<user>: mount source /var/tmp/<user> doesn't exist
```

**Lab 9: half of my placement jobs sat in the queue for almost three hours:**
```
730732    place_H3750  PD       0:00 (QOSMaxCpuPerUserLimit)
```

**Lab 10: signoff failed with no error message.** `sacct` reported the job as failed, but the log simply stopped in the middle of LVS output, and `final/` had no GDS to build the macro kit from:
```
735679         lab10_signoff     FAILED      1:0 2026-11-05T13:50:22   05:45:31
```

**Labs 10–11: antenna violations left in the core after routing:**
```
* Antenna
Failed 𐄂
Pin violations: 6
Net violations: 5
```

**Lab 11: hundreds of Magic DRC errors on the assembled chip:**
```
Error while reading cell "CF_SRAM_1024x32_macro" (byte position 44100): Unknown layer/datatype in boundary, layer=67 type=10
245 Magic DRC errors found. - deferred
```

**Lab 12: setup stuck around 51.5 ns (R1–R2).** Two rounds of post-route repair gained only 0.76 ns; 6 paths still failed at max_ss, and the failing paths in `max.rpt` were full of `clkdlybuf4s25_1` cells.

**Lab 12: OpenROAD crashed in global routing, twice:**
```
[GRT-0183] heap underflow during 3D maze routing
```

**Lab 12: the 3400 µm chip failed KLayout DRC with one m3.2 (met3 spacing) error:**
```
"klayout__drc_error__count": 1,
```
The error stayed at the same coordinate even after a chip re-run that changed the whole global route.

## 3. How each problem was resolved

**Worst day (R4).** Instead of trying another margin, I went back to the signoff `max.rpt`. The failing path was a multiplier path through 15 buffers, about 9.8 ns of wire and buffer delay, and `resolved.json` showed `PL_TIMING_DRIVEN: false`. Every round had restarted after placement, so the tools could resize and buffer cells but never move them. Restarting from global placement with `PL_TIMING_DRIVEN: true` met 48 ns with +1.224 ns of slack, and a 47 ns target then closed at 47.00 ns.

**GHDL mount error (Lab 8).** The FATAL line showed GHDL runs in a container whose bind-mount source did not exist. `mkdir -p /var/tmp/$USER` fixed it, and I added the same line to every batch script, because compute nodes can be missing the directory too. That line stayed in our scripts through Lab 12.

**Queued jobs (Lab 9).** `squeue` named a per-user CPU limit, not a lack of nodes. `sacctmgr` showed my scripts forced the `olympus-academic` QOS (6 CPUs per user) while my account also had `olympus-academic-grad` (16 CPUs). I used the right QOS for each kind of job from then on: grad for core flows, academic for chip runs.

**Silent signoff failure (Lab 10).** A log that just stops points to the disk, not the tool, and `df` showed 0 bytes free. The home server compresses files, so `du` showed 27 GB while the quota counts the logical size (`du --apparent-size` gave exactly 50 GB). I freed space and re-ran only the last step (1 m 38 s) instead of the whole 5.7 h signoff. In Lab 11 I moved all our runs to the 250 GB team storage for good.

**Antenna (Labs 10–11).** The repair history showed the router was converging (1234 → 141 → 18 → 5 nets) but ran out of its 3 default iterations. With `DRT_ANTENNA_REPAIR_ITERS: 6` it reached 0 at iteration 4, with timing, DRC and LVS unchanged, so Lab 11 started from a clean macro.

**Magic DRC (Lab 11).** I mapped every Magic marker to its coordinates: 123 inside one SRAM, 122 inside the other, none in our core or glue. Magic cannot read the SRAM's layers 67/68/69, while KLayout (the signoff DRC) reads them and reports 0, and LVS matches uniquely. So these are GDS-reading artifacts in the vendor macro, which I documented instead of trying to fix.

**Setup stuck at ~51.5 ns (Lab 12).** The repair_design report showed all ~48k fanout buffers were `clkdlybuf4s25_1`; the PDK's `drc_exclude.cells` excludes clkdlybuf4s15/18 but not s25/s50. Adding the four s25/s50 variants to `EXTRA_EXCLUDED_CELLS` made the buffers `buf_1` and took the period from 51.55 to 50.13 ns.

**GRT-0183 (Lab 12).** Both crashes happened inside GRT's antenna-diode repair, so I set `RUN_ANTENNA_REPAIR: false` and left antenna repair to the detailed router's 10-iteration loop, which took the core from 3693 antenna nets to 0. This was the Lab 11 antenna lesson applied again.

**KLayout m3.2 on the 3400 µm chip (Lab 12).** I measured the pin and wire geometry at the error. The core sits at (130, 130), and 130 is not a multiple of the 0.68 µm met3 pitch, so every core met3 pin was 0.12 µm off the chip's routing tracks; one core wire end also overhung its pin by 35 nm, leaving a 0.17 µm gap where 0.3 µm is required. A custom `FP_TRACKS_INFO` that shifts the chip's met3 tracks by 0.12 µm fixed it, and the next chip run had KLayout 0.

**What I would redo.**
- **Check the placement settings first.** I spent four rounds tuning the stages after placement before checking whether placement itself knew about timing. Reading `resolved.json` at the start of Lab 12 would have saved several days of runs.
- **Look at which cells the tools insert from the first run.** The clkdlybuf problem was already in the repair_design report of the Lab 10 run; a quick count of cell types would have found it two labs earlier.
- **Plan disk and job limits on day one.** Three of my problems (the queue in Lab 9, the full quota in Lab 10, a route stage killed at the 12-hour limit in Lab 12) came from limits I could have checked before the first long run.
- **Settle the floorplan earlier.** Running 3600 and 3400 µm side by side every round doubled the compute and filled over 200 GB of our 250 GB; the extra 4.7% of die area was not worth the antenna and DRC risk it brought.
