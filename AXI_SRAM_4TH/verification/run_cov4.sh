#!/bin/bash
# Verilator coverage campaign of AXI_SRAM_4TH: every regression configuration, the directed safety tests, the
# fault-injection campaigns and the ECC unit tests; merged line / branch / toggle coverage of rtl/.
#   usage: ./run_cov4.sh [output dir]      (default results/cov)
# Exit status: 0 all runs passed; 1 a run failed (coverage.txt is marked invalid); 2 stopped, no coverage report.
# One simulation at a time. Each build (about 300 MB) is deleted after its run. After the merge the raw .dat files
# and the logs of passing runs are deleted (KEEP=1 keeps them, needed for cov_merge.py --gaps). Tool locations can be overridden
# with VERILATOR_ROOT, CXX_BIN (directory of g++), PYTHON.
V=$(cd "$(dirname "$0")" && pwd); IP=$(cd "$V/.." && pwd)
command -v cygpath >/dev/null && { V=$(cygpath -m "$V"); IP=$(cygpath -m "$IP"); }
OUT=${1:-$V/results/cov}; mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd); command -v cygpath >/dev/null && OUT=$(cygpath -m "$OUT")
export VERILATOR_ROOT=${VERILATOR_ROOT:-C:/Tools/oss-cad-suite/share/verilator}
CXX_BIN=${CXX_BIN:-/c/Users/PC/Tools/msys64/ucrt64/bin}
PYTHON=${PYTHON:-$(command -v python)}; command -v cygpath >/dev/null && PYTHON=$(cygpath -m "$PYTHON")
export PATH=$CXX_BIN:/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH:$(dirname "$CXX_BIN")/../usr/bin
BLD=${TMPDIR:-/tmp}/ax4_cov; mkdir -p "$BLD"; command -v cygpath >/dev/null && BLD=$(cygpath -m "$BLD")
RTL=$(grep -v '^//\|^+incdir' $IP/rtl/filelist.f | tr -d '\r' | sed "s#^#$IP/rtl/#")
NSF=1568        # 49 sites x 32 upsets (sites 47 and 48 exist at level 2 only)

COV="--coverage-line --coverage-toggle"
build() {  # <dir> <top> <extra sources and defines...>
  local d=$1 top=$2; shift 2
  verilator_bin --binary --timing $COV -j ${BUILD_JOBS:-2} -Wno-fatal -Wno-lint -Wno-style \
    --top-module $top -I$IP/rtl "$@" -CFLAGS -D_GLIBCXX_USE_CXX11_ABI=0 -MAKEFLAGS PYTHON3=$PYTHON --Mdir $d -o sim
}

