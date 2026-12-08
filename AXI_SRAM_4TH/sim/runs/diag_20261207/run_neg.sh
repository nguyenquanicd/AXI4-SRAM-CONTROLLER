#!/bin/bash
cd C:/Users/PC/AppData/Local/Temp/claude/s/485786430679/scratchpad/cov0
export PATH=/c/Users/PC/Tools/msys64/ucrt64/bin:$PATH
: > neg.txt
for c in "a1 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1" "a2 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2" "a2g8 -DBWE=1 -DECC=1 -DGRAN=8 -DASIL=2"; do
  set -- $c; n=$1; shift
  bash build_neg.sh n_$n "$@" > n_$n.build.log 2>&1 || { echo "$n BUILD_FAIL" >> neg.txt; continue; }
  for s in 31 32 33 34 35; do
    ./n_$n/sim.exe +MODE=sfault +ROUNDS=288 +SEED=$s +verilator+coverage+file+neg_$n.dat > neg_${n}_$s.log 2>&1
    echo "$n seed=$s $(grep TOTAL neg_${n}_$s.log | sed 's/ *detection.*= */ cov=/') silent_sites: $(awk 'NF==6 && $2 ~ /^[0-9]+$/ && $3>$4 {printf "%s(%d) ", $1, $3-$4}' neg_${n}_$s.log)" >> neg.txt
  done
  rm -rf "./n_$n"
done
