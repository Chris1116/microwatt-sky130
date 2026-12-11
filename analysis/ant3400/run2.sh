#!/bin/bash
source <course-scratch>/kit/env.sh >/dev/null 2>&1 || true
mkdir -p /var/tmp/$USER
cd ~/ecen689ASIC/explore/ant3400
export ODB=<runs>/explore_runs/RUN_PGRT4_H3400/final/odb/microwatt_top.odb
nice singularity exec "$OL_SIF" openroad -no_splash -exit chk.tcl > chk.txt 2>&1 &
nice singularity exec "$OL_SIF" openroad -no_splash -exit -python wire.py > wire.txt 2>&1 &
wait
