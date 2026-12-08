#!/bin/bash
# usage: run4.sh <tag> <mode> <rounds> <seed> [defines...]  ; example: run4.sh t1 rand 10 7 -DBWE=0 -DECC=1
export PATH=/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH
V=$(cd "$(dirname "$0")" && pwd); R=$V/../rtl
tag=$1; mode=$2; rounds=$3; seed=$4; shift 4
out=${TMPDIR:-/tmp}/ax4_$tag; mkdir -p $out
iverilog -g2012 -o $out/sim.vvp -I $R -DCHECK_CRED "$@" $(grep -v '^//\|^+incdir' $R/filelist.f | sed "s#^#$R/#") $V/m_vlsi_sram4_iv.sv $V/tb_axi_sram4.sv 2>&1 | head -20
vvp $out/sim.vvp +MODE=$mode +ROUNDS=$rounds +SEED=$seed $PLUS | grep -v '^VCD' | tail -${TAILN:-12}
[ -z "$KEEP" ] && rm -rf $out   # KEEP=1 keeps the build
