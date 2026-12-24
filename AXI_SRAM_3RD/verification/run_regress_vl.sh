#!/bin/bash
# Verilator version of run_regress.sh: same matrix, no Icarus.   usage: ./run_regress_vl.sh [output dir]  (default ./work/vl)
# JOBS builds at a time (default 4). RTL=<dir> selects another RTL folder (for a before/after comparison).
# Exit status: 0 every run passed, 1 a run failed or did not complete.
# Tool locations can be overridden with VERILATOR_ROOT, CXX_BIN (directory of g++), PYTHON.
V=$(cd "$(dirname "$0")" && pwd); command -v cygpath >/dev/null && V=$(cygpath -m "$V")
R=${RTL:-$V/../rtl}; OUT=${1:-$V/work/vl}; mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd); command -v cygpath >/dev/null && OUT=$(cygpath -m "$OUT")
export VERILATOR_ROOT=${VERILATOR_ROOT:-C:/Tools/oss-cad-suite/share/verilator}
CXX_BIN=${CXX_BIN:-/c/msys64/ucrt64/bin}
PYTHON=${PYTHON:-$(command -v python)}; command -v cygpath >/dev/null && PYTHON=$(cygpath -m "$PYTHON")
export PATH=$CXX_BIN:/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH:$(dirname "$CXX_BIN")/../usr/bin
SRC=$(grep -v '^//\|^+incdir' "$R/filelist.f" | tr -d '\r' | sed "s#^#$R/#")
rm -f "$OUT"/*.res "$OUT"/*.log
# <build> <NB> <FD> <OPT_PARAMS or -> <run:mode:rounds:seed>...
LIST=$(cat <<'CFG'
nb1    1 8  - s11:rand:12:11 s12:rand:12:12 s13:rand:12:13 perf:perf:1:1
nb2    2 8  - s11:rand:12:11 s12:rand:12:12 s13:rand:12:13
nb4    4 8  - s11:rand:12:11 s12:rand:12:12 s13:rand:12:13
fd2    1 2  - s21:rand:10:21
fd4    1 4  - s21:rand:10:21
fd16   1 16 - s21:rand:10:21
w2r4b2_nb1 1 8 .PARA_WFIFO_DEPTH(2),.PARA_RFIFO_DEPTH(4),.PARA_BFIFO_DEPTH(2) s31:rand:12:31
w2r4b2_nb2 2 8 .PARA_WFIFO_DEPTH(2),.PARA_RFIFO_DEPTH(4),.PARA_BFIFO_DEPTH(2) s32:rand:12:32
w4r4b4_nb1 1 8 .PARA_WFIFO_DEPTH(4),.PARA_RFIFO_DEPTH(4),.PARA_BFIFO_DEPTH(4) s33:rand:12:33
inc32_nb1  1 8 .PARA_INC_WD(32) s41:rand:8:41
CFG
)
one() {  # <build> <NB> <FD> <opt> <runs...>
  local b=$1 nb=$2 fd=$3 opt=$4 r n mode rounds seed o=(); shift 4; [ "$opt" != - ] && o=("-DOPT_PARAMS=$opt")
  if ! verilator_bin --binary --timing -j 2 -Wno-fatal -Wno-lint -Wno-style --top-module tb_axi_sram -I$R -DCHECK_CRED -DNB=$nb -DFD=$fd "${o[@]}" \
       $V/tb_axi_sram.sv $V/m_vlsi_sram_sp_iv.sv $SRC -CFLAGS "-O1 -D_GLIBCXX_USE_CXX11_ABI=0" -MAKEFLAGS PYTHON3=$PYTHON --Mdir $OUT/$b -o sim > $OUT/$b.log 2>&1; then
    echo "$b : BUILD_FAIL $(grep -m1 -E '%Error|error:' $OUT/$b.log)" > $OUT/$b.res; rm -rf $OUT/$b; return; fi
  rm -f $OUT/$b.log
  for r in "$@"; do IFS=: read -r n mode rounds seed <<< "$r"
    timeout 600 $OUT/$b/sim +MODE=$mode +ROUNDS=$rounds +SEED=$seed > $OUT/${b}_$n.log 2>&1 < /dev/null
    echo "${b}_$n : $(grep -E '^TB |ERR|%Error' $OUT/${b}_$n.log | head -3 | tr '\r\n' '  ')"
  done > $OUT/$b.res
  rm -rf $OUT/$b
}
export -f one; export V R OUT SRC PYTHON
echo "$LIST" | xargs -P "${JOBS:-4}" -L 1 bash -c 'one "$@"' _
cat "$OUT"/*.res > "$OUT/regress.txt"; rm -f "$OUT"/*.res
bad=$(grep -vc "TB PASS" "$OUT/regress.txt"); got=$(grep -c "TB PASS" "$OUT/regress.txt")
echo "runs PASS $got, other $bad" | tee -a "$OUT/regress.txt"
[ "$bad" -eq 0 ] && [ "$got" -eq 17 ]
