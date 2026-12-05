#!/bin/bash
# Regression matrix of AXI_SRAM_3RD (add the 2ND rtl folder as $1 to also run the baseline).
# usage: ./run_regress.sh [baseline_rtl_dir]
# Needs iverilog and vvp in PATH (OSS CAD Suite). Exit code 1 when any run fails.
HERE="$(cd "$(dirname "$0")" && pwd)"; N="$HERE/../rtl"; fail=0
MIN="'.PARA_WFIFO_DEPTH(2),.PARA_RFIFO_DEPTH(4),.PARA_BFIFO_DEPTH(2)'"
run() { # label rtl NB FD opt rounds seed
  r=$("$HERE/run_sim.sh" "$2" $3 $4 "$5" rand $6 $7 "$1" | grep -E "^TB")
  echo "$1 | NB=$3 FD=$4 opt=[$5] seed=$7 | $r"
  case "$r" in *PASS*) ;; *) fail=1;; esac
}
for s in 11 12 13; do for nb in 1 2 4; do run new_nb${nb}_s$s "$N" $nb 8 "" 12 $s; done; done
for fd in 2 4 16; do run new_fd$fd "$N" 1 $fd "" 10 21; done
run new_w2r4b2_nb1 "$N" 1 8 ".PARA_WFIFO_DEPTH(2),.PARA_RFIFO_DEPTH(4),.PARA_BFIFO_DEPTH(2)" 12 31
run new_w2r4b2_nb2 "$N" 2 8 ".PARA_WFIFO_DEPTH(2),.PARA_RFIFO_DEPTH(4),.PARA_BFIFO_DEPTH(2)" 12 32
run new_w4r4b4_nb1 "$N" 1 8 ".PARA_WFIFO_DEPTH(4),.PARA_RFIFO_DEPTH(4),.PARA_BFIFO_DEPTH(4)" 12 33
run new_inc32_nb1  "$N" 1 8 ".PARA_INC_WD(32)" 8 41
if [ -n "$1" ]; then for s in 11 12; do for nb in 1 2 4; do run base_nb${nb}_s$s "$1" $nb 8 "" 12 $s; done; done; fi
echo "performance (perf mode), 3RD default:"; "$HERE/run_sim.sh" "$N" 1 8 "" perf 1 1 perf_new
[ $fail = 0 ] && echo "REGRESSION PASS" || { echo "REGRESSION FAIL"; exit 1; }
