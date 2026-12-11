#!/bin/bash
# Re-time the 13 Round-1 max_ff hold violators in both Round 1 and the baseline run.
source <course-scratch>/kit/env.sh >/dev/null 2>&1 || true
cd ~/ecen689ASIC/explore/hold18
export SCRIPTS_DIR=/nix/store/8y4m6wgn5kqlbig1qwnwbxijqqp0jwib-python3-3.13.9-env/lib/python3.13/site-packages/librelane/scripts
export _CURRENT_CORNER_NAME=max_ff_n40C_1v95
export _CURRENT_CORNER_LIBS=<course-scratch>/kit/pdk/ciel/sky130/versions/8afc8346a57fe1ab7934ba5a6056ea8b43078e71/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__ff_n40C_1v95.lib
export _CURRENT_CORNER_NETLISTS=""
T=<runs>
one() {  # <label> <stapostpnr dir>
  local D=$2
  read NL SDC SPEF < <(python3 -c "
import json,sys; s=json.load(open('$D/state_in.json')); print(s['nl'], s['sdc'], s['spef']['max_*'])")
  _TCL_ENV_IN=$(ls $D/max_ff_n40C_1v95/_env*.tcl) RUN_ENV_TCL=$(ls $D/max_ff_n40C_1v95/_env*.tcl) \
  CURRENT_NL=$NL _SDC_IN=$SDC _CURRENT_SPEF_BY_CORNER=$SPEF RUN_LABEL=$1 \
    nice singularity exec "$OL_SIF" sta -no_splash -exit paths.tcl > $1.txt 2>&1
}
one round1   $T/explore_runs/RUN_PGRT_H3600/54-openroad-stapostpnr &
one baseline $T/core_runs/RUN_H3600/53-openroad-stapostpnr &
wait
grep -E "^(===|PATH|Error)" round1.txt baseline.txt
