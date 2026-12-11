# 4. OpenROAD GRT-0183 crash and antenna repair

## Symptom
The first timing-driven run (R5) died in global routing:

```
[GRT-0183] heap underflow during 3D maze routing
```

- Attempt 1 crashed on net `clknet_leaf_4334_clk`, after 644 diodes had been inserted.
- Attempt 2, with `GRT_ANTENNA_REPAIR_MARGIN: 15`, crashed again on `core_0.mmu_0.tlb`.

## Diagnosis
Both crashes were raised inside the global router's antenna-diode repair pass, which re-routes
nets after inserting diodes. The timing-driven placement was denser (49.1% vs 45.0% utilization),
which made that re-route harder. Changing the margin moved the crash to another net, so it was
not caused by one bad net.

## Fix
```yaml
RUN_ANTENNA_REPAIR: false        # skip the GRT-stage diode pass
DRT_ANTENNA_REPAIR_ITERS: 10     # let the detailed router's repair loop do the work
```
Antenna violations through the detailed-routing loop:

| Run | Iterations to converge | Antenna violations |
|---|---|---|
| R5 core (48 ns) | 7 | 3693 → 509 → 70 → 13 → 1 → 2 → 0 |
| R6 core (47 ns) | ≤ 10 | 4658 → … → 10 → 0 |

Turning the GRT pass off cost nothing. The earlier R4 run, with it on, ended with 2 nets it
could not fix.

Removing a step shifts LibreLane's step numbering, so later resumed stages used automatic
step lookup. The failed step folders also had to be moved out of the run directory entirely,
because LibreLane still reads renamed folders.

## Antenna blind spot on the 3400 µm core
The shorter core kept 4 antenna nets after all 10 iterations. I walked each net's metal islands
in etch order ([analysis/ant_ptd3400/](../analysis/ant_ptd3400/)):

| Net | Layer, ratio vs limit | Unprotected segment | Diodes on net |
|---|---|---|---|
| net154757 | met2, 2.51× | 179 µm met2 | 10 |
| `_195992_` | met1, 1.29× | 92 µm met1 | 9 |
| net212546 | met1, 1.19× | 85 µm met1 | 10 |
| net142267 | met1, 1.04× | 74 µm met1 | 15 |

Every iteration added a diode next to the gate, but the router connected each diode through the
**layer above** the long wire. When the long wire is etched, that upper layer does not exist yet,
so the wire is still unprotected. More iterations cannot fix this. It was one of the reasons I froze
the 3600 µm core, which had 0 antenna violations.
