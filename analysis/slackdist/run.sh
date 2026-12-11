#!/bin/bash
source <course-scratch>/kit/env.sh >/dev/null 2>&1 || true
cd ~/ecen689ASIC/explore/slackdist
export SCRIPTS_DIR=/nix/store/8y4m6wgn5kqlbig1qwnwbxijqqp0jwib-python3-3.13.9-env/lib/python3.13/site-packages/librelane/scripts
export _CURRENT_CORNER_NAME=max_ss_100C_1v60
export _CURRENT_CORNER_LIBS=<course-scratch>/kit/pdk/ciel/sky130/versions/8afc8346a57fe1ab7934ba5a6056ea8b43078e71/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__ss_100C_1v60.lib
export _CURRENT_CORNER_NETLISTS=""
T=<runs>
one() {
  local D=$2
  read NL SDC SPEF < <(python3 -c "
import json; s=json.load(open('$D/state_in.json')); print(s['nl'], s['sdc'], s['spef']['max_*'])")
  RUN_ENV_TCL=$(ls $D/$_CURRENT_CORNER_NAME/_env*.tcl) CURRENT_NL=$NL _SDC_IN=$SDC _CURRENT_SPEF_BY_CORNER=$SPEF RUN_LABEL=$1 \
    singularity exec "$OL_SIF" sta -no_splash -exit dist.tcl > $1.txt 2>&1
}
one r3_h3600 $T/explore_runs/RUN_PGRT3_H3600/48-openroad-stapostpnr &
one r3_h3400 $T/explore_runs/RUN_PGRT3_H3400/48-openroad-stapostpnr &
one baseline $T/core_runs/RUN_H3600/53-openroad-stapostpnr &
wait
for f in r3_h3600 r3_h3400 baseline; do grep -E "^=== DIST|Error" $f.txt; grep "^GROUP" $f.txt | sort -k2 -n -r | head -8; done
