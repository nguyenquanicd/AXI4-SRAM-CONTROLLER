#!/bin/bash
# Regression of AXI_SRAM_4TH: <name> <mode> <rounds> <seed> <defines...>; JOBS at a time (default 1); summary in results/regress.txt
V=$(cd "$(dirname "$0")" && pwd); cd $V; mkdir -p results
export TAILN=4 TMPDIR=${TMPDIR:-/tmp}
JOBS=${JOBS:-1}
LIST=$(cat <<'CFG'
qm_def      rand  8 1 -DBWE=1 -DECC=0
b0          rand  8 2 -DBWE=0 -DRMWF=0 -DECC=0
b0f         rand  8 3 -DBWE=0 -DRMWF=1 -DECC=0
b0_nb2      rand  8 4 -DBWE=0 -DECC=0 -DNB=2
e32         rand  8 5 -DBWE=0 -DECC=1 -DGRAN=32
e32_f       fault 8 6 -DBWE=0 -DECC=1 -DGRAN=32
e8          rand  8 7 -DBWE=1 -DECC=1 -DGRAN=8
e8_f        fault 8 8 -DBWE=1 -DECC=1 -DGRAN=8
e16         rand  8 9 -DBWE=1 -DECC=1 -DGRAN=16
e32_nb2     rand  8 10 -DBWE=0 -DECC=1 -DGRAN=32 -DNB=2
asilB_e32   rand  8 11 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1
asilB_e32_f fault 8 12 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1
asilB_e8    rand  8 13 -DBWE=1 -DECC=1 -DGRAN=8 -DASIL=1
asilB_e8_f  fault 8 14 -DBWE=1 -DECC=1 -DGRAN=8 -DASIL=1
asilD_e32   rand  8 15 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2
asilD_e32_f fault 8 16 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2
asilD_e8    rand  8 17 -DBWE=1 -DECC=1 -DGRAN=8 -DASIL=2
asilD_e8_f  fault 8 18 -DBWE=1 -DECC=1 -DGRAN=8 -DASIL=2
asilD_nb2   rand  8 19 -DBWE=0 -DECC=1 -DGRAN=32 -DNB=2 -DASIL=2
asilD_fd2   rand  8 20 -DBWE=0 -DECC=1 -DGRAN=32 -DFD=2 -DASIL=2
perf_b0     perf  1 21 -DBWE=0 -DRMWF=0 -DECC=0
perf_b0f    perf  1 22 -DBWE=0 -DRMWF=1 -DECC=0
safety_a1   safety 1 41 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1
safety_a2   safety 1 42 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2
sfi_a2      sfault 376 31 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2
rp_qm       rstphase 4 61 -DBWE=0 -DECC=0
rp_fast     rstphase 4 63 -DBWE=0 -DRMWF=1 -DECC=0
rp_a2       rstphase 4 62 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2
nb4_a2      rand 8 64 -DBWE=0 -DECC=1 -DGRAN=32 -DNB=4 -DASIL=2
fd4_a1      rand 8 65 -DBWE=0 -DECC=1 -DGRAN=32 -DFD=4 -DASIL=1
arq0_a0     rand 8 66 -DBWE=0 -DECC=0 -DARQ0
arq0_a2     rand 8 67 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2 -DARQ0
sfi_arq0    sfault 376 68 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2 -DARQ0
safety_t17  safety 1 69 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2 -DTMO=17
safety_t200 safety 1 70 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2 -DTMO=200
CFG
)
run1() { n=$1; shift; r=$(./run4.sh "rg_$n" "$@" 2>&1 | grep -E "^TB |ERR|Assertion" | head -3 | tr '\n' ' '); echo "$n : $r" >> results/regress.txt; }
: > results/regress.txt
i=0
while read -r n rest; do
  [ -z "$n" ] && continue
  run1 $n $rest &
  i=$((i+1)); if [ $((i % JOBS)) -eq 0 ]; then wait; fi
done <<< "$LIST"
wait
# cycle equivalence: the same seed on builds that differ only in ECC / safety level must give the same
# handshake and SRAM-access trace
tr=$TMPDIR/ax4_trace; mkdir -p $tr; command -v cygpath >/dev/null && tr=$(cygpath -m $tr)
for c in "noecc -DECC=0" "ecc_l0 -DECC=1" "ecc_l1 -DECC=1 -DASIL=1" "ecc_l2 -DECC=1 -DASIL=2"; do
  set -- $c; n=$1; shift
  PLUS=+TRACE=$tr/$n.txt ./run4.sh "rg_tr_$n" rand 6 71 -DBWE=0 -DGRAN=32 "$@" 2>&1 | grep -E "^TB |ERR" | head -2 | tr '
' ' ' | sed "s/^/trace_$n : /" >> results/regress.txt
  echo >> results/regress.txt
done
eq=PASS
for n in ecc_l0 ecc_l1 ecc_l2; do [ -s $tr/$n.txt ] && cmp -s $tr/noecc.txt $tr/$n.txt || eq=FAIL; done
echo "cycle_equiv : TB $eq $(wc -l < $tr/noecc.txt) trace lines, noecc vs ecc_l0 / ecc_l1 / ecc_l2" >> results/regress.txt
rm -rf $tr
echo DONE >> results/regress.txt
