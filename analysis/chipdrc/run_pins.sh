#!/bin/bash
source <course-scratch>/kit/env.sh >/dev/null 2>&1 || true
mkdir -p /var/tmp/$USER; cd ~/ecen689ASIC/explore/chipdrc
X=<runs>/explore_runs
for r in RUN_PGRT4_H3400 RUN_PGRT3_H3600 RUN_PGRT3_H3400; do
 GDS=$X/$r/final/gds/microwatt_top.gds nice singularity exec "$OL_SIF" klayout -b -r pins_kl.py > pins_$r.txt 2>&1 &
done; wait
