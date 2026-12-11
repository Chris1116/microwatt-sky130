#!/bin/bash
# Make an exploration run that RESUMES from an existing run's pre-GRT state.
#   bash setup_resume_copy.sh <src_run_dir> <last_step_number_to_keep> <new_explore_dir> <new_run_tag> <die_height>
# - copies steps 01..<last> of <src_run_dir> into <user>/explore_runs/<new_run_tag>
# - rewrites absolute paths inside the copied JSON files to the new run
# - creates <new_explore_dir> with its own config.yaml (+ RUN_POST_GRT_RESIZER_TIMING: true),
#   microwatt_src copy and runs -> <user>/explore_runs
# The source run is only READ.
set -euo pipefail
SRC=$(readlink -f "$1"); LAST=$2; E=$3; TAG=$4; H=$5
XR=<runs>/explore_runs
NEW=$XR/$TAG
umask 022
[ -e "$NEW" ] && { echo "ABORT: $NEW exists"; exit 1; }
mkdir -p "$NEW" "$E"

# 1. copy steps 01..LAST
for d in "$SRC"/[0-9]*-*/; do
  n=$(basename "$d"); n=$((10#${n%%-*}))
  [ $n -le $LAST ] && rsync -rlpt --no-g --no-o "$d" "$NEW/$(basename "$d")/"
done
echo "copied steps: $(ls $NEW | sort -n | head -1) .. $(ls $NEW | sort -n | tail -1)  ($(ls $NEW | wc -l) dirs)"

# 2. rewrite every absolute prefix the source run's JSON uses for itself
PREFIXES=$(grep -rhoE '"/[^"]*/RUN_[A-Za-z0-9_-]+/[0-9]+-' --include='*.json' "$NEW" | sed -E 's#^"(.*/RUN_[A-Za-z0-9_-]+)/[0-9]+-#\1#' | sort -u)
for P in $PREFIXES; do
  grep -rl --include='*.json' "$P/" "$NEW" | xargs -r sed -i "s#$P/#$NEW/#g"
  echo "rewrote prefix: $P"
done
LEFT=$( (grep -rhoE '"/[^"]*/RUN_[A-Za-z0-9_-]+/[0-9]+-' --include='*.json' "$NEW" | grep -v "\"$NEW/" || true) | wc -l)
echo "json refs not pointing into the new run: $LEFT"
[ "$LEFT" = 0 ] || { echo "ABORT: leftover references"; exit 1; }

# 3. newest state must resolve fully inside the copy
python3 - "$NEW" <<'PY'
import json, os, sys
d = sys.argv[1]
st = sorted([x for x in os.listdir(d) if x[:2].isdigit()], key=lambda s: int(s.split("-")[0]))[-1]
s = json.load(open(os.path.join(d, st, "state_out.json")))
paths = []
def walk(v):
    if isinstance(v, str) and v.startswith("/"): paths.append(v)
    elif isinstance(v, dict): [walk(x) for x in v.values()]
    elif isinstance(v, list): [walk(x) for x in v]
walk(s)
bad = [p for p in paths if not os.path.exists(p) or not p.startswith(d)]
print("resume state:", st, "paths:", len(paths), "bad:", len(bad))
sys.exit(1 if bad else 0)
PY

# 4. explore dir: config, sources, runs link
cp -p ~/ecen689ASIC/ecen689_lab8/config.yaml "$E/config.yaml"
sed -i "s/^DIE_AREA: \[0, 0, 2900, [0-9]*\]/DIE_AREA: [0, 0, 2900, $H]/" "$E/config.yaml"
printf '\n# Direction 1 (2026-11-15): setup repair after global routing\nRUN_POST_GRT_RESIZER_TIMING: true\n' >> "$E/config.yaml"
rsync -a --exclude='work-obj*.cf' --exclude='core_tb_course.vhdl' ~/ecen689ASIC/explore/S_H3400/microwatt_src/ "$E/microwatt_src/"
ln -sfn "$XR" "$E/runs"
echo "== config diff vs main:"; diff ~/ecen689ASIC/ecen689_lab8/config.yaml "$E/config.yaml" || true
