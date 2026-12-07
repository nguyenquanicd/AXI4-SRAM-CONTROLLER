// Binding of the specification's fault classes to internal state of m_vlsi_axi4_sram.
// Written with knowledge of the RTL. It says only WHERE an upset is applied and WHEN that state is in use;
// the expected alarm sources are in spec_expected.svh (written from the specification only).
//
// A class is a list of targets. k_apply() flips one random bit of the target; k_live() is true in a cycle in
// which the target holds state that the design is going to use or compare.

  typedef enum int {
    C_FIFO_ENTRY, C_FIFO_POINTER, C_FIFO_FLAG, C_FIFO_PTR_SHADOW, C_HEAD_STATE, C_HEAD_VALID, C_HEAD_VALID_COPY,
    C_UE_ACCUM, C_UE_ACCUM_COPY, C_RMW_PHASE, C_RMW_PHASE_COPY, C_RET_TAG, C_RET_BANK, C_MERGE_REG, C_MERGE_COPY,
    C_CREDIT, C_CREDIT_SHADOW, C_SHADOW_HEAD, C_SHADOW_CTRL, C_RMW_BAD, C_NUM
  } fclass_e;

  // the RMW path exists only if some strobe group can be partly strobed
  localparam bit HAS_RMW = (MGW == 1) || (GBM > 1);

  // number of targets of a class in this build (0: the state does not exist or is never used)
  function automatic int k_targets(input int c);
    case (c)
      C_FIFO_ENTRY:      k_targets = (`ARQ != 0) ? 4 : 3;
      C_FIFO_POINTER:    k_targets = (`ARQ != 0) ? 8 : 6;
      C_FIFO_FLAG:       k_targets = (`ARQ != 0) ? 8 : 6;
      C_FIFO_PTR_SHADOW: k_targets = (`ASIL >= 2) ? ((`ARQ != 0) ? 8 : 6) : 0;
      C_HEAD_STATE:      k_targets = 10;
      C_HEAD_VALID:      k_targets = 2;
      C_HEAD_VALID_COPY: k_targets = (`ASIL >= 1) ? 2 : 0;
      C_UE_ACCUM:        k_targets = 1;
      C_UE_ACCUM_COPY:   k_targets = (`ASIL >= 1) ? 1 : 0;
      C_RMW_PHASE:       k_targets = 2;
      C_RMW_PHASE_COPY:  k_targets = (`ASIL >= 1) ? 2 : 0;
      C_RET_TAG:         k_targets = 3;
      C_RET_BANK:        k_targets = (NB > 1) ? 1 : 0;
      C_MERGE_REG:       k_targets = (HAS_RMW && RMWF == 0) ? 1 : 0;
      C_MERGE_COPY:      k_targets = (HAS_RMW && `ASIL >= 1 && RMWF == 0) ? 1 : 0;
      C_CREDIT:          k_targets = 1;
      C_CREDIT_SHADOW:   k_targets = (`ASIL >= 2) ? 1 : 0;
      C_SHADOW_HEAD:     k_targets = (`ASIL >= 2) ? 12 : 0;
      C_RMW_BAD:         k_targets = (HAS_RMW && `ASIL >= 1 && ECC != 0 && RMWF == 0) ? 2 : 0;
      C_SHADOW_CTRL:     k_targets = (`ASIL >= 2) ? 3 : 0;
      default:           k_targets = 0;
    endcase
  endfunction

  // FIFO fill state: 0 empty, 1 partly filled, 2 full. FIFO order W, R, B, AR queue.
  function automatic int fill_of(input bit empty, input bit full); fill_of = empty ? 0 : full ? 2 : 1; endfunction
  function automatic int fifo_state(input int f);
    case (f)
      0:       fifo_state = fill_of(u_dut.u_wfifo.reg_empty, u_dut.u_wfifo.reg_full);
      1:       fifo_state = fill_of(u_dut.u_rfifo.reg_empty, u_dut.u_rfifo.reg_full);
      2:       fifo_state = fill_of(u_dut.u_bfifo.reg_empty, u_dut.u_bfifo.reg_full);
`ifndef ARQ0
      3:       fifo_state = fill_of(u_dut.g_ar_queue.u_arq.reg_empty, u_dut.g_ar_queue.u_arq.reg_full);
`endif
      default: fifo_state = -1;
    endcase
  endfunction

  // FIFO targets are numbered FIFO by FIFO in the order W, R, B, AR queue.
  function automatic bit k_live(input int c, input int t);
    k_live = 1'b1;
    case (c)
      // pointers, flags and the credit are hit with the FIFO empty, partly filled and full in turn
      C_FIFO_POINTER, C_FIFO_FLAG, C_FIFO_PTR_SHADOW: k_live = (fifo_state(t / 2) == k_bit % 3);
      C_CREDIT, C_CREDIT_SHADOW: k_live = (fifo_state(1) == k_bit % 3);
      C_FIFO_ENTRY: case (t)
        0: k_live = (u_dut.u_wfifo.reg_empty === 1'b0);
        1: k_live = (u_dut.u_rfifo.reg_empty === 1'b0);
        2: k_live = (u_dut.u_bfifo.reg_empty === 1'b0);
`ifndef ARQ0
        3: k_live = (u_dut.g_ar_queue.u_arq.reg_empty === 1'b0);
`endif
        default: ;
      endcase
      C_HEAD_STATE: k_live = (t < 5) ? (u_dut.u_axbeat_wr.reg_hvalid === 1'b1) : (u_dut.u_axbeat_rd.reg_hvalid === 1'b1);
      C_SHADOW_HEAD: if (t < 10) k_live = (t < 5) ? (u_dut.u_axbeat_wr.reg_hvalid === 1'b1)
                                                  : (u_dut.u_axbeat_rd.reg_hvalid === 1'b1);
      C_RMW_BAD:    k_live = (u_dut.w_rmw_wr_now === 1'b1);
      // head-valid flags: even trials hit a valid head, odd trials an idle one (the plan asks for both)
      C_HEAD_VALID, C_HEAD_VALID_COPY: k_live = (((t == 0) ? u_dut.u_axbeat_wr.reg_hvalid : u_dut.u_axbeat_rd.reg_hvalid) === ~k_bit[0]);
      C_RET_TAG:    k_live = (u_dut.u_sram_ctrl.reg_rd_pending === 1'b1);
      C_RET_BANK:   k_live = (u_dut.u_sram_ctrl.reg_rd_pending === 1'b1) || (u_dut.w_ph_rd === 1'b1);
      C_MERGE_REG, C_MERGE_COPY: k_live = (u_dut.w_rmw_wr_now === 1'b1);
      default: ;
    endcase
  endfunction

  // flip bit k_bit (modulo the width) and report the width, so a caller can walk every bit
  int k_bit = 0, k_w = 1;
  `define KFLIP(sig) begin k_w = $bits(sig); ftmp = 128'(sig); ftmp[k_bit % $bits(sig)] = ~ftmp[k_bit % $bits(sig)]; sig = ftmp[$bits(sig)-1:0]; end

  // storage bit of the entry at the read pointer (the next one the design consumes)
  `define HEADENTRY(f, depth) begin e = f.rd_ptr % depth; `KFLIP(f.mem[e]) end

  // state that exists only in some builds is flipped from guarded processes
  event ev_k;
  int k_c, k_t;

  generate if (`ASIL >= 1) begin : g_k_l1
    always @(ev_k) case (k_c)
      C_HEAD_VALID_COPY: if (k_t == 0) u_dut.u_axbeat_wr.g_par.reg_hvn = ~u_dut.u_axbeat_wr.g_par.reg_hvn;
                         else          u_dut.u_axbeat_rd.g_par.reg_hvn = ~u_dut.u_axbeat_rd.g_par.reg_hvn;
      C_UE_ACCUM_COPY:   u_dut.g_ue_chk.reg_ue_accn = ~u_dut.g_ue_chk.reg_ue_accn;
      C_RMW_PHASE_COPY:  if (k_t == 0) u_dut.u_rmw_ctl.g_safe.reg_ph_rdn = ~u_dut.u_rmw_ctl.g_safe.reg_ph_rdn;
                         else          u_dut.u_rmw_ctl.g_safe.reg_ph_wrn = ~u_dut.u_rmw_ctl.g_safe.reg_ph_wrn;
      default: ;
    endcase
  end endgenerate

  generate if (`ASIL >= 1 && RMWF == 0) begin : g_k_merge
    always @(ev_k) if (k_c == C_MERGE_COPY) `KFLIP(u_dut.u_sram_ctrl.g_safe.g_rmw_copy.reg_m_n)
  end endgenerate

  generate if (`ASIL >= 1 && ECC != 0 && RMWF == 0) begin : g_k_bad
    always @(ev_k) if (k_c == C_RMW_BAD) begin
      if (k_t == 0) `KFLIP(u_dut.u_sram_ctrl.reg_rmw_bad) else `KFLIP(u_dut.u_sram_ctrl.g_safe.g_rmw_copy.reg_rmw_bad_n)
    end
  end endgenerate

  generate if (`ASIL >= 2) begin : g_k_l2
    int e;
    always @(ev_k) case (k_c)
      C_FIFO_PTR_SHADOW: case (k_t)
        0: `KFLIP(u_dut.u_wfifo.g_lock.s_wr_ptr)
        1: `KFLIP(u_dut.u_wfifo.g_lock.s_rd_ptr)
        2: `KFLIP(u_dut.u_rfifo.g_lock.s_wr_ptr)
        3: `KFLIP(u_dut.u_rfifo.g_lock.s_rd_ptr)
        4: `KFLIP(u_dut.u_bfifo.g_lock.s_wr_ptr)
        5: `KFLIP(u_dut.u_bfifo.g_lock.s_rd_ptr)
`ifndef ARQ0
        6: `KFLIP(u_dut.g_ar_queue.u_arq.g_lock.s_wr_ptr)
        7: `KFLIP(u_dut.g_ar_queue.u_arq.g_lock.s_rd_ptr)
`endif
        default: ;
      endcase
      C_CREDIT_SHADOW: `KFLIP(u_dut.g_lock.reg_cred_s)
      C_SHADOW_HEAD: case (k_t)
        0: `KFLIP(u_dut.g_lock.u_axbeat_wr_s.reg_addr)
        1: `KFLIP(u_dut.g_lock.u_axbeat_wr_s.reg_id)
        2: `KFLIP(u_dut.g_lock.u_axbeat_wr_s.reg_cnt)
        3: `KFLIP(u_dut.g_lock.u_axbeat_wr_s.reg_last)
        4: `KFLIP(u_dut.g_lock.u_axbeat_wr_s.reg_err)
        5: `KFLIP(u_dut.g_lock.u_axbeat_rd_s.reg_addr)
        6: `KFLIP(u_dut.g_lock.u_axbeat_rd_s.reg_id)
        7: `KFLIP(u_dut.g_lock.u_axbeat_rd_s.reg_cnt)
        8: `KFLIP(u_dut.g_lock.u_axbeat_rd_s.reg_last)
        9: `KFLIP(u_dut.g_lock.u_axbeat_rd_s.reg_err)
        10: `KFLIP(u_dut.g_lock.u_axbeat_wr_s.reg_hvalid)
        11: `KFLIP(u_dut.g_lock.u_axbeat_rd_s.reg_hvalid)
        default: ;
      endcase
      C_SHADOW_CTRL: case (k_t)
        0: `KFLIP(u_dut.g_lock.u_arbiter_s.arb_toggle)
        1: `KFLIP(u_dut.g_lock.u_rmw_ctl_s.o_ph_rd)
        2: `KFLIP(u_dut.g_lock.u_rmw_ctl_s.o_ph_wr)
        default: ;
      endcase
      default: ;
    endcase
  end endgenerate

  task automatic k_apply(input int c, input int t);
    int e;
    begin
      k_c = c; k_t = t; k_w = 1;
      case (c)
        C_FIFO_ENTRY: case (t)
          0: `HEADENTRY(u_dut.u_wfifo, `FD)
          1: `HEADENTRY(u_dut.u_rfifo, `FD)
          2: `HEADENTRY(u_dut.u_bfifo, `FD)
`ifndef ARQ0
          3: `HEADENTRY(u_dut.g_ar_queue.u_arq, 4)
`endif
          default: ;
        endcase
        C_FIFO_POINTER: case (t)
          0: `KFLIP(u_dut.u_wfifo.wr_ptr)
          1: `KFLIP(u_dut.u_wfifo.rd_ptr)
          2: `KFLIP(u_dut.u_rfifo.wr_ptr)
          3: `KFLIP(u_dut.u_rfifo.rd_ptr)
          4: `KFLIP(u_dut.u_bfifo.wr_ptr)
          5: `KFLIP(u_dut.u_bfifo.rd_ptr)
`ifndef ARQ0
          6: `KFLIP(u_dut.g_ar_queue.u_arq.wr_ptr)
          7: `KFLIP(u_dut.g_ar_queue.u_arq.rd_ptr)
`endif
          default: ;
        endcase
        C_FIFO_FLAG: case (t)
          0: `KFLIP(u_dut.u_wfifo.reg_empty)
          1: `KFLIP(u_dut.u_wfifo.reg_full)
          2: `KFLIP(u_dut.u_rfifo.reg_empty)
          3: `KFLIP(u_dut.u_rfifo.reg_full)
          4: `KFLIP(u_dut.u_bfifo.reg_empty)
          5: `KFLIP(u_dut.u_bfifo.reg_full)
`ifndef ARQ0
          6: `KFLIP(u_dut.g_ar_queue.u_arq.reg_empty)
          7: `KFLIP(u_dut.g_ar_queue.u_arq.reg_full)
`endif
          default: ;
        endcase
        C_HEAD_STATE: case (t)
          0: `KFLIP(u_dut.u_axbeat_wr.reg_addr)
          1: `KFLIP(u_dut.u_axbeat_wr.reg_id)
          2: `KFLIP(u_dut.u_axbeat_wr.reg_cnt)
          3: `KFLIP(u_dut.u_axbeat_wr.reg_last)
          4: `KFLIP(u_dut.u_axbeat_wr.reg_err)
          5: `KFLIP(u_dut.u_axbeat_rd.reg_addr)
          6: `KFLIP(u_dut.u_axbeat_rd.reg_id)
          7: `KFLIP(u_dut.u_axbeat_rd.reg_cnt)
          8: `KFLIP(u_dut.u_axbeat_rd.reg_last)
          9: `KFLIP(u_dut.u_axbeat_rd.reg_err)
          default: ;
        endcase
        C_HEAD_VALID: if (t == 0) `KFLIP(u_dut.u_axbeat_wr.reg_hvalid) else `KFLIP(u_dut.u_axbeat_rd.reg_hvalid)
        C_UE_ACCUM:   `KFLIP(u_dut.reg_ue_acc)
        C_RMW_PHASE:  if (t == 0) `KFLIP(u_dut.u_rmw_ctl.o_ph_rd) else `KFLIP(u_dut.u_rmw_ctl.o_ph_wr)
        C_RET_TAG: case (t)
          0: `KFLIP(u_dut.u_sram_ctrl.reg_ret_id)
          1: `KFLIP(u_dut.u_sram_ctrl.reg_ret_last)
          2: `KFLIP(u_dut.u_sram_ctrl.reg_ret_err)
          default: ;
        endcase
        C_RET_BANK:   `KFLIP(u_dut.u_sram_ctrl.reg_ret_bank)
        C_MERGE_REG:  `KFLIP(u_dut.u_sram_ctrl.reg_m)
        C_CREDIT:     `KFLIP(u_dut.u_sram_ctrl.reg_rbeat_cred)
        default:      -> ev_k;      // state that exists only in some builds
      endcase
    end
  endtask