rm -f "$OUT"/*.dat "$OUT"/*.log "$OUT"/*.sites.txt "$OUT/coverage.txt"; : > "$OUT/summary.txt"
{ sed -n "/<<'CFG'/,/^CFG/p" $V/run_regress4.sh | sed '1d;$d' | tr -d '\r' | grep -v '^eccf\|^safety_\|^sfi_'
  echo "safety_a1    safety 1 41 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1"
  echo "safety_a2    safety 1 42 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2"
  echo "safety_a2g8  safety 1 43 -DBWE=1 -DECC=1 -DGRAN=8 -DASIL=2"
  echo "sf_a0        sfault $NSF 31 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=0"
  echo "sf_a1        sfault $NSF 31 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1"
  echo "sf_a2        sfault $NSF 31 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2"
  echo "sf_a1_g8     sfault $NSF 32 -DBWE=1 -DECC=1 -DGRAN=8 -DASIL=1"
  echo "sf_a2_g8     sfault $NSF 33 -DBWE=1 -DECC=1 -DGRAN=8 -DASIL=2"
  echo "sf_a1_nb2    sfault $NSF 34 -DBWE=0 -DECC=1 -DGRAN=32 -DNB=2 -DASIL=1"
  echo "sf_a2_nb2    sfault $NSF 35 -DBWE=0 -DECC=1 -DGRAN=32 -DNB=2 -DASIL=2"
  # power-up runs: every uninitialised flop starts at a random value (no coverage: random values would count)
  echo "pu_qm        rand 4 51 -DBWE=0 -DECC=0"
  echo "pu_a1        rand 4 52 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1"
  echo "pu_a2        rand 4 53 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2"
  echo "pu_a2g8      rand 4 54 -DBWE=1 -DECC=1 -DGRAN=8 -DASIL=2"
  echo "pu_a2_nb2    rand 4 55 -DBWE=0 -DECC=1 -DGRAN=32 -DNB=2 -DASIL=2"
  echo "pu_a2_fd2    rand 4 56 -DBWE=0 -DECC=1 -DGRAN=32 -DFD=2 -DASIL=2"; } > "$BLD/list.txt"

while read -r n mode rounds seed defs <&3; do
  [ -z "$n" ] && continue
  free=$(df -Pk "$BLD" | tail -1 | awk '{print $4}')
  if [ "$free" -lt 3000000 ]; then echo "STOP low disk before $n: partial run, no coverage report" | tee -a "$OUT/summary.txt" >&2; exit 2; fi
  COV="--coverage-line --coverage-toggle"; xr=""
  case $n in pu_*) COV="--x-assign unique --x-initial unique"; xr="+verilator+rand+reset+2 +verilator+seed+$seed";; esac
  if ! build $BLD/$n tb_axi_sram -DCHECK_CRED $defs $RTL $V/m_vlsi_sram4_iv.sv $V/tb_axi_sram4.sv > "$OUT/$n.build.log" 2>&1; then
    echo "$n BUILD_FAIL" >> "$OUT/summary.txt"; continue; fi
  rm -f "$OUT/$n.build.log"
  timeout 900 $BLD/$n/sim +MODE=$mode +ROUNDS=$rounds +SEED=$seed +verilator+coverage+file+$OUT/$n.dat $xr > "$OUT/$n.log" 2>&1 < /dev/null; rc=$?
  echo "$n rc=$rc $(grep -E '^TB |Assertion|%Error' "$OUT/$n.log" | head -1)$(grep -E '^  TOTAL' "$OUT/$n.log" | sed 's/  */ /g')" >> "$OUT/summary.txt"
  case $n in sf_*) grep -E '^SFAULT|^  |^TB ' "$OUT/$n.log" > "$OUT/$n.sites.txt";; esac   # per-site table, without the error lines
  rm -rf "$BLD/$n"
done 3< "$BLD/list.txt"

COV="--coverage-line --coverage-toggle"
for t in tb_ecc_func tb_ecc; do
  src="$V/$t.sv"; [ $t = tb_ecc ] && src="$IP/rtl/m_vlsi_ecc_achk.sv $IP/rtl/m_vlsi_ecc_enc.sv $IP/rtl/m_vlsi_ecc_dec.sv $src"
  if ! build $BLD/$t $t $src > "$OUT/$t.build.log" 2>&1; then echo "$t BUILD_FAIL" >> "$OUT/summary.txt"; continue; fi
  rm -f "$OUT/$t.build.log"
  timeout 900 $BLD/$t/sim +verilator+coverage+file+$OUT/$t.dat > "$OUT/$t.log" 2>&1 < /dev/null; rc=$?
  echo "$t rc=$rc $(grep -E '^TB |PASS|FAIL|checks' "$OUT/$t.log" | tail -1)" >> "$OUT/summary.txt"
  rm -rf "$BLD/$t"
done
status=0
if grep -qE 'BUILD_FAIL|rc=[1-9]|TB FAIL|Assertion|%Error' "$OUT/summary.txt"; then status=1; fi
{ [ $status -ne 0 ] && echo "INVALID: a run failed, see summary.txt"
  $PYTHON $V/cov_merge.py "$OUT"; } > "$OUT/coverage.txt" || status=1
if [ -z "$KEEP" ]; then
  [ $status -eq 0 ] && rm -f "$OUT"/*.dat
  for f in "$OUT"/*.log; do
    n=$(basename "$f" .log)
    grep -qE "^$n rc=0 " "$OUT/summary.txt" && ! grep -qE "^$n .*(TB FAIL|Assertion|%Error)" "$OUT/summary.txt" && rm -f "$f"
  done
fi
rm -rf "$BLD"
echo "DONE status=$status" >> "$OUT/summary.txt"
exit $status
