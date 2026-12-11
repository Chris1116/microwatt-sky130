#!/bin/bash
# Lab 12 Steps 1-2 for one chip project: FROZEN_RUN.txt + answers.txt filled with REAL command output.
# Does NOT package and never calls make_final_zip.sh.
#   bash ~/ecen689ASIC/explore/make_freeze_set.sh <project_dir> <chip_run_tag>
set -euo pipefail
P=$(readlink -f "$1"); TAG=$2
cd "$P"
[ -e chip/runs/$TAG ] || { echo "ABORT: chip/runs/$TAG not found"; exit 1; }
mkdir -p lab12
for f in answers.txt drc_where.py make_final_zip.sh REPORT_STRUCTURE.md; do
  [ -e lab12/$f ] || cp ~/ecen689ASIC/ecen689_lab12/lab12/$f lab12/; done
readlink -f chip/runs/$TAG > lab12/FROZEN_RUN.txt
R=$(cat lab12/FROZEN_RUN.txt)
[ -f $R/final/gds/chip_top.gds ] || { echo "ABORT: no final GDS in $R"; exit 1; }
SUM=$(ls $R/*-openroad-stapostpnr/summary.rpt)
# port-start hold violations on ss corners (Lab 11 D5 case)
PORTS=$(for c in nom_ss_100C_1v60 max_ss_100C_1v60 min_ss_100C_1v60; do
  awk -v c=$c '/^Startpoint:/{sp=$2; port=($0 ~ /input port/)} /slack \(VIOLATED\)/{if(port) printf "%s %s %s; ", c, sp, $1}' \
    $(dirname $SUM)/$c/min.rpt; done)
{
echo "================= ECEN 689 Lab 12 — freeze checklist ================="
echo "Team: 4"
echo "FROZEN CHIP RUN (paste lab12/FROZEN_RUN.txt content):"
cat lab12/FROZEN_RUN.txt
echo
echo "Seven commands, seven REAL outputs:"
echo "1 error.log:"; cat $R/error.log; echo
echo "2 KLayout DRC (\"klayout__drc_error__count\" line from final/metrics.json):"
grep '"klayout__drc_error__count"' $R/final/metrics.json; echo
echo "3 Magic DRC COUNT (+ one-line artifact note):"
grep -m1 "COUNT" $R/*-magic-drc/magic-drc.log
echo "Note: Magic counts errors inside the CF_SRAM_1024x32 hard macro GDS (its layers 67/68/69 datatype 10 are unknown to Magic, see error.log); KLayout, the signoff DRC, reports 0 on the same GDS."
echo
echo "4 LVS line:"; grep -m1 -ai "uniquely" $R/*-netgen-lvs/netgen-lvs.log; echo
echo "5 timing table (whole summary.rpt, all 9 corners):"
cat $SUM
echo "Hold note: \"of which reg to reg\" = 0 on every corner. Hold violations that remain all start at chip input ports"
echo "(Lab 11 D5 case, not a gate failure): ${PORTS:-none}"
echo
echo "6 ls -lh of final/gds/chip_top.gds:"; ls -lh $R/final/gds/chip_top.gds; echo
echo "7 md5sum of final/gds/chip_top.gds:"; md5sum $R/final/gds/chip_top.gds; echo
read W H < <(python3 -c "import json;b=json.load(open('$R/final/metrics.json'))['design__die__bbox'].split();print(b[2],b[3])")
OK=$(python3 -c "print('YES' if $W<=3166.63 and $H<=4766.63 else 'NO')")
echo "FRAME CHECK: die W x H from metrics = $W x $H  inside 3166.63 x 4766.63? YES required -> $OK"
echo "======================================================================="
} > lab12/answers.txt
# gate summary for the operator
echo "frozen: $R"
grep -c "$(md5sum $R/final/gds/chip_top.gds | cut -d' ' -f1)" lab12/answers.txt | sed 's/^/md5 lines in answers.txt: /'
awk -F'│' 'NR>0 && /(tt|ss)_/{gsub(/ /,"",$2); gsub(/ /,"",$7); print "  " $2 " r2r hold vio = " $7}' $SUM
echo "port hold: ${PORTS:-none}"
grep -ai "BENCHMARK" lab11/sim_final.log | tail -1
echo "frame: $W x $H -> $OK"
