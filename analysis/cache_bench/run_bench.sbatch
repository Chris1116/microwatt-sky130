#!/bin/bash
#SBATCH --job-name=cachebench
#SBATCH --partition=adademic
#SBATCH --cpus-per-task=2
#SBATCH --mem=8G
#SBATCH --time=06:00:00
#SBATCH --array=0-3
#SBATCH --output=logs/bench_%A_%a.log
# Run every benchmark in progs/ on one cache config (array index -> config).
#   mkdir -p logs results && sbatch run_bench.sbatch
source <course-scratch>/kit/env.sh >/dev/null 2>&1 || true
cd "$SLURM_SUBMIT_DIR"
CFGS=(I16_D16 I16_D32 I32_D16 I32_D32)
CFG=${CFGS[$SLURM_ARRAY_TASK_ID]}
OUT=results/$CFG.txt
: > $OUT
cd src_$CFG
for hex in ../progs/*.hex; do
  b=$(basename $hex .hex)
  exp=$(cat ../progs/$b.expected)
  t0=$(date +%s)
  line=$(ghdl -r --std=08 core_tb_bench -gMEM_FILE=$hex -gEXPECTED=$exp 2>&1 | grep -E "BENCHMARK (PASS|FAIL|TIMEOUT)" | head -1)
  echo "$CFG $b wall=$(( $(date +%s) - t0 ))s :: $line" | tee -a ../$OUT
done
echo "DONE $CFG $(date)"
