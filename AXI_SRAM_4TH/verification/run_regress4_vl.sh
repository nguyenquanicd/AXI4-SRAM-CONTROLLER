#!/bin/bash
# Verilator version of run_regress4.sh: same configuration list, same trace comparison, no Icarus.
#   usage: ./run_regress4_vl.sh [output dir]      (default results/vl)
# Configurations with the same defines share one build. JOBS builds run at a time (default 4). RTL=<dir> selects
# another RTL folder (for a before/after comparison), ONLY=<regex> selects run names.
# Exit status: 0 every run passed, 1 a run failed or did not complete.
# Tool locations can be overridden with VERILATOR_ROOT, CXX_BIN (directory of g++), PYTHON.
V=$(cd "$(dirname "$0")" && pwd); W=$V; command -v cygpath >/dev/null && V=$(cygpath -m "$V")
R=${RTL:-$V/../rtl}; OUT=${1:-$V/results/vl}; mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd); command -v cygpath >/dev/null && OUT=$(cygpath -m "$OUT")
export VERILATOR_ROOT=${VERILATOR_ROOT:-C:/Tools/oss-cad-suite/share/verilator}
CXX_BIN=${CXX_BIN:-/c/msys64/ucrt64/bin}
PYTHON=${PYTHON:-$(command -v python)}; command -v cygpath >/dev/null && PYTHON=$(cygpath -m "$PYTHON")
export PATH=$CXX_BIN:/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH:$(dirname "$CXX_BIN")/../usr/bin
SRC=$(grep -v '^//\|^+incdir' "$R/filelist.f" | tr -d '\r' | sed "s#^#$R/#")
rm -f "$OUT"/*.res "$OUT"/*.log "$OUT"/*.trace "$OUT"/*.build
{ sed -n "/<<'CFG'/,/^CFG/p" "$W/run_regress4.sh" | sed '1d;$d' | tr -d '\r'
  echo "trace_noecc  rand 6 71 -DBWE=0 -DGRAN=32 -DECC=0"
  echo "trace_ecc_l0 rand 6 71 -DBWE=0 -DGRAN=32 -DECC=1"
  echo "trace_ecc_l1 rand 6 71 -DBWE=0 -DGRAN=32 -DECC=1 -DASIL=1"
  echo "trace_ecc_l2 rand 6 71 -DBWE=0 -DGRAN=32 -DECC=1 -DASIL=2"
} | grep -E "^(${ONLY:-.*})" > "$OUT/list.txt"
cut -s -d- -f2- "$OUT/list.txt" | sed 's/^/-/; s/ *$//' | sort -u > "$OUT/builds.txt"

one() {  # <build number>
  local defs d n mode rounds seed rest xr r; defs=$(sed -n "${1}p" "$OUT/builds.txt"); d=$OUT/b$1
  if ! verilator_bin --binary --timing -j 2 -Wno-fatal -Wno-lint -Wno-style --top-module tb_axi_sram -I$R -I$V -DCHECK_CRED $defs \
       $SRC $V/m_vlsi_sram4_iv.sv $V/tb_axi_sram4.sv -CFLAGS "-O1 -D_GLIBCXX_USE_CXX11_ABI=0" -MAKEFLAGS PYTHON3=$PYTHON \
       --Mdir $d -o sim > $OUT/b$1.build 2>&1; then
    echo "BUILD_FAIL $defs : $(grep -m1 -E '%Error|error:' $OUT/b$1.build)" > $OUT/b$1.res; rm -rf $d; return; fi
  while read -r n mode rounds seed rest <&3; do
    [ "$(echo "$rest" | sed 's/ *$//')" = "$defs" ] || continue
    xr=""; case $n in trace_*) xr="+TRACE=$OUT/$n.trace";; esac
    timeout 1500 $d/sim +MODE=$mode +ROUNDS=$rounds +SEED=$seed $xr > $OUT/$n.log 2>&1 < /dev/null
    # a passing run shows its TB line only: injected faults print ERR lines by design, and after a fault run the
    # sticky alarm prints one more ERR in the time step of $finish
    r=$(grep -m1 "^TB PASS" $OUT/$n.log); [ -n "$r" ] || r=$(grep -E "^TB |ERR|Assertion|%Error" $OUT/$n.log | head -3)
    echo "$n : $(echo "$r" | tr "\r\n" "  ")" > $OUT/$n.res
  done 3< "$OUT/list.txt"
  rm -rf $d $OUT/b$1.build
}
export -f one; export V R OUT SRC PYTHON
seq "$(wc -l < "$OUT/builds.txt")" | xargs -P "${JOBS:-4}" -I{} bash -c 'one {}'

cat "$OUT"/*.res > "$OUT/regress.txt"
if [ -f "$OUT/trace_noecc.trace" ]; then
  for n in ecc_l0 ecc_l1 ecc_l2; do
    cmp -s "$OUT/trace_noecc.trace" "$OUT/trace_$n.trace" && [ -s "$OUT/trace_$n.trace" ] && echo "trace_cmp_$n : TB PASS same trace as noecc" || echo "trace_cmp_$n : TB FAIL trace differs from noecc"
  done >> "$OUT/regress.txt"
fi
exp=$(wc -l < "$OUT/list.txt"); got=$(grep -c "TB PASS" "$OUT/regress.txt"); bad=$(grep -vc "TB PASS" "$OUT/regress.txt")
rm -f "$OUT"/*.res "$OUT"/*.trace "$OUT/builds.txt" "$OUT/list.txt"
echo "configurations $exp, lines PASS $got, other $bad" | tee -a "$OUT/regress.txt"
[ "$bad" -eq 0 ] && [ "$got" -ge "$exp" ]
