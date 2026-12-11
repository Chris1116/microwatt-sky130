#!/bin/bash
#SBATCH --partition=adademic
#SBATCH --qos=olympus-academic-grad   # 2026-11-18: default QOS became olympus-tunnel (4 CPU) - must be explicit
#SBATCH --cpus-per-task=8
#SBATCH --mem=64G
#SBATCH --time=12:00:00
#SBATCH --output=flow_%x_%j.log
# One stage of a resumed exploration run. Submit from the explore dir:
#   sbatch -J <name> ../resume_stage.sbatch <RUN_TAG> route <resume_state_json>
#   sbatch -J <name> ../resume_stage.sbatch <RUN_TAG> signoff
# NOTE: lane resumes from the most recently MODIFIED state_out.json (get_latest_file),
# not the highest step number, so the route stage passes the state explicitly.
source <course-scratch>/kit/env.sh || true   # env.sh's "module load" returns 127 in batch
mkdir -p /var/tmp/$USER
umask 022
cd "$SLURM_SUBMIT_DIR"
TAG=$1
case "$2" in
  route)
    [ -f "$3" ] || { echo "route needs an existing resume state json, got '$3'"; exit 2; }
    lane config.yaml --run-tag $TAG --with-initial-state "$3" --from OpenROAD.GlobalRouting --to OpenROAD.RCX ;;
  gpl)   # global placement .. mid-PNR STA, from an explicit pre-GPL state (Round 5: timing-driven placement)
    [ -f "$3" ] || { echo "gpl needs an existing resume state json, got '$3'"; exit 2; }
    lane config.yaml --run-tag $TAG --with-initial-state "$3" --from OpenROAD.GlobalPlacement --to OpenROAD.STAMidPNR ;;
  pnr)   # repair_design .. post-CTS resizer, from an explicit pre-repair_design state (~8.5 h)
    [ -f "$3" ] || { echo "pnr needs an existing resume state json, got '$3'"; exit 2; }
    lane config.yaml --run-tag $TAG --with-initial-state "$3" --from OpenROAD.RepairDesignPostGPL --to OpenROAD.ResizerTimingPostCTS ;;
  grt)   # global routing .. post-GRT resizer .. STA (resumes from the latest state, i.e. the pnr stage)
    lane config.yaml --run-tag $TAG --from OpenROAD.GlobalRouting --to OpenROAD.STAMidPNR-3 ;;
  grt_from)  # like grt, but from an explicit state json (used to retry after a failed grt stage)
    [ -f "$3" ] || { echo "grt_from needs an existing resume state json, got '$3'"; exit 2; }
    lane config.yaml --run-tag $TAG --with-initial-state "$3" --from OpenROAD.GlobalRouting --to OpenROAD.STAMidPNR-3 ;;
  drt_auto)  # detailed routing .. RCX (resumes from the latest state, i.e. the grt stage)
    lane config.yaml --run-tag $TAG --from OpenROAD.DetailedRouting --to OpenROAD.RCX ;;
  drt)
    [ -f "$3" ] || { echo "drt needs an existing resume state json, got '$3'"; exit 2; }
    lane config.yaml --run-tag $TAG --with-initial-state "$3" --from OpenROAD.DetailedRouting --to OpenROAD.RCX ;;
  signoff) lane config.yaml --run-tag $TAG --from OpenROAD.STAPostPNR ;;
  *) echo "unknown stage '$2'"; exit 2 ;;
esac
