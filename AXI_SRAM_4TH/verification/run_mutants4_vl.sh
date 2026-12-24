#!/bin/bash
# Verilator version of run_mutants4.sh: the mutant list is read from that script, no Icarus.
#   usage: ./run_mutants4_vl.sh [output dir]      (default results/mut_vl; summary in mutants.txt)
# Some mutants show only through unknown values in a 4-state simulator (m20, m21). Verilator has two states, so every
# run starts from random values (--x-initial unique) and a surviving "rand" mutant is repeated with two more
# power-up seeds. Controls c1-c4 of the list and c5-c7 below run the unchanged RTL in the same way and must pass.
# JOBS builds run at a time (default 3), ONLY=<regex> selects mutants.
# Exit status: 0 every mutant killed and every control passed, 1 otherwise.
# Tool locations can be overridden with VERILATOR_ROOT, CXX_BIN (directory of g++), PYTHON.
V=$(cd "$(dirname "$0")" && pwd); W=$V; command -v cygpath >/dev/null && V=$(cygpath -m "$V")
R=$V/../rtl; OUT=${1:-$V/results/mut_vl}; mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd); command -v cygpath >/dev/null && OUT=$(cygpath -m "$OUT")
export VERILATOR_ROOT=${VERILATOR_ROOT:-C:/Tools/oss-cad-suite/share/verilator}
CXX_BIN=${CXX_BIN:-/c/msys64/ucrt64/bin}
PYTHON=${PYTHON:-$(command -v python)}; command -v cygpath >/dev/null && PYTHON=$(cygpath -m "$PYTHON")
export PATH=$CXX_BIN:/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH:$(dirname "$CXX_BIN")/../usr/bin
rm -f "$OUT"/*.res "$OUT"/*.log
gate() { while [ $(jobs -rp | wc -l) -ge ${JOBS:-3} ]; do builtin wait -n; done; }
wait() { return 0; }   # the list waits between its groups; the job limit of gate is enough here
mut() { # name file old new mode rounds seed defines...
  local n=$1 f=$2 old=$3 new=$4 mode=$5 rounds=$6 seed=$7 d src r v i x; shift 7
  echo "$n" | grep -qE "^(${ONLY:-.*})" || return
  d=$OUT/$n; rm -rf "$d"; mkdir -p "$d/rtl"; cp "$R"/* "$d/rtl/"
  "$PYTHON" - "$d/rtl/$f" "$old" "$new" <<'PY' || { echo "$n : MUTATION NOT APPLIED" > "$OUT/$n.res"; rm -rf "$d"; return; }
import sys
p,o,n=sys.argv[1:4]; s=open(p,encoding='utf-8').read()
if s.count(o)!=1: sys.exit(1)
open(p,'w',encoding='utf-8').write(s.replace(o,n))
PY
  src=$(grep -v '^//\|^+incdir' "$d/rtl/filelist.f" | tr -d '\r' | sed "s#^#$d/rtl/#")
  for i in 1 2; do   # a build is repeated once: g++ may fail on its precompiled header when the machine is loaded
    rm -rf "$d/obj"
    verilator_bin --binary --timing -j 2 -Wno-fatal -Wno-lint -Wno-style --top-module tb_axi_sram -I$d/rtl -I$V -DCHECK_CRED "$@" \
      --x-assign unique --x-initial unique $src $V/m_vlsi_sram4_iv.sv $V/tb_axi_sram4.sv \
      -CFLAGS "-O0 -D_GLIBCXX_USE_CXX11_ABI=0" -MAKEFLAGS PYTHON3=$PYTHON --Mdir $d/obj -o sim > "$OUT/$n.build.log" 2>&1 && break
  done
  v="NO RESULT"; x=1; [ $mode = rand ] && x=3
  if [ -x "$d/obj/sim" ] || [ -x "$d/obj/sim.exe" ]; then
    rm -f "$OUT/$n.build.log"
    for i in $(seq $x); do
      timeout 1500 "$d/obj/sim" +MODE=$mode +ROUNDS=$rounds +SEED=$seed $SF +verilator+rand+reset+2 +verilator+seed+$((seed+i)) > "$OUT/$n.log" 2>&1 < /dev/null
      r=$(grep -E "^TB " "$OUT/$n.log" | head -1)
      case "$r" in *FAIL*) v=KILLED;; *PASS*) v=SURVIVED;; *) v="NO RESULT"; break;; esac
      [ $v = KILLED ] && break
    done
  fi
  case "$n:$v" in c*:SURVIVED) v="CONTROL PASS";; c*:KILLED) v="CONTROL FAIL";; esac
  echo "$n : $v   ($mode $rounds ${SF:-} $*)" > "$OUT/$n.res"
  rm -rf "$d"
}
eval "$(sed -n '/^RMW=/,/^rm -rf/p' "$W/run_mutants4.sh" | sed '$d' | tr -d '\r')"
K="assign w_rmw_mm = i_rmw_wr_now & ("
gate; ( mut c5_control_rand_level2 m_vlsi_sram_ctrl.sv "$K" "$K" rand 3 20 $ED ) &
gate; ( mut c6_control_rand_arq0 m_vlsi_sram_ctrl.sv "$K" "$K" rand 3 21 $ED -DARQ0 ) &
gate; ( mut c7_control_fault m_vlsi_sram_ctrl.sv "$K" "$K" fault 3 2 $EC ) &
builtin wait
cat "$OUT"/*.res > "$OUT/mutants.txt"; rm -f "$OUT"/*.res
k=$(grep -c ' : KILLED' "$OUT/mutants.txt"); c=$(grep -c 'CONTROL PASS' "$OUT/mutants.txt"); t=$(wc -l < "$OUT/mutants.txt")
echo "killed $k, controls passed $c, other $((t-k-c))" | tee -a "$OUT/mutants.txt"
[ $((t-k-c)) -eq 0 ]
