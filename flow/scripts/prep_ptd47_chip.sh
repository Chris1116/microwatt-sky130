#!/bin/bash
# Prepare (NOT submit) the PTD47 H3600 chip project once RUN_PTD47_H3600 signoff is done.
# Run on olympus:  bash ~/ecen689ASIC/explore/prep_ptd47_chip.sh
# Recipe = RUN_CHIP_PTD_H3600_ANT (passed every gate): Lab 11 chip config + CLOCK_PERIOD from the core
#          + DRT_ANTENNA_REPAIR_ITERS 10. H3600 chips never needed the met3 tracks file.
# If the pin scan finds a SMALL overhang (<= 0.035 um), add the tracks file before submitting:
#   cp ~/ecen689ASIC/proj_r4_h3400c/chip/tracks_core_aligned.info $P/chip/
#   echo 'FP_TRACKS_INFO: dir::tracks_core_aligned.info' >> $P/chip/config.yaml
# After review:  cd ~/ecen689ASIC/proj_ptd47_h3600 && sbatch lab11/assemble_variant.sbatch
set -euo pipefail
X=<runs>/explore_runs
CORE=$X/RUN_PTD47_H3600
P=~/ecen689ASIC/proj_ptd47_h3600
TAG=RUN_CHIP_PTD47_H3600
REF=~/ecen689ASIC/proj_ptd_h3600_ant      # proven H3600 chip recipe
E=~/ecen689ASIC/explore

[ -f $CORE/final/gds/microwatt_top.gds ] || { echo "ABORT: core signoff not finished (no final GDS)"; exit 1; }

# 0. core sanity: is it really better than 48.00 and clean?
python3 - "$CORE" <<'PY'
import json,sys,glob
m=json.load(open(sys.argv[1]+"/final/metrics.json"))
cp=json.load(open(sys.argv[1]+"/resolved.json"))["CLOCK_PERIOD"]
wns=m.get("timing__setup__ws__corner:max_ss_100C_1v60")
print(f"CLOCK_PERIOD {cp}  max_ss setup WS {wns}  -> achieved {cp+max(0,-wns):.2f} ns  (current best 48.00)")
for k in ["timing__hold__ws","antenna__violating__nets","klayout__drc_error__count","magic__drc_error__count",
          "design__lvs_error__count","route__drc_errors","power__total","design__die__bbox"]:
    print(f"  {k} = {m.get(k)}")
lvs=glob.glob(sys.argv[1]+"/*-netgen-lvs/netgen-lvs.log")
print("  LVS:", [l.strip() for l in open(lvs[0]) if "uniquely" in l.lower()][:1] if lvs else "no LVS log")
PY

# 1. right-edge met3 pin-overhang scan
echo "--- pin-overhang scan (danger = overhang <= 0.035 um)"
srun --qos=olympus-academic --partition=adademic -c 2 --mem=16G -t 00:30:00 \
     bash $E/chipdrc/run_pins1.sh RUN_PTD47_H3600 </dev/null || echo "WARN: pin scan failed (non-fatal)"
grep -E "overhang|RIGHT-EDGE" $E/chipdrc/pins_RUN_PTD47_H3600.txt || true

# 2. isolated chip project (setup script sets CLOCK_PERIOD from the core's resolved.json)
bash $E/setup_chip_variant.sh $CORE $P $TAG

# 3. same antenna setting as the proven H3600 chip
cat >> $P/chip/config.yaml <<'YAML'

# RUN_CHIP_PTD_H3600 ran out of the default 3 DRT antenna iterations (1 net left) -> allow 10
DRT_ANTENNA_REPAIR_ITERS: 10
YAML

echo "--- config diff vs proven recipe ($REF) - expect only CLOCK_PERIOD / comments to differ"
diff $REF/chip/config.yaml $P/chip/config.yaml || true
echo "--- ready. Submit:  cd $P && sbatch lab11/assemble_variant.sbatch"
