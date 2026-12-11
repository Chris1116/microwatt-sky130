# 1. Architecture and floorplan

## Design

| Block | What it is |
|---|---|
| CPU core (`microwatt_top`) | Microwatt 64-bit POWER ISA core, FPU off, 16-line instruction and data caches. Hardened as one macro. |
| Memory | Two 1024 × 32 SRAM hard macros (vendor IP, not in this repo), on the core's Wishbone data bus |
| Chip top | Glue logic: a small boot ROM (18 flip-flops) and the SRAM data path (64 AND2 gates) between the core and the SRAMs |

The design is built hierarchically. The core is hardened first as a macro (routing up to met4,
no met5 power), then placed with the two SRAMs in the chip-level run.

## Choosing the configuration

I synthesized seven cache configurations and ran the course benchmark on each:

| Configuration | Synthesized cell area | Benchmark |
|---|---|---|
| **I16 / D16 (chosen)** | **4,465,264 µm²** | 419 cycles |
| I16 / D32 | 4.86 M µm² | 419 cycles |
| I64 / D64 | 6.86 M µm² | 419 cycles |

All seven ran the benchmark in 419 cycles, so larger caches bought nothing on this workload and
I16/D16 is the smallest. The FPU was removed to save area.

To see when larger caches *would* matter, I wrote small POWER assembly benchmarks
(instruction-footprint and sort kernels) and ran them on the 16/32-line combinations in GHDL
simulation ([analysis/cache_bench/](../analysis/cache_bench/)):

- Instruction loops gained only once the loop outgrew the 16-line I-cache
  (1536 B loop: 17,527 → 15,031 cycles with 32 lines).
- Sorting 1536 B gained about 1% from a 32-line D-cache (227,951 → 225,719 cycles).

## Core height sweep

The core width was fixed at 2900 µm. I swept the height with a parameterized placement script:

| Height (µm) | Formula utilization | Placed utilization | Result |
|---|---|---|---|
| 2800 | 54.99% | 65.7% | Placed |
| 3200 | 48.12% | 57.8% | Placed; global route 0 overflow on every layer |
| 3400 | 45.29% | 54.5% | Carried through optimization; chip-level issues (below) |
| 3450 | 44.63% | 53.9% | Placed |
| **3600** | **42.77%** | **51.7%** | **Chosen: routed, signoff clean** |
| 3750 | 41.06% | 49.7% | Placed |
| 4050 | 38.02% | 46.2% | Placed |

Formula utilization = cell area / (2900 × height). Placed utilization is read from the
detailed-placement log and includes buffers and tap cells.

The RUDY estimate shows a hotspot at every height, but the real global route of the denser
3200 µm core still had 0 overflow. 3600 µm is sparser than that.

| RUDY congestion map, 3600 µm core | Global-routing congestion, 3200 µm core |
|---|---|
| ![RUDY](images/rudy_3600.png) | ![GRT](images/grt_congestion_3200.png) |

I carried two heights through all optimization rounds:

| | 3600 µm core | 3400 µm core |
|---|---|---|
| Chip die | 3160 × 4280 µm | 3160 × 4080 µm (4.7% smaller) |
| Best period | **47.00 ns** | 48.00 ns |
| Core antenna violations | 0 | 4 (router blind spot, see [doc 4](04-grt-crash-and-antenna.md)) |
| Chip-level DRC | Clean | Needed a custom met3 track file ([doc 5](05-chip-integration-and-signoff.md)) |

The 3600 µm version was frozen. It was faster and fully antenna-clean, and the 4.7% area saving
did not justify the extra signoff risk.

## Chip floorplan (core height H = 3600)

- Core macro at (130, 130).
- Die height = H + 677 = 4280 µm.
- SRAM row at y = H + 290 = 3890 µm (x = 2050 and 2600), on the same side as the core's Wishbone data pins.
- met5 keep-out top = H + 140 = 3740 µm.
