#!/bin/bash
# Mutation test: each mutant injects one RTL bug into a copy of ../rtl; the testbench must report TB FAIL.
# Stimulus per mutant: perf mode, then rand seeds 7, 8, 9 until one fails.
# usage: ./run_mutants.sh   (results in work/mutants.txt; a surviving mutant shows "TB PASS")
HERE="$(cd "$(dirname "$0")" && pwd)"; N="$HERE/../rtl"; W="$HERE/work"; mkdir -p "$W"
OUT=$W/mutants.txt; : > $OUT
mut() { # id file nb sed-expr desc
  id=$1; f=$2; nb=$3; ex=$4; desc=$5
  rm -rf $W/mut_$id; mkdir -p $W/mut_$id; cp $N/*.sv $N/filelist.f $W/mut_$id/
  sed -i "$ex" $W/mut_$id/$f
  if cmp -s $N/$f $W/mut_$id/$f; then echo "$id | NOT-APPLIED | $desc" >> $OUT; return; fi
  res=""
  for st in "rand 6 7" "perf 1 1" "rand 6 8" "rand 6 9"; do
    set -- $st
    r=$("$HERE/run_sim.sh" $W/mut_$id $nb ${FDM:-8} "${OPTM:-}" $1 $2 $3 mut_$id | grep -E "^TB|COMPILE|error" | head -2 | tr '
' ' ')
    res="$r [$st]"
    case "$r" in *"TB FAIL"*) break;; esac
  done
  echo "$id | NB=$nb FD=${FDM:-8} | $desc | $res" >> $OUT
}
mut M01 m_vlsi_axbeat.sv 1 "s/(LPARA_WBITS_WD'(j) < w_wbits)/(LPARA_WBITS_WD'(j) <= w_wbits)/" "wrap mask off by one"
mut M02 m_vlsi_axbeat.sv 1 "s/(|(i_axaddr\[6:0\] \& ((7'd1 << i_axsize) - 7'd1)))/1'b0/" "misalignment check removed"
mut M03 m_vlsi_axbeat.sv 1 "s/assign w_hlast = (reg_cnt == {PARA_LEN_WD{1'b0}});/assign w_hlast = (reg_cnt == {{(PARA_LEN_WD-1){1'b0}},1'b1});/" "burst length off by one"
mut M04 m_vlsi_axbeat.sv 1 "s/{reg_addr\[PARA_ADDR_WD-1:LPARA_INCW\], w_next_low}/{{(PARA_ADDR_WD-LPARA_INCW){1'b0}}, w_next_low}/" "upper address bits dropped"
mut M05 m_vlsi_axbeat.sv 1 "s/default: w_next_low = w_wrap_low;/default: w_next_low = w_sum;/" "WRAP behaves as INCR"
mut M06 m_vlsi_sram_fanout.sv 1 "s/o_sram_we\[k\]    = w_wr_sel\[k\] \& ~i_wr_err;/o_sram_we[k]    = w_wr_sel[k];/" "SLVERR write not suppressed"
mut M07 m_vlsi_sram_fanout.sv 1 "s/assign o_rd_credit_ok = .*/assign o_rd_credit_ok = 1'b1;/" "no read credit limit (R FIFO overflow)"
FDM=2 mut M08 m_vlsi_bank_arb.sv 1 "s/(~i_wh_last | ~i_bfifo_full)/1'b1/" "BFIFO-full check removed"
mut M09 m_vlsi_axi_fifopack.sv 2 "s/i_sram_rdata\[i_reg_rd_bank_d\]/i_sram_rdata[0]/" "read data always from bank 0"
FDM=2 mut M10 m_vlsi_fifo.sv 1 "s/assign o_full  = .*/assign o_full  = 1'b0;/;/^                   (wr_ptr\[LPARA_ADDR_WD-1:0\] == rd_ptr\[LPARA_ADDR_WD-1:0\]);/d" "FIFO full stuck 0"
mut M11 m_vlsi_axi_fifopack.sv 1 "s/assign o_bfifo_data_in = {i_wr_id, i_wr_err};/assign o_bfifo_data_in = {{PARA_ID_WD{1'b0}}, i_wr_err};/" "BID lost"
mut M12 m_vlsi_axbeat.sv 1 "s/assign o_axready = ~reg_hvalid | w_done;/assign o_axready = 1'b1;/" "AX ready while busy"
mut M13 m_vlsi_bank_arb.sv 2 "s/assign o_bank_sel_rd = i_rh_addr\[LPARA_BYTE_LSB+:LPARA_BANK_WD\] ^/assign o_bank_sel_rd = ~i_rh_addr[LPARA_BYTE_LSB+:LPARA_BANK_WD] ^/" "read bank hash differs from write hash"
mut M14 m_vlsi_sram_fanout.sv 1 "s/o_reg_rd_last_d <= i_rd_last;/o_reg_rd_last_d <= 1'b0;/" "RLAST never set"
mut M15 m_vlsi_axi_fifopack.sv 1 "s/assign o_rdata  = w_r_data \& {PARA_DATA_WD{o_rvalid}};/assign o_rdata  = w_r_data;/" "RDATA not masked while invalid (X)"
mut M16 m_vlsi_axbeat.sv 1 "s/reg_err   <= w_err_calc;/reg_err   <= 1'b0;/" "SLVERR never reported"
mut M17 m_vlsi_sram_fanout.sv 1 "s/localparam \[PARA_R_PTR_WD:0\] LPARA_CRED_INIT = {1'b1, {PARA_R_PTR_WD{1'b0}}};/localparam [PARA_R_PTR_WD:0] LPARA_CRED_INIT = {1'b1, {PARA_R_PTR_WD{1'b0}}} + 1'b1;/" "read credit init +1 (overflow)"
mut M18 m_vlsi_axbeat.sv 1 "0,/reg_hvalid <= 1'b0;\$/s//reg_hvalid <= 1'b1;/" "head valid reset value 1"
OPTM=".PARA_AR_QUEUE_DEPTH(2)" mut M19 m_vlsi_axi4_sram.sv 1 "s/assign o_arready  = ~aq_full;/assign o_arready  = 1'b1;/" "AR queue full ignored (descriptor overflow)"
OPTM=".PARA_AR_QUEUE_DEPTH(2)" mut M20 m_vlsi_axi4_sram.sv 1 "s/\.i_pop     (w_ar_valid \& w_ar_ready),/.i_pop     (w_ar_valid),/" "AR queue popped without handshake"
echo DONE >> $OUT
