#!/bin/bash
# One simulation with Icarus Verilog.
# usage: ./run_sim.sh <rtl_dir> <NB> <FD> "<OPT_PARAMS or empty>" <perf|rand> [rounds] [seed] [tag]
#   rtl_dir   folder with filelist.f (3RD) or the *.sv files (2ND baseline, no filelist.f needed)
#   OPT_PARAMS example: ".PARA_WFIFO_DEPTH(2),.PARA_RFIFO_DEPTH(4),.PARA_BFIFO_DEPTH(2)"
# Prints the TB summary line: "TB PASS|FAIL mode=... checks=N errors=M".
HERE="$(cd "$(dirname "$0")" && pwd)"
RTL="$(cd "$1" && pwd)"; NB=$2; FD=$3; OPT=$4; MODE=$5; ROUNDS=${6:-10}; SEED=${7:-1}; TAG=${8:-sim}
[ -n "$OPT" ] && OD="-DOPT_PARAMS=$OPT" || OD=""
# white-box read-credit invariant exists only in 3RD (set CHECK_CRED=1 or let a filelist.f turn it on)
[ -f "$RTL/filelist.f" ] && [ "${CHECK_CRED:-1}" = 1 ] && OD="$OD -DCHECK_CRED"
if [ -f "$RTL/filelist.f" ]; then
  FILES=$(grep -v '^//' "$RTL/filelist.f" | sed "s|^|$RTL/|")
else
  FILES=$(ls "$RTL"/*.sv)
fi
WORK="${WORK:-$HERE/work}"; mkdir -p "$WORK"
iverilog -g2012 -o "$WORK/$TAG.vvp" -DNB=$NB -DFD=$FD $OD \
  "$HERE/tb_axi_sram.sv" "$HERE/m_vlsi_sram_sp_iv.sv" $FILES 2>&1 | grep -v "sorry"
timeout 600 vvp "$WORK/$TAG.vvp" +MODE=$MODE +ROUNDS=$ROUNDS +SEED=$SEED 2>&1 | grep -v "finish"
