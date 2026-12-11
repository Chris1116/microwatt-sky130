#!/bin/bash
source <course-scratch>/kit/env.sh >/dev/null 2>&1 || true
mkdir -p /var/tmp/$USER; cd ~/ecen689ASIC/explore/chipdrc
C=<runs>/chip_runs
GDS=$(ls $C/RUN_CHIP_R4_H3400_GA02/final/klayout_gds/*.gds | head -1) nice singularity exec "$OL_SIF" klayout -b -r near_kl.py > kl_GA02.txt 2>&1
