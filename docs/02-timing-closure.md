# 2. Timing closure: 52.31 → 47.00 ns

**Metric.** Achieved period = `CLOCK_PERIOD` + max(0, −WNS) at the worst corner (max_ss: slow
process, 100 °C, 1.60 V). The benchmark runs a fixed 419 cycles, so a shorter period means a faster
chip.

**Method.** One or two settings changed per round, so every result can be traced to its cause.
Each round resumed the flow from a saved step instead of re-running from synthesis. This mattered
because a full core run takes about a day on the cluster, and jobs are capped at 12 hours.

![Clock period by round](images/period_by_round.svg)

## Round by round

| Round | Resumed from | Change | max_ss WNS | Period |
|---|---|---|---|---|
| Baseline | — | Reference flow, 50 ns target | −2.307 | 52.31 |
| R1 | after placement | `RUN_POST_GRT_RESIZER_TIMING: true` | −1.674 | 51.67 |
| R2 | after placement | Setup margin 2.0 ns, hold margin 0.15 ns | −1.549 | 51.55 |
| R3 | after placement | `EXTRA_EXCLUDED_CELLS`: clkdlybuf4s25/s50 | −0.130 | 50.13 |
| R4 | after placement | `CLOCK_PERIOD: 48` | −2.177 | 50.18 |
| R5 | before global placement | `PL_TIMING_DRIVEN: true`, 48 ns | **+1.224** | 48.00 |
| R6 | before global placement | `CLOCK_PERIOD: 47` | **+0.868** | **47.00** |

### R1–R2: repair after routing
The default flow repairs setup after clock-tree synthesis and never again. Routing then
lengthens wires and timing fails again. Adding a post-global-route repair, then over-repairing
by 2 ns to absorb the remaining growth, gained 0.76 ns in total. R1 also showed new hold
violations at the fast corner, so R2 raised the hold margin as well.

### R3: the delay-cell problem (−1.42 ns, largest single gain)
Six paths still failed, all starting at the same multiplier register. Breaking the worst path
down showed that half of its 14-cell buffer tree was `clkdlybuf4s25_1`, a cell designed to *add*
delay. Every one of the 48,016 fanout buffers in the design was this cell.
Full analysis: [03-delay-cell-buffers.md](03-delay-cell-buffers.md).

### R4: tightening the target alone does nothing
Achieved period can never go below `CLOCK_PERIOD`, so I lowered the target to 48 ns. After CTS
the estimate looked closed (−2.69 repaired to +0.11 ns). After routing it fell back to 50.18 ns.
The critical path now went through 15 buffer stages (about 9.8 ns of wire and buffer delay).

`resolved.json` showed `PL_TIMING_DRIVEN: false`. Every round so far had restarted *after*
placement, so the resizer could resize and add buffers but could never move cells closer together.

### R5: timing-driven placement (−2.18 ns)
Restarting from global placement with timing-driven mode changed everything:

| | R4 (48 ns, untimed placement) | R5 (48 ns, timing-driven) |
|---|---|---|
| Post-CTS setup violations | 59 endpoints | 0 |
| Signoff max_ss WNS | −2.177 | **+1.224** |
| Setup-violating endpoints | 15 | 0 |
| max_ss slew violations | 174,252 | 110,515 (−36%) |
| Utilization after placement | 45.0% | 49.1% |

The early estimate finally matched signoff, because the long wires that grew after extraction
were gone. The denser placement had a side effect: it triggered an OpenROAD crash in global
routing ([04-grt-crash-and-antenna.md](04-grt-crash-and-antenna.md)).

### R6: spend the slack
With 1.2 ns of spare slack, I lowered the target to 47 ns. The post-CTS critical path did not
change (20.15 → 20.12 ns at the typical corner), so the slack simply carried over: signoff WNS
+0.868 ns, achieved period **47.00 ns**.

## Final timing (chip, 9 corners)

| Corner | Setup WS (ns) | Reg-to-reg hold WS (ns) |
|---|---|---|
| max_ss_100C_1v60 | 18.179 | 1.763 |
| nom_ss_100C_1v60 | 19.277 | 2.037 |
| min_ss_100C_1v60 | 20.357 | 2.362 |
| max_ff_n40C_1v95 | 29.875 | 0.153 |
| nom_tt_025C_1v80 | 27.100 | 0.955 |

(Full table in [results/frozen/chip/sta_summary.rpt](../results/frozen/chip/sta_summary.rpt).
The chip-level setup slack is large because the chip top only holds glue logic. The core's own
max_ss slack is the +0.868 ns above.)

The only hold violations are two chip input ports at max_ss (`rst` −0.692 ns, `ext_irq` −0.264 ns).
They depend on the SDC's assumed input delay for off-chip signals, not on internal register paths.

## Lessons

1. The two large gains came from finding blind spots (cell choice, untimed placement), not from turning margins.
2. Post-CTS and post-GRT estimates are optimistic. Judge every change at signoff.
3. Check `resolved.json` first: the settings the flow actually used explain more than the logs.
