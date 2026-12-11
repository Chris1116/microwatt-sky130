#!/bin/bash
source <course-scratch>/kit/env.sh >/dev/null 2>&1 || true
cd ~/ecen689ASIC/explore/porthold
export SCRIPTS_DIR=/nix/store/8y4m6wgn5kqlbig1qwnwbxijqqp0jwib-python3-3.13.9-env/lib/python3.13/site-packages/librelane/scripts
export _CURRENT_CORNER_NAME=max_ss_100C_1v60 _CURRENT_CORNER_NETLISTS=""
STD=<course-scratch>/kit/pdk/ciel/sky130/versions/8afc8346a57fe1ab7934ba5a6056ea8b43078e71/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__ss_100C_1v60.lib
C=<runs>/chip_runs
one() {  # <label> <chip run> <project dir>
  local D=$(ls -d $2/*-openroad-stapostpnr | tail -1)
  read NL SDC SPEF < <(python3 -c "
import json; s=json.load(open('$D/state_in.json')); print(s['nl'], s['sdc'], s['spef']['max_*'])")
  _CURRENT_CORNER_LIBS="$STD $3/chip/macros/corelib/max_ss_100C_1v60/microwatt_top__max_ss_100C_1v60.lib $3/chip/macros/CF_SRAM_1024x32_tt_180V_25C.lib" \
  RUN_ENV_TCL=$(ls $D/max_ss_100C_1v60/_env*.tcl) CURRENT_NL=$NL _SDC_IN=$SDC _CURRENT_SPEF_BY_CORNER=$SPEF RUN_LABEL=$1 \
    singularity exec "$OL_SIF" sta -no_splash -exit port.tcl > $1.txt 2>&1
}
one lab11 $C/RUN_2026-11-13_15-45-34 ~/ecen689ASIC/ecen689_lab8 &
one r3    $C/RUN_CHIP_R3_H3600       ~/ecen689ASIC/proj_r3_h3600 &
wait
grep -E "^===|slack|Error" lab11.txt r3.txt
