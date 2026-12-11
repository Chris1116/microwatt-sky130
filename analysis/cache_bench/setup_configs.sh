#!/bin/bash
# Create one microwatt source copy per cache config and elaborate core_tb_bench in each.
#   bash setup_configs.sh
# Sources come from the clean S copy (explore/S_H3400/microwatt_src); only the two
# CFG_*CACHE_NUM_LINES constants differ between configs.
set -e
cd "$(dirname "$0")"
source <course-scratch>/kit/env.sh >/dev/null 2>&1 || true
SRC=../S_H3400/microwatt_src
FILES=$(cat ~/ecen689ASIC/ecen689_lab8/lab8/core_files.txt)
for cfg in 16_16 16_32 32_16 32_32; do
  IC=${cfg%_*}; DC=${cfg#*_}
  D=src_I${IC}_D${DC}
  rm -rf $D && mkdir -p $D
  rsync -a --exclude="work-obj*.cf" --exclude="core_tb_course.vhdl" $SRC/ $D/
  sed -i -e "s/CFG_ICACHE_NUM_LINES : natural := [0-9]*/CFG_ICACHE_NUM_LINES : natural := $IC/" \
         -e "s/CFG_DCACHE_NUM_LINES : natural := [0-9]*/CFG_DCACHE_NUM_LINES : natural := $DC/" $D/microwatt_top.vhdl
  cp core_tb_bench.vhdl $D/
  echo "== $D: $(grep -oE 'CFG_[ID]CACHE_NUM_LINES : natural := [0-9]+' $D/microwatt_top.vhdl | tr '\n' ' ')"
  (cd $D && ghdl -i --std=08 $FILES microwatt_top.vhdl core_tb_bench.vhdl && ghdl -m --std=08 core_tb_bench >/dev/null && echo "   elaborated OK")
done
