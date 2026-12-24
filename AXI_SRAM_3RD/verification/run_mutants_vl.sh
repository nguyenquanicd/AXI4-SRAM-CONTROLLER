#!/bin/bash
# Verilator version of run_mutants.sh: the mutant list is read from that script, no Icarus.
#   usage: ./run_mutants_vl.sh [output dir]      (default ./work/mut_vl; summary in mutants.txt)
# M15 shows only through unknown values in a 4-state simulator. Verilator has two states, so CHECK_RDATA_IDLE turns on
# the equivalent check of the testbench and every run starts from random values (--x-initial unique). Controls C0x run the unchanged RTL in the same way and must pass.
# JOBS builds run at a time (default 3), ONLY=<regex> selects mutants.
# Exit status: 0 every mutant killed and every control passed, 1 otherwise.
# Tool locations can be overridden with VERILATOR_ROOT, CXX_BIN (directory of g++), PYTHON.
V=$(cd "$(dirname "$0")" && pwd); W=$V; command -v cygpath >/dev/null && V=$(cygpath -m "$V")
R=$V/../rtl; OUT=${1:-$V/work/mut_vl}; mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd); command -v cygpath >/dev/null && OUT=$(cygpath -m "$OUT")
export VERILATOR_ROOT=${VERILATOR_ROOT:-C:/Tools/oss-cad-suite/share/verilator}
CXX_BIN=${CXX_BIN:-/c/msys64/ucrt64/bin}
PYTHON=${PYTHON:-$(command -v python)}; command -v cygpath >/dev/null && PYTHON=$(cygpath -m "$PYTHON")
export PATH=$CXX_BIN:/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH:$(dirname "$CXX_BIN")/../usr/bin
rm -f "$OUT"/*.res "$OUT"/*.log
run1() { # id file nb sed-expr desc fd opt
  local id=$1 f=$2 nb=$3 ex=$4 desc=$5 fd=$6 opt=$7 d src st m k s r="" v="NO RESULT" i o=()
  echo "$id" | grep -qE "^(${ONLY:-.*})" || return
  [ -n "$opt" ] && o=("-DOPT_PARAMS=$opt")
  d=$OUT/$id; rm -rf "$d"; mkdir -p "$d/rtl"; cp "$R"/*.sv "$R/filelist.f" "$d/rtl/"
  if [ -n "$ex" ]; then
    # the expressions were written for LF files: apply them without the CR
    tr -d '\r' < "$R/$f" > "$d/rtl/$f.lf"; sed "$ex" "$d/rtl/$f.lf" > "$d/rtl/$f"
    if cmp -s "$d/rtl/$f.lf" "$d/rtl/$f"; then echo "$id | NOT-APPLIED | $desc" > "$OUT/$id.res"; rm -rf "$d"; return; fi
    rm -f "$d/rtl/$f.lf"
  fi
  src=$(grep -v '^//\|^+incdir' "$d/rtl/filelist.f" | tr -d '\r' | sed "s#^#$d/rtl/#")
  for i in 1 2; do   # a build is repeated once: g++ may fail on its precompiled header when the machine is loaded
    rm -rf "$d/obj"
    verilator_bin --binary --timing -j 2 -Wno-fatal -Wno-lint -Wno-style --top-module tb_axi_sram -I$d/rtl -DCHECK_CRED -DCHECK_RDATA_IDLE -DNB=$nb -DFD=$fd "${o[@]}" \
      --x-assign unique --x-initial unique $V/tb_axi_sram.sv $V/m_vlsi_sram_sp_iv.sv $src \
      -CFLAGS "-O0 -D_GLIBCXX_USE_CXX11_ABI=0" -MAKEFLAGS PYTHON3=$PYTHON --Mdir $d/obj -o sim > "$OUT/$id.build.log" 2>&1 && break
  done
  if [ -x "$d/obj/sim" ] || [ -x "$d/obj/sim.exe" ]; then
    rm -f "$OUT/$id.build.log"
    for st in "rand 6 7" "perf 1 1" "rand 6 8" "rand 6 9"; do
      read -r m k s <<< "$st"
      timeout 600 "$d/obj/sim" +MODE=$m +ROUNDS=$k +SEED=$s +verilator+rand+reset+2 +verilator+seed+$s > "$OUT/$id.log" 2>&1 < /dev/null
      r=$(grep -E "^TB " "$OUT/$id.log" | head -1 | tr -d '\r')
      case "$r" in *FAIL*) v=KILLED;; *PASS*) v=SURVIVED;; *) v="NO RESULT";; esac
      [ "$v" = SURVIVED ] || break
    done
  fi
  case "$id:$v" in C*:SURVIVED) v="CONTROL PASS";; C*:KILLED) v="CONTROL FAIL";; esac
  echo "$id | $v | NB=$nb FD=$fd | $desc | $r [$st]" > "$OUT/$id.res"
  rm -rf "$d"
}
mut() { while [ $(jobs -rp | wc -l) -ge ${JOBS:-3} ]; do wait -n; done; run1 "$1" "$2" "$3" "$4" "$5" "${FDM:-8}" "${OPTM:-}" & }
eval "$(grep -E '^(FDM=|OPTM=|mut M)' "$W/run_mutants.sh" | tr -d '\r')"
mut C01 - 1 "" "unchanged RTL"
mut C02 - 2 "" "unchanged RTL"
FDM=2 mut C03 - 1 "" "unchanged RTL"
OPTM=".PARA_AR_QUEUE_DEPTH(2)" mut C04 - 1 "" "unchanged RTL"
wait
cat "$OUT"/*.res > "$OUT/mutants.txt"; rm -f "$OUT"/*.res
k=$(grep -c '| KILLED |' "$OUT/mutants.txt"); c=$(grep -c 'CONTROL PASS' "$OUT/mutants.txt"); t=$(wc -l < "$OUT/mutants.txt")
echo "killed $k, controls passed $c, other $((t-k-c))" | tee -a "$OUT/mutants.txt"
[ $((t-k-c)) -eq 0 ]
