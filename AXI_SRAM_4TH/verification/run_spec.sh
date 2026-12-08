#!/bin/bash
# Campaign of sim/docs/00_plan/spec_testplan.md (Verilator).  usage: ./run_spec.sh [output dir]  (default results/spec)
# EXPSET=b takes the second set of expected values (spec_expected_b.svh; default dir results/spec_b).
# Per configuration one build, then mode "spec" (directed obligations) and, where the plan asks for random
# traffic (SP-01, SP-03), mode "rand" with 60 rounds. SP-22 (illegal configurations) uses Icarus.
# summary.txt keeps the SPEC / CLASS / STAT / TB lines. A SPEC FAIL line is a result, not a script error.
# After the campaign only summary.txt and the logs of runs that failed or did not complete stay.
# Exit status: 0 every run completed, 1 a build or run did not complete, 2 stopped for low disk.
V=$(cd "$(dirname "$0")" && pwd); cd "$V"; IP=$(cd "$V/.." && pwd)
XDEF=""; [ "$EXPSET" = b ] && XDEF=-DSPEC_EXP_B
OUT=${1:-$V/results/spec${EXPSET:+_$EXPSET}}; mkdir -p "$OUT"; : > "$OUT/summary.txt"
export TMPDIR=${TMPDIR:-/tmp}
status=0
trap 'rm -rf "$TMPDIR/ax4_spec" "$TMPDIR/sp22.vvp"' EXIT
tidy() { grep -q "^TB PASS" "$1" && ! grep -qE "^SPEC .*FAIL|BUILD_FAIL|%Error|Assertion" "$1" && rm -f "$1"; }
#      tag      modes      defines
LIST=$(cat <<'CFG'
q0        spec+rand  -DBWE=1 -DECC=0
q0_fd4    spec       -DBWE=1 -DECC=0 -DFD=4
r3        spec+rand  -DBWE=0 -DECC=0
r2        spec+rand  -DBWE=0 -DECC=0 -DRMWF=1
e32b0     spec+rand  -DBWE=0 -DECC=1 -DGRAN=32
e32b1     spec+rand  -DBWE=1 -DECC=1 -DGRAN=32
e16b0     spec+rand  -DBWE=0 -DECC=1 -DGRAN=16
e16b1     spec+rand  -DBWE=1 -DECC=1 -DGRAN=16
e8b0      spec+rand  -DBWE=0 -DECC=1 -DGRAN=8
e8b1      spec+rand  -DBWE=1 -DECC=1 -DGRAN=8
e64b0     spec+rand  -DBWE=0 -DECC=1 -DGRAN=64 -DDWID=64
e64b1     spec+rand  -DBWE=1 -DECC=1 -DGRAN=64 -DDWID=64
s1b0      spec+rand  -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1
s1b1      spec+rand  -DBWE=1 -DECC=1 -DGRAN=32 -DASIL=1
s2b0      spec+rand  -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2
s2b1      spec+rand  -DBWE=1 -DECC=1 -DGRAN=32 -DASIL=2
s1x16     spec+rand  -DBWE=0 -DECC=1 -DGRAN=16 -DNB=2 -DASIL=1
s1x8      spec+rand  -DBWE=1 -DECC=1 -DGRAN=8 -DNB=2 -DASIL=1
s2x16     spec+rand  -DBWE=0 -DECC=1 -DGRAN=16 -DNB=2 -DASIL=2
s2x8      spec+rand  -DBWE=1 -DECC=1 -DGRAN=8 -DNB=2 -DASIL=2
s1_t32    sp19       -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1 -DTMO=32
s2_t32    sp19       -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2 -DTMO=32
s1_fd4    rand       -DBWE=0 -DECC=1 -DGRAN=32 -DFD=4 -DASIL=1
s2_fd16   rand       -DBWE=0 -DECC=1 -DGRAN=32 -DFD=16 -DASIL=2
s1_arq0   rand       -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1 -DARQ0
s2_arq0   spec+rand  -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2 -DARQ0
CFG
)
keep() { grep -E "^SPEC|  CLASS|^    fail:|^    miss|^    never used|trials without|^STAT|^TB |BUILD_FAIL|%Error|Assertion" "$1" | head -150; }
while read -r tag modes defs <&3; do
  [ -z "$tag" ] && continue
  free=$(df -Pk "$TMPDIR" | tail -1 | awk '{print $4}')
  if [ "$free" -lt 3000000 ]; then echo "STOP low disk before $tag" >> "$OUT/summary.txt"; exit 2; fi
  case $modes in sp19) m1=spec; export PLUS=+SP=19;; rand) m1=rand; export PLUS=;; *) m1=spec; export PLUS=;; esac
  r1=1; [ $m1 = rand ] && r1=60
  echo "=== $tag $modes $defs" >> "$OUT/summary.txt"
  KEEP=1 ./run_spec1.sh $tag $m1 $r1 7 $defs $XDEF > "$OUT/$tag.$m1.log" 2>&1
  keep "$OUT/$tag.$m1.log" >> "$OUT/summary.txt"
  grep -q "^TB " "$OUT/$tag.$m1.log" || { echo "$tag $m1 DID NOT COMPLETE" >> "$OUT/summary.txt"; status=1; }
  tidy "$OUT/$tag.$m1.log"
  if [ $modes = spec+rand ]; then
    "$TMPDIR/ax4_spec/$tag/sim" +MODE=rand +ROUNDS=60 +SEED=11 < /dev/null > "$OUT/$tag.rand.log" 2>&1
    keep "$OUT/$tag.rand.log" >> "$OUT/summary.txt"
    grep -q "^TB " "$OUT/$tag.rand.log" || { echo "$tag rand DID NOT COMPLETE" >> "$OUT/summary.txt"; status=1; }
    tidy "$OUT/$tag.rand.log"
  fi
  rm -rf "$TMPDIR/ax4_spec/$tag" "$TMPDIR/ax4_spec/$tag.build.log"
