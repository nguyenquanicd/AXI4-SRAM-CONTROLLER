#!/bin/bash
# Mutation test of the new logic of AXI_SRAM_4TH: each mutant must be caught (TB FAIL) by the regression config named.
# output: results/mutants.txt (name : verdict). Needs python3 from the oss-cad-suite.
export PATH=/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH
V=$(cd "$(dirname "$0")" && pwd); R=$V/../rtl; T=${TMPDIR:-/tmp}/ax4_mut; rm -rf $T; mkdir -p $T $V/results
: > $V/results/mutants.txt
mut() { # name file old new mode rounds seed defines...
  n=$1; f=$2; old=$3; new=$4; mode=$5; rounds=$6; seed=$7; shift 7
  d=$T/$n; mkdir -p $d; cp $R/* $d/
  python3 - "$d/$f" "$old" "$new" <<'PY' || { echo "$n : MUTATION NOT APPLIED" >> $V/results/mutants.txt; return; }
import sys
p,o,n=sys.argv[1:4]; s=open(p).read()
if s.count(o)!=1: sys.exit(1)
open(p,'w').write(s.replace(o,n))
PY
  iverilog -g2012 -o $d/sim.vvp -I $d -DCHECK_CRED "$@" $(grep -v '^//\|^+incdir' $d/filelist.f | sed "s#^#$d/#") $V/m_vlsi_sram4_iv.sv $V/tb_axi_sram4.sv > $d/comp.log 2>&1
  r=$(vvp $d/sim.vvp +MODE=$mode +ROUNDS=$rounds +SEED=$seed | grep -E "^TB " | head -1)
  case "$r" in *FAIL*) v=KILLED;; *PASS*) v=SURVIVED;; *) v="NO RESULT";; esac
  echo "$n : $v   ($mode, $*)" >> $V/results/mutants.txt
}
RMW="-DBWE=0 -DECC=0"; EC="-DBWE=0 -DECC=1 -DGRAN=32"; EB="-DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1"
( mut m01_merge_strobe_inverted m_vlsi_sram_ctrl.sv 'if (i_wr_wstrb[b]) begin' 'if (!i_wr_wstrb[b]) begin' rand 3 1 $RMW ) &
( mut m02_ecc_no_correction m_vlsi_ecc_dec.sv 'assign o_data = i_data ^ w_hit_d;' 'assign o_data = i_data;' fault 3 2 $EC ) &
( mut m03_ue_flags_clean_word m_vlsi_ecc_dec.sv '~LPARA_VALID & ~1024'"'"'d1' '~LPARA_VALID' rand 3 3 $EC ) &
wait
( mut m04_ue_acc_never_set m_vlsi_axi4_sram.sv "reg_ue_acc <= 1'b1;" "reg_ue_acc <= 1'b0;" fault 3 4 $EC ) &
( mut m05_fifo_empty_stuck_low m_vlsi_fifo.sv 'reg_empty <= w_one_left;' "reg_empty <= 1'b0;" rand 3 5 $RMW ) &
( mut m06_rmw_no_write_skip m_vlsi_sram_ctrl.sv 'assign w_wr_skip = i_rmw_wr_now & reg_rmw_bad;' "assign w_wr_skip = 1'b0;" fault 3 6 $EC ) &
wait
( mut m07_credit_check_false_alarm m_vlsi_safe_mon.sv "(w_sum != ((PARA_R_PTR_WD+2)'(1) << PARA_R_PTR_WD))" "(w_sum != (((PARA_R_PTR_WD+2)'(1) << PARA_R_PTR_WD) + 1'b1))" rand 3 7 $EB ) &
( mut m08_encoder_ignores_address m_vlsi_ecc_enc.sv "o_chk[j] = i_achk[j] ^ (" "o_chk[j] = 1'b0 ^ (" fault 3 8 $EC ) &
( mut m09_ue_not_reported m_vlsi_sram_ctrl.sv 'assign w_dec_ue = |w_ue_g;' "assign w_dec_ue = 1'b0;" fault 3 9 $EC ) &
wait
ED="-DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2"
( mut m11_shadow_decoder_wrong_addr m_vlsi_sram_ctrl.sv "              .i_achk(reg_ret_achk)," "              .i_achk('0)," rand 3 11 $ED ) &
( mut m12_lockstep_shadow_stalled m_vlsi_axi4_sram.sv ".i_hadv(s_wr_commit)" ".i_hadv(1'b0)" rand 3 12 $ED ) &
( mut m13_hvalid_copy_wrong_set m_vlsi_axbeat.sv "reg_hvn <= w_hv_nx_n;" "reg_hvn <= w_hv_nx;" rand 3 13 $EB ) &
( mut m14_fifo_ptr_parity_wrong m_vlsi_fifo.sv "reg_pw   <= push_en ? ^(wr_ptr + 1'b1) : reg_pw;" "reg_pw   <= push_en ? ~^(wr_ptr + 1'b1) : reg_pw;" rand 3 14 $EB ) &
( mut m10_fifo_full_stuck_low m_vlsi_fifo.sv 'reg_full  <= w_one_space;' "reg_full  <= 1'b0;" rand 3 10 $RMW ) &
wait
echo DONE >> $V/results/mutants.txt
