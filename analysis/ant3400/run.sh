#!/bin/bash
source <course-scratch>/kit/env.sh >/dev/null 2>&1 || true
mkdir -p /var/tmp/$USER
cd ~/ecen689ASIC/explore/ant3400
R=<runs>/explore_runs/RUN_PGRT4_H3400
ODB=$R/final/odb/microwatt_top.odb NETS="${NETS:-net15511}" nice singularity exec "$OL_SIF" openroad -no_splash -exit net.tcl > net.txt 2>&1
