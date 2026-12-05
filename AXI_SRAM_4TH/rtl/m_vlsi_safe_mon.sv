`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_safe_mon
//Function: Safety monitor and alarm aggregation of m_vlsi_axi4_sram.
//  - read-credit invariant:  credits + R-FIFO entries + beat in the read pipeline == 2**PARA_R_PTR_WD
//  - arbitration watchdog:   a request is present for PARA_TMO cycles but nothing was issued
//  - collects the other detectors and keeps every source in a sticky register
//    (cleared by reset only; a clear input can be added when the IP is integrated).
//
// Source bits of o_src:
//   0 uncorrectable ECC error        4 read-credit invariant violated
//   1 FIFO parity / pointer check           5 arbitration watchdog
//   2 AW/AR head state parity        6 control lockstep mismatch      (ASIL-D)
//   3 RMW phase / UE accumulator    7 ECC encoder/decoder mismatch   (ASIL-D)
//--------------------------------------

module m_vlsi_safe_mon #(
    parameter PARA_R_PTR_WD = 3,
    // watchdog limit in cycles (>= 4)
    parameter PARA_TMO      = 64,
    // 1: ASIL-B detectors, 2: ASIL-D detectors too
    parameter PARA_LEVEL    = 1,
    localparam LPARA_CNT_WD = $clog2(PARA_TMO + 1)
) (
    input  logic                      i_clk,
    input  logic                      i_rst_n,
    input  logic                      i_ecc_ue,       // pulse from the read return path
    input  logic                      i_fifo_perr,
    input  logic                      i_axb_perr,
    input  logic                      i_rmw_perr,
    input  logic                      i_lock_err,
    input  logic                      i_dup_err,
    input  logic [PARA_R_PTR_WD:0]    i_cred,
    input  logic [PARA_R_PTR_WD:0]    i_rcount,
    input  logic                      i_rpend,
    input  logic                      i_req,          // a write or read request is present
    input  logic                      i_progress,     // an access was issued this cycle
    output logic                      o_flt,
    output logic [7:0]                o_src
);

  logic [7:0]              w_raw;
  logic [7:0]              reg_src;
  logic [PARA_R_PTR_WD+1:0] w_sum;
  logic [LPARA_CNT_WD-1:0] reg_cnt;
  logic                    w_wd_hit;

  assign w_sum = {1'b0, i_cred} + {1'b0, i_rcount} + {{(PARA_R_PTR_WD+1){1'b0}}, i_rpend};

  // watchdog: the request and progress inputs come from the end of the arbitration chain, so they are
  // registered first (the limit is PARA_TMO + 1 cycles)
  logic reg_req, reg_prog;
  always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_wdin
    if (!i_rst_n) begin
      reg_req  <= 1'b0;
      reg_prog <= 1'b0;
    end else begin
      reg_req  <= i_req;
      reg_prog <= i_progress;
    end
  end

  always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_wd
    if (!i_rst_n) begin
      reg_cnt <= '0;
    end else if (reg_req & ~reg_prog) begin
      if (reg_cnt != LPARA_CNT_WD'(PARA_TMO)) begin
        reg_cnt <= reg_cnt + 1'b1;
      end
    end else begin
      reg_cnt <= '0;
    end
  end

  assign w_wd_hit = (reg_cnt == LPARA_CNT_WD'(PARA_TMO - 1)) & reg_req & ~reg_prog;

  always_comb begin : p_com_raw
    w_raw    = '0;
    w_raw[0] = i_ecc_ue;
    w_raw[1] = i_fifo_perr;
    w_raw[2] = i_axb_perr;
    w_raw[3] = i_rmw_perr;
    w_raw[4] = (w_sum != ((PARA_R_PTR_WD+2)'(1) << PARA_R_PTR_WD));
    w_raw[5] = w_wd_hit;
    if (PARA_LEVEL >= 2) begin
      w_raw[6] = i_lock_err;
      w_raw[7] = i_dup_err;
    end
  end

  always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_src
    if (!i_rst_n) begin
      reg_src <= '0;
      o_flt   <= 1'b0;
    end else begin
      reg_src <= reg_src | w_raw;
      o_flt   <= |reg_src;          // from the sticky register: no OR of all raw sources behind the checkers
    end
  end

  assign o_src = reg_src;

endmodule : m_vlsi_safe_mon
