# Microwatt POWER CPU on SkyWater 130 nm — RTL to GDSII

I took the open-source [Microwatt](https://github.com/antonblanchard/microwatt) 64-bit POWER
CPU from VHDL source through physical design with an open-source flow (LibreLane / OpenROAD).
The result is a tapeout-ready chip layout on the SkyWater sky130 process. I then spent six rounds
of timing optimization cutting the worst-case clock period from **52.31 ns to 47.00 ns
(10.2% faster)**, with every signoff check clean.

This was a graduate ASIC design course project (ECEN 689). This repository documents the parts
I owned: the physical-design flow runs, the timing-closure work and the signoff debugging.

![Labeled die shot](docs/images/die_annotated.png)

*Final chip, 3.16 × 4.28 mm: CPU core macro (cyan), two 4 KB SRAM macros (yellow), top-level glue logic (green).*

## Results

| | |
|---|---|
| Process / flow | SkyWater sky130 (130 nm), LibreLane: Yosys, OpenROAD, KLayout, Magic, Netgen |
| Design | Microwatt POWER ISA core (FPU off, 16-line I/D caches) + 2 × 1024×32 SRAM macros |
| Core macro | 2900 × 3600 µm |
| Chip die | 3160 × 4280 µm (13.5 mm²) |
| Clock period, worst corner (max_ss, 100 °C, 1.60 V) | **47.00 ns (21.3 MHz)**, setup slack +0.868 ns |
| Benchmark (gate-level sim) | PASS, 419 cycles → 19.7 µs |
| Signoff | KLayout DRC 0 · LVS match (unique) · antenna 0 · register-to-register hold clean on all 9 PVT corners |
| Core power (signoff estimate) | 326 mW |

## Timing closure

![Clock period by optimization round](docs/images/period_by_round.svg)

| Round | Change | Period | What I learned |
|---|---|---|---|
| Baseline | Course reference flow, 50 ns target | 52.31 ns | Setup failed by 2.3 ns at the slow corner |
| R1 | Setup repair after global routing | 51.67 ns | Routing adds delay after the last default repair step |
| R2 | Larger setup/hold repair margins | 51.55 ns | Over-repairing only buys a little |
| R3 | **Banned delay cells from buffering** | 50.13 ns | The tool had used a *delay* cell for all 48,016 fanout buffers ([details](docs/03-delay-cell-buffers.md)) |
| R4 | Tighter target (48 ns) only | 50.18 ns | No gain: placement was fixed, so the bottleneck was wire length |
| R5 | **Timing-driven placement** | 48.00 ns | Placement was the real bottleneck; slew violations fell 36% |
| R6 | 47 ns target | **47.00 ns** | The leftover slack converted into a faster clock |

The two biggest wins came from finding blind spots in the flow, not from tuning numbers:
a cell-selection problem (R3, −1.42 ns) and placement that ignored timing (R5, −2.18 ns).
The full story is in [docs/02-timing-closure.md](docs/02-timing-closure.md).

## Problems I debugged

- **Delay cells used as buffers.** I traced the 6 remaining failing paths back to the cell
  choice of the buffering step. The PDK's exclusion list missed two delay-cell families.
  → [docs/03-delay-cell-buffers.md](docs/03-delay-cell-buffers.md)
- **OpenROAD crash (GRT-0183 heap underflow)** during global routing, triggered by
  antenna-diode repair on the denser timing-driven placement. I worked around it by moving
  antenna repair to the detailed router, which converged from 4,658 violations to 0.
  → [docs/04-grt-crash-and-antenna.md](docs/04-grt-crash-and-antenna.md)
- **One DRC error (met3 spacing) on a smaller-die variant** that no routing setting could move.
  I measured the geometry and found the core's 130 µm offset is not a multiple of the 0.68 µm
  met3 track pitch. A custom track file fixed it.
  → [docs/05-chip-integration-and-signoff.md](docs/05-chip-integration-and-signoff.md)
- **Cluster and storage limits.** These included Slurm QOS CPU caps, a 12-hour job limit (I split
  the flow into resumable stages) and a disk quota that silently killed a signoff job.

## Repository layout

| Path | Contents |
|---|---|
| [docs/](docs/) | Write-ups: floorplan, timing closure, debugging, signoff |
| [flow/core/config.yaml](flow/core/config.yaml) | Final LibreLane config for the CPU core macro |
| [flow/chip/](flow/chip/) | Chip-level config and the custom met3 track file |
| [flow/scripts/](flow/scripts/) | Slurm and shell scripts to resume flow stages, build chip variants, render die shots and locate DRC markers |
| [analysis/](analysis/) | OpenROAD/OpenSTA Tcl and Python used for each investigation, with their outputs |
| [analysis/cache_bench/](analysis/cache_bench/) | Cache-size study (I/D cache lines 16 vs 32) with custom benchmarks |
| [results/frozen/](results/frozen/) | Metrics, STA summaries and the signoff checklist of the final run |
| [results/runs/RUN_INDEX.csv](results/runs/RUN_INDEX.csv) | Index of every core and chip run |
| [rtl/](rtl/) | Microwatt VHDL as configured for this design |
| [presentation/](presentation/) | Design review slides, final report and my individual report |

## What is not included

- **SRAM macro (CF_SRAM_1024x32) and its Wishbone wrappers.** These are proprietary IP
  (ChipFoundry) and are not redistributed. The final chip GDS contains them, so it is not
  published either.
- **Large flow outputs** (GDS, DEF, SPEF, OpenROAD databases). They are hundreds of MB to GB per run.

## Credits and licenses

- Microwatt: <https://github.com/antonblanchard/microwatt>. See that repository for its license.
- SkyWater sky130 PDK: Apache 2.0.
- LibreLane / OpenROAD and related tools are open source under their own licenses.
