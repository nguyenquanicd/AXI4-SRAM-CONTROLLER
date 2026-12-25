#!/bin/bash
# Mutation test of the new logic of AXI_SRAM_4TH: each mutant must be caught (TB FAIL) by the regression config named.
# output: results/mutants.txt (name : verdict). Needs python3 from the oss-cad-suite.
export PATH=/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH
V=$(cd "$(dirname "$0")" && pwd); R=$V/../rtl; T=${TMPDIR:-/tmp}/ax4_mut; rm -rf $T; mkdir -p $T $V/results
: > $V/results/mutants.txt
JOBS=${JOBS:-2}   # mutants simulated at the same time
gate() { while [ $(jobs -rp | wc -l) -ge $JOBS ]; do wait -n; done; }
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
  r=$(vvp $d/sim.vvp +MODE=$mode +ROUNDS=$rounds +SEED=$seed $SF | grep -E "^TB " | head -1)
  case "$r" in *FAIL*) v=KILLED;; *PASS*) v=SURVIVED;; *) v="NO RESULT";; esac
  case "$n:$v" in c*:SURVIVED) v="CONTROL PASS";; c*:KILLED) v="CONTROL FAIL";; esac
  echo "$n : $v   ($mode $rounds ${SF:-} $*)" >> $V/results/mutants.txt
  [ "$v" = "NO RESULT" ] && cp $d/comp.log $V/results/mut_$n.comp.log
  rm -rf $d
}
RMW="-DBWE=0 -DECC=0"; EC="-DBWE=0 -DECC=1 -DGRAN=32"; EB="-DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1"
gate; ( mut m01_merge_strobe_inverted m_vlsi_sram_ctrl.sv 'if (i_wr_wstrb[b]) begin' 'if (!i_wr_wstrb[b]) begin' rand 3 1 $RMW ) &
gate; ( mut m02_ecc_no_correction m_vlsi_ecc_dec.sv 'assign o_data = i_data ^ w_hit_d;' 'assign o_data = i_data;' fault 3 2 $EC ) &
gate; ( mut m03_ue_flags_clean_word m_vlsi_ecc_dec.sv '~LPARA_VALID & ~1024'"'"'d1' '~LPARA_VALID' rand 3 3 $EC ) &
wait
gate; ( mut m04_ue_acc_never_set m_vlsi_axi4_sram.sv "reg_ue_acc <= 1'b1;" "reg_ue_acc <= 1'b0;" fault 3 4 $EC ) &
gate; ( mut m05_fifo_empty_stuck_low m_vlsi_fifo.sv 'reg_empty <= w_one_left;' "reg_empty <= 1'b0;" rand 3 5 $RMW ) &
gate; ( mut m06_rmw_no_write_skip m_vlsi_sram_ctrl.sv 'assign w_wr_skip = i_rmw_wr_now & reg_rmw_bad;' "assign w_wr_skip = 1'b0;" fault 3 6 $EC ) &
wait
gate; ( mut m07_credit_check_false_alarm m_vlsi_safe_mon.sv "(w_sum != ((PARA_R_PTR_WD+2)'(1) << PARA_R_PTR_WD))" "(w_sum != (((PARA_R_PTR_WD+2)'(1) << PARA_R_PTR_WD) + 1'b1))" rand 3 7 $EB ) &
gate; ( mut m08_encoder_ignores_address m_vlsi_ecc_enc.sv "o_chk[j] = i_achk[j] ^ (" "o_chk[j] = 1'b0 ^ (" fault 3 8 $EC ) &
gate; ( mut m09_ue_not_reported m_vlsi_sram_ctrl.sv 'assign w_dec_ue = |w_ue_g;' "assign w_dec_ue = 1'b0;" fault 3 9 $EC ) &
wait
ED="-DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2"
gate; ( mut m11_shadow_decoder_wrong_addr m_vlsi_sram_ctrl.sv "              .i_achk(reg_ret_achk)," "              .i_achk('0)," rand 3 11 $ED ) &
gate; ( mut m12_lockstep_shadow_stalled m_vlsi_axi4_sram.sv ".i_hadv(s_wr_commit)" ".i_hadv(1'b0)" rand 3 12 $ED ) &
gate; ( mut m13_hvalid_copy_wrong_set m_vlsi_axbeat.sv "reg_hvn <= w_hv_nx_n;" "reg_hvn <= w_hv_nx;" rand 3 13 $EB ) &
gate; ( mut m14_fifo_ptr_parity_wrong m_vlsi_fifo.sv "reg_pw   <= push_en ? ^(wr_ptr + 1'b1) : reg_pw;" "reg_pw   <= push_en ? ~^(wr_ptr + 1'b1) : reg_pw;" rand 3 14 $EB ) &
gate; ( mut m10_fifo_full_stuck_low m_vlsi_fifo.sv 'reg_full  <= w_one_space;' "reg_full  <= 1'b0;" rand 3 10 $RMW ) &
wait
# each of these removes one check of the return-path state: the injection campaign must report silent upsets
E2="-DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1"; EN="-DBWE=0 -DECC=1 -DGRAN=32 -DNB=2 -DASIL=1"
gate; ( SF="+SFLO=32 +SFHI=33"; mut m15_return_tag_check_removed m_vlsi_sram_ctrl.sv "assign w_tag_mm  = reg_rd_pending & (" "assign w_tag_mm  = 1'b0 & reg_rd_pending & (" sfault 32 15 $E2 ) &
gate; ( SF="+SFLO=46 +SFHI=46"; mut m16_rmw_copy_compare_removed m_vlsi_sram_ctrl.sv "assign w_rmw_mm = i_rmw_wr_now & (" "assign w_rmw_mm = 1'b0 & i_rmw_wr_now & (" sfault 24 16 $E2 ) &
wait
gate; ( SF="+SFLO=45 +SFHI=45"; mut m17_return_bank_check_removed m_vlsi_sram_ctrl.sv "assign w_bank_mm = (reg_rd_pending | i_ph_rd) & (" "assign w_bank_mm = 1'b0 & (" sfault 80 17 $EN ) &
gate; ( SF="+SFLO=32 +SFHI=33"; mut m18_return_alarm_not_connected m_vlsi_axi4_sram.sv "w_perr_rmw | w_perr_ue_acc | w_perr_ret)," "w_perr_rmw | w_perr_ue_acc)," sfault 32 18 $E2 ) &
wait
gate; ( SF="+SFLO=25 +SFHI=26"; mut m19_rmw_phase_copy_removed m_vlsi_rmw_ctl.sv "assign o_perr = (o_ph_rd & o_ph_wr) | ~(o_ph_rd ^ reg_ph_rdn) | ~(o_ph_wr ^ reg_ph_wrn);" "assign o_perr = (o_ph_rd & o_ph_wr);" sfault 48 19 $E2 ) &
wait
# without the head-valid qualification the lockstep compare sees uninitialised payload (unknown source bit 6)
gate; ( mut m20_lockstep_compare_unqualified m_vlsi_axi4_sram.sv "(w_wh_valid & ({w_wh_addr" "(1'b1 & ({w_wh_addr" rand 3 20 $ED ) &
wait
# without the tie-off the safety monitor sees floating bits when there is no AR queue
gate; ( mut m21_arq0_checker_bits_floating m_vlsi_axi4_sram.sv "assign w_perr_f[3] = 1'b0;" "" rand 3 21 $ED -DARQ0 ) &
wait
# without its complementary copy a use flag of the ECC copy compares can be upset or stuck without an alarm (F36)
gate; ( SF="+SFLO=47 +SFHI=47"; mut m22_dec_use_copy_removed m_vlsi_sram_ctrl.sv " | ~(reg_dec_use ^ reg_dec_use_n)" "" sfault 24 22 $ED ) &
gate; ( SF="+SFLO=48 +SFHI=48"; mut m23_enc_use_copy_removed m_vlsi_sram_ctrl.sv " | ~(reg_enc_use ^ reg_enc_use_n)" "" sfault 24 23 $ED ) &
wait
# controls: the unchanged RTL (a replacement by the same text) must pass every targeted campaign used above
K="assign w_rmw_mm = i_rmw_wr_now & ("
gate; ( SF="+SFLO=32 +SFHI=33"; mut c1_control_tag_sites m_vlsi_sram_ctrl.sv "$K" "$K" sfault 32 15 $E2 ) &
gate; ( SF="+SFLO=46 +SFHI=46"; mut c2_control_rmw_bad_site m_vlsi_sram_ctrl.sv "$K" "$K" sfault 24 16 $E2 ) &
gate; ( SF="+SFLO=45 +SFHI=45"; mut c3_control_bank_site m_vlsi_sram_ctrl.sv "$K" "$K" sfault 80 17 $EN ) &
gate; ( SF="+SFLO=25 +SFHI=26"; mut c4_control_phase_sites m_vlsi_sram_ctrl.sv "$K" "$K" sfault 48 19 $E2 ) &
gate; ( SF="+SFLO=47 +SFHI=48"; mut c8_control_use_flag_sites m_vlsi_sram_ctrl.sv "$K" "$K" sfault 48 22 $ED ) &
wait
rm -rf $T
echo DONE >> $V/results/mutants.txt