done 3<<< "$LIST"

# SP-22: illegal safety configurations are reported at time 0, legal ones are silent
export PATH=/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH
R=$IP/rtl; SRC=$(grep -v '^//\|^+incdir' $R/filelist.f | tr -d '\r' | sed "s#^#$R/#")
echo "=== SP-22 elaboration guards" >> "$OUT/summary.txt"
bad=0; n=0
for lv in 1 2; do
  for c in "legal 1 32 32" "illegal 0 32 32" "illegal 1 64 64" "illegal 1 32 64"; do
    set -- $c; kind=$1; ecc=$2; gran=$3; dw=$4; n=$((n+1))
    P="-Pm_vlsi_axi4_sram.PARA_SAFETY_LEVEL=$lv -Pm_vlsi_axi4_sram.PARA_ECC_EN=$ecc -Pm_vlsi_axi4_sram.PARA_ECC_GRAN=$gran -Pm_vlsi_axi4_sram.PARA_DATA_WD=$dw"
    msg=$( { iverilog -g2012 -I $R -s m_vlsi_axi4_sram $P -o $TMPDIR/sp22.vvp $SRC && vvp $TMPDIR/sp22.vvp; } 2>&1 | grep -ci "error" )
    got=$([ "$msg" -gt 0 ] && echo reported || echo silent)
    ok=$([ $kind = illegal -a $got = reported -o $kind = legal -a $got = silent ] && echo ok || echo WRONG)
    [ $ok = ok ] || bad=$((bad+1))
    echo "  level=$lv ecc=$ecc gran=$gran dw=$dw : $kind, $got -> $ok" >> "$OUT/summary.txt"
  done
done
echo "SPEC SP-22 $([ $bad -eq 0 ] && echo PASS || echo FAIL) checks=$n failed=$bad" >> "$OUT/summary.txt"
rm -f $TMPDIR/sp22.vvp
echo "DONE status=$status" >> "$OUT/summary.txt"
exit $status
