#!/bin/bash
cd C:/Users/PC/AppData/Local/Temp/claude/s/485786430679/scratchpad/cov0
REG=C:/HQuan/102_MyGithub/AXI4-SRAM-CONTROLLER/AXI_SRAM_4TH/verification/run_regress4.sh
export PATH=/c/Users/PC/Tools/msys64/ucrt64/bin:$PATH
mkdir -p dat; : > summary.txt
{ sed -n "/<<'CFG'/,/^CFG/p" $REG | sed '1d;$d' | tr -d '\r'
  echo "sf_a0   sfault 288 31 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=0"
  echo "sf_a1   sfault 288 31 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1"
  echo "sf_a2   sfault 288 31 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2"
  echo "sf_a2g8 sfault 288 31 -DBWE=1 -DECC=1 -DGRAN=8 -DASIL=2"; } > list.txt
while read -r n mode rounds seed defs <&3; do
  [ -z "$n" ] && continue
  free=$(df -k /c | tail -1 | awk '{print $4}'); if [ "$free" -lt 3000000 ]; then echo "STOP low disk" >> summary.txt; break; fi
  if ! bash build.sh b_$n $defs > $n.build.log 2>&1; then echo "$n BUILD_FAIL" >> summary.txt; continue; fi
  timeout 300 ./b_$n/sim.exe +MODE=$mode +ROUNDS=$rounds +SEED=$seed +verilator+coverage+file+dat/$n.dat > $n.log 2>&1 < /dev/null; rc=$?
  echo "$n rc=$rc $(grep -E '^TB |^SFAULT|Assertion|%Error' $n.log | head -2 | tr '\n' ' ')" >> summary.txt
  rm -rf "./b_$n"
done 3< list.txt
echo DONE >> summary.txt
