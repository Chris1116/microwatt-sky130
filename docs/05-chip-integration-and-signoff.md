# 5. Chip integration and signoff

## Final signoff (frozen chip)

| Check | Tool | Result |
|---|---|---|
| DRC (signoff deck) | KLayout | 0 |
| LVS | Netgen | Circuits match uniquely |
| Antenna | OpenROAD | 0 (core and chip) |
| Setup | OpenSTA, 9 corners | 0 violations |
| Register-to-register hold | OpenSTA, 9 corners | 0 violations (worst +0.153 ns at max_ff) |
| Gate-level benchmark | GHDL | PASS, 419 cycles |

The completed checklist with real command output is in
[results/frozen/chip/signoff_checklist.txt](../results/frozen/chip/signoff_checklist.txt).

## Magic DRC markers inside the SRAM
Magic reported 245 DRC markers and 4 illegal overlaps, while KLayout reported 0. I mapped every
marker to its coordinates: 123 sat inside one SRAM, 122 inside the other, and none in the core or
glue logic. The SRAM GDS uses layers
67/68/69 datatype 10, which Magic cannot read. These markers are a reading artifact of the vendor
macro and are documented, not waived.

## A DRC error no routing setting could move (3400 µm chip)
The smaller-die chip failed KLayout with one met3 spacing error (m3.2). Re-running chip routing
with a different global-routing adjustment changed the whole route, but the error stayed at the
same coordinate.

**Measurement** ([analysis/chipdrc/](../analysis/chipdrc/)):

1. The core is placed at (130, 130), and 130 / 0.68 µm (met3 pitch) = 191.18, not an integer. Every
   core met3 pin was 0.12 µm off the chip's routing tracks, so the chip router had to jog to
   reach each pin. Its wire end sat about 0.07 µm above the pin edge.
2. On one pin (`wb_data_dat_r[56]`), the core's own met3 wire overhung the pin by 35 nm.
3. Together they left a 0.17 µm notch where met3 needs 0.3 µm spacing.

**Fix.** I wrote a chip tracks file that moves the met3 offset from 0.34 to 0.46 µm (= 130.34 mod
0.68), so the chip tracks line up with the core pins
([flow/chip/tracks_core_aligned_h3400.info](../flow/chip/tracks_core_aligned_h3400.info)). The next
chip run had KLayout 0. I also wrote a pin-overhang scan that flags risky pins before a chip run.
The frozen 3600 µm core had none, so it did not need the tracks file.

## Port hold at the slow corner
Two chip input ports, `rst` (−0.692 ns) and `ext_irq` (−0.264 ns), show hold violations at max_ss.
They come from the SDC's assumed input delay for off-chip signals, not from internal paths. The
core macro alone had 8 similar violations on `wb_insn_dat_r` inputs. These disappeared at chip
level, where the real SRAM drives those inputs and its data arrives later than the core-level
constraint assumed.

## Running on a shared cluster
- **12-hour job limit.** The flow was split into resumable stages (placement, CTS, global route,
  detailed route, signoff) with [flow/scripts/resume_stage.sbatch](../flow/scripts/resume_stage.sbatch).
- **QOS CPU caps.** Core flows ran on the 16-CPU QOS and chip runs on the 6-CPU QOS.
- **Disk quota.** A signoff job died silently when the home quota filled. The quota counts logical
  size, while `du` showed compressed size. I re-ran only the last step and moved all runs to larger
  shared storage.
