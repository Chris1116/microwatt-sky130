#!/bin/bash
source <course-scratch>/kit/env.sh >/dev/null 2>&1 || true
mkdir -p /var/tmp/$USER; cd ~/ecen689ASIC/explore/chipdrc
GDS=<runs>/explore_runs/$1/final/gds/microwatt_top.gds nice singularity exec "$OL_SIF" klayout -b -r pins_kl.py > pins_$1.txt 2>&1
