#!/bin/bash
# Re-time the Round 2 max_ss setup violators in Round 2 and the baseline (run on a compute node via srun).
source <course-scratch>/kit/env.sh >/dev/null 2>&1 || true
cd ~/ecen689ASIC/explore/ss6
export SCRIPTS_DIR=/nix/store/8y4m6wgn5kqlbig1qwnwbxijqqp0jwib-python3-3.13.9-env/lib/python3.13/site-packages/librelane/scripts
export _CURRENT_CORNER_NAME=max_ss_100C_1v60
export _CURRENT_CORNER_LIBS=<course-scratch>/kit/pdk/ciel/sky130/versions/8afc8346a57fe1ab7934ba5a6056ea8b43078e71/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__ss_100C_1v60.lib
export _CURRENT_CORNER_NETLISTS=""
export STARTCELL=_558805_
export ENDPOINTS="_564907_"
T=<runs>
one() {  # <label> <stapostpnr dir>
  local D=$2
  read NL SDC SPEF < <(python3 -c "
import json; s=json.load(open('$D/state_in.json')); print(s['nl'], s['sdc'], s['spef']['max_*'])")
  RUN_ENV_TCL=$(ls $D/$_CURRENT_CORNER_NAME/_env*.tcl) CURRENT_NL=$NL _SDC_IN=$SDC _CURRENT_SPEF_BY_CORNER=$SPEF RUN_LABEL=$1 \
    singularity exec "$OL_SIF" sta -no_splash -exit paths.tcl > $1.txt 2>&1
}
one round3 $T/explore_runs/RUN_PGRT3_H3600/48-openroad-stapostpnr &

wait
grep -E "^(===|PATH|Error)" round3.txt
