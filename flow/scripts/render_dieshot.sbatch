#!/bin/bash
#SBATCH --job-name=dieshot_l12
#SBATCH --partition=adademic
#SBATCH --qos=olympus-academic
#SBATCH --cpus-per-task=4
#SBATCH --mem=48G
#SBATCH --time=02:00:00
#SBATCH --output=lab12/dieshot_%j.log
# Lab 12 Step 3: labeled die shot from the FROZEN run (read-only on the run).
source <course-scratch>/kit/env.sh || true
set -euo pipefail
cd "$SLURM_SUBMIT_DIR"
mkdir -p /var/tmp/$USER lab12/dieshot
R=$(cat lab12/FROZEN_RUN.txt)
LYP=$(ls $PDK_ROOT/ciel/sky130/versions/*/sky130A/libs.tech/klayout/tech/sky130A.lyp | head -1)
CELLS=lab12/dieshot/glue_cells.txt
awk '/^COMPONENTS/{f=1;next} /^END COMPONENTS/{f=0} f' $R/final/def/chip_top.def | tr -d '\n' | tr ';' '\n' \
  | grep -vE 'clkload|TAP|tapvpwr|fill|decap|FILLER|PHY_|ENDCAP|u_core |i_sram ' \
  | grep -oE '^ *- [^ ]+ [^ ]+.*\( [0-9-]+ [0-9-]+ \)' \
  | awk '{for(i=1;i<=NF;i++) if($i=="("){x=$(i+1);y=$(i+2)}; print $3, x, y}' \
  | grep -vE 'diode|__buf_|dlygate|clkbuf|conb|clkdlybuf' > $CELLS
echo "glue logic cells: $(wc -l < $CELLS)"
singularity exec "$OL_SIF" klayout -zz -r lab12/render_dieshot.py \
  -rd gds=$R/final/gds/chip_top.gds -rd lyp=$LYP -rd cells=$CELLS \
  -rd out=lab12/die_annotated.png -rd outraw=lab12/dieshot/chip_raw.png
ls -l lab12/die_annotated.png lab12/dieshot/
