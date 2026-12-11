#!/bin/bash
# Build an ISOLATED chip-assembly project folder from an exploration core run, so a
# Lab 12 freeze candidate can be made without touching ~/ecen689ASIC/ecen689_lab8.
#   bash setup_chip_variant.sh <core_run_dir> <project_dir> <chip_run_tag>
# The project folder mirrors what lab12/make_final_zip.sh expects:
#   macro_kit/ (PROVENANCE.txt, metrics.json), chip/ (config.yaml, src/, macros/, runs ->),
#   microwatt_src/, lab11/ (scripts + sim_final.log)
# Nothing in ecen689_lab8 or in the core run is modified (both are only read).
set -euo pipefail
CORE=$(readlink -f "$1"); P=$2; TAG=$3
L8=~/ecen689ASIC/ecen689_lab8
S=<course-scratch>
CR=<runs>/chip_runs
umask 022
[ -e "$P" ] && { echo "ABORT: $P exists"; exit 1; }
[ -e "$CR/$TAG" ] && { echo "ABORT: chip run $CR/$TAG exists"; exit 1; }
F=$CORE/final
[ -f $F/gds/microwatt_top.gds ] || { echo "ABORT: no final GDS in $CORE"; exit 1; }
mkdir -p "$P"; cd "$P"

# 1. macro_kit - same files as lab10/extract_macro.sh, but from the given core run
K=macro_kit; mkdir -p $K/lib $K/spef
cp $F/gds/microwatt_top.gds $F/lef/microwatt_top.lef $F/nl/microwatt_top.nl.v $K/
cp $F/sdc/microwatt_top.sdc $K/ 2>/dev/null || true
cp -r $F/lib/. $K/lib/; cp -r $F/spef/. $K/spef/
cp $F/metrics.json $K/
cp $CORE/*-openroad-stapostpnr/summary.rpt $K/timing_summary.rpt
{ echo "source run: $CORE"; date; md5sum $K/microwatt_top.gds; } > $K/PROVENANCE.txt
for f in microwatt_top.gds microwatt_top.lef microwatt_top.nl.v; do cmp $F/*/$f $K/$f; done
echo "macro_kit OK: $(cat $K/PROVENANCE.txt | tail -1)"

# 2. sources, scripts and the Lab 11 benchmark log (RTL unchanged -> sim not redone)
rsync -a --exclude='work-obj*.cf' $L8/microwatt_src/ microwatt_src/
mkdir -p lab11
cp $L8/lab11/{chip_top.v,CF_SRAM_1024x32_bb.v,config_chip_template.yaml,WAIVER_TEMPLATE.md,sim_final.log,render_dieshot.py} lab11/

# 3. chip workspace - same as lab11/setup_chip.sh, but from THIS macro_kit
mkdir -p chip/src chip/macros
cp lab11/chip_top.v lab11/CF_SRAM_1024x32_bb.v chip/src/
cp $S/kit/sram_kit/hdl/bus_wrapper/CF_SRAM_1024x32_wb_wrapper.v chip/src/
cp $S/kit/sram_kit/hdl/controllers/ram_controller_wb.v chip/src/
cp $K/microwatt_top.gds $K/microwatt_top.lef $K/microwatt_top.nl.v chip/macros/
cp -r $K/lib chip/macros/corelib
cp $S/kit/sram_kit/gds/CF_SRAM_1024x32.gds $S/kit/sram_kit/lef/CF_SRAM_1024x32.lef chip/macros/
cp $S/kit/sram_kit/lib/CF_SRAM_1024x32_tt_180V_25C.lib chip/macros/
ln -sfn $CR chip/runs

# 4. chip config: start from the Lab 11 chip config (same H geometry) and check H + clock
cp $L8/chip/config.yaml chip/config.yaml
H=$(python3 -c "import json;print(int(float(json.load(open('$K/metrics.json'))['design__die__bbox'].split()[3])))")
CP=$(python3 -c "import json;print(json.load(open('$CORE/resolved.json'))['CLOCK_PERIOD'])")
echo "core H = $H, core CLOCK_PERIOD = $CP"
# Lab 11 Step 2 worksheet (manual + config template; answers.txt template offsets are 100 um short):
#   die height = H + 677 rounded UP to 10 um, SRAM row y = H + 290, met5 keepout top = H + 140
DH=$(( ( (H + 677 + 9) / 10 ) * 10 )); SY=$((H + 290)); MK=$((H + 140))
[ $DH -le 4766 ] || { echo "ABORT: die height $DH exceeds the 4766.63 frame"; exit 1; }
sed -i -E "s/^DIE_AREA: \[0, 0, 3160, [0-9]+\]/DIE_AREA: [0, 0, 3160, $DH]/" chip/config.yaml
sed -i -E "s/(u_sram_(lo|hi)\.i_sram: \{ location: \[[0-9]+, )[0-9]+\]/\1$SY]/" chip/config.yaml
sed -i -E "s/^(  - \[met5, 120, 120, 3040, )[0-9]+\]/\1$MK]/" chip/config.yaml
echo "worksheet: H=$H  die=3160x$DH  SRAM y=$SY  met5 keepout top=$MK"
[ $(grep -cE "DIE_AREA: \[0, 0, 3160, $DH\]|i_sram: \{ location: \[[0-9]+, $SY\]|met5, 120, 120, 3040, $MK\]" chip/config.yaml) = 4 ] || { echo "ABORT: worksheet edit did not apply to all 4 lines"; exit 1; }
sed -i "s/^CLOCK_PERIOD: [0-9.]*/CLOCK_PERIOD: $CP/" chip/config.yaml
grep -nE "^CLOCK_PERIOD|^DIE_AREA|i_sram:|met5," chip/config.yaml

# 5. assembly job: own QOS pool (olympus-academic, 6 CPU), explicit run tag
cat > lab11/assemble_variant.sbatch <<EOF
#!/bin/bash
#SBATCH --job-name=chip_$TAG
#SBATCH --partition=adademic
#SBATCH --qos=olympus-academic
#SBATCH --cpus-per-task=6
#SBATCH --mem=96G
#SBATCH --time=12:00:00
#SBATCH --output=flow_chip_%j.log
source <course-scratch>/kit/env.sh || true
umask 022
cd "\$SLURM_SUBMIT_DIR/chip"
lane config.yaml --run-tag $TAG
EOF
echo "project ready: $P  (launch: cd $P && sbatch lab11/assemble_variant.sbatch)"
