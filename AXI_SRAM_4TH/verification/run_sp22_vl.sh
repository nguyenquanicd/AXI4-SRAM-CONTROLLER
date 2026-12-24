#!/bin/bash
# SP-22 of sim/docs/00_plan/spec_testplan.md with Verilator: the same eight cases as the Icarus part of run_spec.sh.
# The guards of the safety level are "initial $error", so each case is built and run: an illegal configuration must
# print a guard message at time 0, a legal one must run without any error. Only a message that names
# PARA_SAFETY_LEVEL counts as a report; a build failure or another error is shown as "other" and is WRONG.
#   usage: ./run_sp22_vl.sh [output dir]      (default results/sp22_vl; result in summary.txt)
# JOBS cases run at a time (default 4). Exit status: 0 all cases as expected, 1 otherwise.
# Tool locations can be overridden with VERILATOR_ROOT, CXX_BIN (directory of g++), PYTHON.
V=$(cd "$(dirname "$0")" && pwd); command -v cygpath >/dev/null && V=$(cygpath -m "$V")
R=${RTL:-$V/../rtl}; OUT=${1:-$V/results/sp22_vl}; mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd); command -v cygpath >/dev/null && OUT=$(cygpath -m "$OUT")
export VERILATOR_ROOT=${VERILATOR_ROOT:-C:/Tools/oss-cad-suite/share/verilator}
CXX_BIN=${CXX_BIN:-/c/msys64/ucrt64/bin}
PYTHON=${PYTHON:-$(command -v python)}; command -v cygpath >/dev/null && PYTHON=$(cygpath -m "$PYTHON")
export PATH=$CXX_BIN:/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH:$(dirname "$CXX_BIN")/../usr/bin
SRC=$(grep -v '^//\|^+incdir' "$R/filelist.f" | tr -d '\r' | sed "s#^#$R/#")
rm -f "$OUT"/*.res
one() { # level kind ecc gran dw
  local lv=$1 kind=$2 ecc=$3 gran=$4 dw=$5 d=$OUT/l$1_e$3_g$4_d$5 i got=other ok=WRONG log=
  for i in 1 2; do   # a build is repeated once: g++ may fail on its precompiled header when the machine is loaded
    rm -rf "$d"
    verilator_bin --binary --timing -Wno-fatal -Wno-lint -Wno-style -I$R --top-module m_vlsi_axi4_sram \
      -GPARA_SAFETY_LEVEL=$lv -GPARA_ECC_EN=$ecc -GPARA_ECC_GRAN=$gran -GPARA_DATA_WD=$dw $SRC \
      -CFLAGS "-O0 -D_GLIBCXX_USE_CXX11_ABI=0" -MAKEFLAGS PYTHON3=$PYTHON --Mdir $d -o sim > "$d.build.log" 2>&1 && break
  done
  if [ -x "$d/sim" ] || [ -x "$d/sim.exe" ]; then
    rm -f "$d.build.log"; log=$(timeout 60 "$d/sim" 2>&1 < /dev/null); i=$?
    if echo "$log" | grep -q 'Error.*PARA_SAFETY_LEVEL'; then got=reported; elif [ $i -eq 0 ] && ! echo "$log" | grep -qi error; then got=silent; fi
  fi
  case "$kind $got" in "illegal reported"|"legal silent") ok=ok;; esac
  echo "  level=$lv ecc=$ecc gran=$gran dw=$dw : $kind, $got -> $ok  $(echo "$log" | grep -m1 'Error' | tr -d '\r' | grep -o 'PARA_.*' | cut -c1-70)" > "$d.res"
  rm -rf "$d"
}
export -f one; export R OUT SRC PYTHON
for lv in 1 2; do for c in "legal 1 32 32" "illegal 0 32 32" "illegal 1 64 64" "illegal 1 32 64"; do echo "$lv $c"; done; done |
  xargs -P "${JOBS:-4}" -L 1 bash -c 'one "$@"' _
cat "$OUT"/*.res > "$OUT/summary.txt"; rm -f "$OUT"/*.res
n=$(wc -l < "$OUT/summary.txt"); bad=$((8 - $(grep -c -- '-> ok' "$OUT/summary.txt")))
echo "SPEC SP-22 $([ $bad -eq 0 ] && echo PASS || echo FAIL) checks=$n failed=$bad" >> "$OUT/summary.txt"; cat "$OUT/summary.txt"
[ $bad -eq 0 ]
