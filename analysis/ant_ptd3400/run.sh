#!/bin/bash
source <course-scratch>/kit/env.sh >/dev/null 2>&1 || true
mkdir -p /var/tmp/$USER
cd ~/ecen689ASIC/explore/ant_ptd3400
export ODB=<runs>/explore_runs/RUN_PTD_H3400/36-openroad-detailedrouting/microwatt_top.odb
export NETS="net154757 _195992_ net212546 net142267"
nice singularity exec "$OL_SIF" openroad -no_splash -exit net.tcl > net.txt 2>&1 &
nice singularity exec "$OL_SIF" openroad -no_splash -exit -python wire.py > wire.txt 2>&1 &
wait
