#!/bin/bash
source <course-scratch>/kit/env.sh >/dev/null 2>&1 || true
mkdir -p /var/tmp/$USER; cd ~/ecen689ASIC/explore/chipdrc
for r in RUN_CHIP_R4_H3400 RUN_CHIP_R4_H3400_GA02; do
ODB=<runs>/chip_runs/$r/final/odb/chip_top.odb nice singularity exec "$OL_SIF" openroad -no_splash -exit -python near.py > near_$r.txt 2>&1 &
done; wait
