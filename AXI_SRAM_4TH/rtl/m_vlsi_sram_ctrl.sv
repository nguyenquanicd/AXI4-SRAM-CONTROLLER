`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_sram_ctrl
//Function: Per-bank SRAM control and data fan-out, read return path with the optional
//          ECC decoder, read-modify-write merge and ECC encoder, R-FIFO beat credit.
//Change vs m_vlsi_sram_fanout of AXI_SRAM_3RD:
//  - SRAM word = data + check bits (PARA_ECC_EN), written/read through the SEC-DED
//    encoder/decoder (address in ECC); layout: {check bits of groups NG-1..0, data}.
//  - macro write strobe has PARA_MGW groups (1 = the macro has no strobe).
//  - RMW: the read of an rmw_start returns in the ph_rd cycle, is decoded/corrected,
//    merged with the head W beat and written back (see m_vlsi_rmw_ctl).
//  - the read return path (bank mux, decoder) is shared by normal reads and RMW reads.
//  - PARA_SAFE (safety level >= 1): the state between issue and use that no other mechanism covers is
//    checked: parity over the read-return tag {id, last, err} and over the return bank, complementary
//    copies of the RMW merge register and of the RMW uncorrectable flag (o_ret_perr, registered).
//--------------------------------------

module m_vlsi_sram_ctrl #(
    parameter PARA_DATA_WD   = 32,
    parameter PARA_ADDR_WD   = 32,
    parameter PARA_ID_WD     = 4,
    parameter PARA_NUM_BANKS = 1,
    // log2 of the R FIFO depth (number of read credits = 2**PARA_R_PTR_WD)
    parameter PARA_R_PTR_WD  = 3,
    parameter PARA_ECC_EN    = 0,
    // data bits per code word, number of code words per SRAM word, check bits per code word
    parameter PARA_ECC_GRAN  = 32,
    parameter PARA_NG        = 1,
    parameter PARA_CB        = 0,
    // word-address bits that the macro decodes (folded into the ECC)
    parameter PARA_IDX_WD    = 10,
    // macro write-strobe groups (1 = no strobe)
    parameter PARA_MGW       = 4,
    parameter PARA_RMW_FAST  = 0,
    // 1: duplicated ECC encoder/decoder (kept hierarchy) with a registered output compare (ASIL-D)
    parameter PARA_DUP       = 0,
    // 1: check the read-return tag and the RMW registers (safety level >= 1)
    parameter PARA_SAFE      = 0,
    localparam LPARA_STRB_WD = PARA_DATA_WD / 8,
    localparam LPARA_BYTE_LSB = $clog2(PARA_DATA_WD / 8),
    localparam LPARA_BANK_WD = (PARA_NUM_BANKS <= 1) ? 1 : $clog2(PARA_NUM_BANKS),
    localparam LPARA_SDW     = PARA_DATA_WD + PARA_NG * PARA_CB
) (
    input logic i_clk,
    input logic i_rst_n,

    // Issue / bank-select inputs (from m_vlsi_bank_arb, m_vlsi_rmw_ctl)
    input logic                     i_wr_commit,
    input logic                     i_rmw_start,
    input logic                     i_rmw_wr_now,
    input logic                     i_ph_rd,
    input logic                     i_rd_issue,
    input logic [LPARA_BANK_WD-1:0] i_bank_sel_wr,
    input logic [LPARA_BANK_WD-1:0] i_bank_sel_rd,

    // Head beat fields
    input logic [PARA_ADDR_WD-1:0]  i_wr_addr,
    input logic                     i_wr_err,
    input logic                     i_wr_any,
    input logic [PARA_DATA_WD-1:0]  i_wr_wdata,
    input logic [LPARA_STRB_WD-1:0] i_wr_wstrb,
    input logic [PARA_ADDR_WD-1:0]  i_rd_addr,
    input logic [PARA_ID_WD-1:0]    i_rd_id,
    input logic                     i_rd_last,
    input logic                     i_rd_err,

    // R beat popped by the master (credit return)
    input logic i_rfifo_pop,

    // SRAM (one set per bank)
    output logic [PARA_NUM_BANKS-1:0][PARA_ADDR_WD-1:0] o_sram_addr,
    output logic [PARA_NUM_BANKS-1:0][LPARA_SDW-1:0]    o_sram_wdata,
    output logic [PARA_NUM_BANKS-1:0][PARA_MGW-1:0]     o_sram_wstrb,
    output logic [PARA_NUM_BANKS-1:0]                   o_sram_we,
    output logic [PARA_NUM_BANKS-1:0]                   o_sram_oe,
    input  logic [PARA_NUM_BANKS-1:0][LPARA_SDW-1:0]    i_sram_rdata,

    // Read return / credit
    output logic                    o_rd_credit_ok,
    output logic                    o_rd_pending,     // a normal read returns this cycle (R FIFO push)
    output logic [PARA_DATA_WD-1:0] o_rd_data,        // corrected data
    output logic [PARA_ID_WD-1:0]   o_rd_id,
    output logic                    o_rd_last,
    output logic                    o_rd_err,         // addressing error or uncorrectable ECC error
    output logic                    o_rmw_ue,         // RMW read returned an uncorrectable word
    output logic                    o_ecc_ce,         // pulse: a single-bit error was corrected
    output logic                    o_ecc_ue,         // pulse: uncorrectable error found
    output logic [PARA_R_PTR_WD:0]  o_cred,           // free R-FIFO credits (for the invariant monitor)
    output logic                    o_dup_err,        // ECC encoder / decoder copy mismatch (registered)
    output logic                    o_ret_perr        // return tag / RMW register check failed (registered)
);

  localparam [PARA_R_PTR_WD:0] LPARA_CRED_INIT = {1'b1, {PARA_R_PTR_WD{1'b0}}};
  localparam LPARA_GB = LPARA_STRB_WD / PARA_MGW;     // bytes per macro strobe group

  logic [PARA_R_PTR_WD:0]     reg_rbeat_cred;
  logic [PARA_NUM_BANKS-1:0]  w_wr_sel;
  logic                       reg_rd_pending;

  // Read return meta (payload, resetless): valid only while a read returns
  logic [PARA_ID_WD-1:0]      reg_ret_id;
  logic                       reg_ret_last;
  logic                       reg_ret_err;
  logic [LPARA_BANK_WD-1:0]   reg_ret_bank;
  localparam LPARA_CBW = (PARA_CB == 0) ? 1 : PARA_CB;
  logic [LPARA_CBW-1:0]       reg_ret_achk;      // address contribution of the returning word

  logic [LPARA_SDW-1:0]       w_ret_word;
  logic [PARA_DATA_WD-1:0]    w_dec_data;
  logic [PARA_NG-1:0]         w_sbe_g;           // per code word: single-bit error found
  logic [PARA_NG-1:0]         w_ue_g;            // per code word: uncorrectable error found
  logic                       w_dmm;             // decoder copy mismatch
  logic                       w_emm;             // encoder copy mismatch
  logic [PARA_NG-1:0]         w_touch_g;         // per code word: the RMW rewrites it
  logic                       w_dec_ue;          // any code word (normal read)
  logic                       w_ev_sbe;          // event view: all words (read) / touched words (RMW)
  logic                       w_ev_ue;
  logic                       w_rmw_ue_rel;
  logic                       reg_rmw_bad;       // the last RMW read met an uncorrectable word

  logic [PARA_DATA_WD-1:0]    w_merged;
  logic [PARA_DATA_WD-1:0]    reg_m;
  logic [PARA_DATA_WD-1:0]    w_wd_pre;
  logic [LPARA_SDW-1:0]       w_wd_word;
  logic [PARA_MGW-1:0]        w_stb;
  logic                       w_wen_ok;
  logic                       w_wr_skip;         // RMW write-back suppressed: the old word was uncorrectable

  logic [PARA_IDX_WD-1:0]     w_wr_idx;
  logic [PARA_IDX_WD-1:0]     w_rd_idx;

  assign w_wr_idx = i_wr_addr[LPARA_BYTE_LSB+:PARA_IDX_WD];
  assign w_rd_idx = i_rd_addr[LPARA_BYTE_LSB+:PARA_IDX_WD];

  // ============================================================================
  // Read return path: bank mux, ECC decode
  // ============================================================================
  generate
    if (PARA_NUM_BANKS == 1) begin : g_ret_one
      assign w_ret_word = i_sram_rdata[0];
    end else begin : g_ret_mux
      assign w_ret_word = i_sram_rdata[reg_ret_bank];
    end
  endgenerate

  // Address contribution to the check bits: for the write word, and registered at issue time for the
  // read-return word (removes the address XOR tree from the decode path).
  logic [LPARA_CBW-1:0] w_wr_achk;
  logic [LPARA_CBW-1:0] w_ret_achk_n;
  generate
    if (PARA_ECC_EN != 0) begin : g_achk
      m_vlsi_ecc_achk #(
          .PARA_DATA_WD(PARA_ECC_GRAN),
          .PARA_ADDR_WD(PARA_IDX_WD),
          .PARA_CHK_WD (PARA_CB)
      ) u_achk_wr (
          .i_addr(w_wr_idx),
          .o_achk(w_wr_achk)
      );
      m_vlsi_ecc_achk #(
          .PARA_DATA_WD(PARA_ECC_GRAN),
          .PARA_ADDR_WD(PARA_IDX_WD),
          .PARA_CHK_WD (PARA_CB)
      ) u_achk_rd (
          .i_addr(i_rmw_start ? w_wr_idx : w_rd_idx),
          .o_achk(w_ret_achk_n)
      );
    end else begin : g_noachk
      assign w_wr_achk    = '0;
      assign w_ret_achk_n = '0;
    end
  endgenerate

  generate
    if (PARA_ECC_EN != 0) begin : g_dec
      for (genvar g = 0; g < PARA_NG; g++) begin : g_grp
        logic w_aerr_unused;
        m_vlsi_ecc_dec #(
            .PARA_DATA_WD(PARA_ECC_GRAN),
            .PARA_ADDR_WD(PARA_IDX_WD),
            .PARA_CHK_WD (PARA_CB)
        ) u_dec (
            .i_data(w_ret_word[g*PARA_ECC_GRAN+:PARA_ECC_GRAN]),
            .i_chk (w_ret_word[PARA_DATA_WD+g*PARA_CB+:PARA_CB]),
            .i_achk(reg_ret_achk),
            .o_data(w_dec_data[g*PARA_ECC_GRAN+:PARA_ECC_GRAN]),
            .o_sbe (w_sbe_g[g]),
            .o_ue  (w_ue_g[g]),
            .o_aerr(w_aerr_unused)
        );
      end
      if (PARA_DUP != 0) begin : g_dup
        // The corrected data and the sbe/ue classes of the two decoders are XORed and every difference bit is
        // registered before the OR, so the compare path is the decoder plus one XOR (PARA_ECC_GRAN <= 32 at
        // the safety levels, see the guard in the top level).
        logic [PARA_DATA_WD+2*PARA_NG-1:0] reg_dmm;
        logic w_dec_use;
        logic w_dec_use_n;
        logic reg_dec_use;                // the registered difference belongs to a word that was used
        logic reg_dec_use_n;              // complementary copy: a stuck flag would switch the compare off unseen
        for (genvar g = 0; g < PARA_NG; g++) begin : g_grp
          logic [PARA_ECC_GRAN-1:0] s_data;
          logic s_sbe, s_ue, s_aerr;
          (* keep_hierarchy = "yes", dont_touch = "true" *)
          m_vlsi_ecc_dec #(
              .PARA_DATA_WD(PARA_ECC_GRAN),
              .PARA_ADDR_WD(PARA_IDX_WD),
              .PARA_CHK_WD (PARA_CB)
          ) u_dec_s (
              .i_data(w_ret_word[g*PARA_ECC_GRAN+:PARA_ECC_GRAN]),
              .i_chk (w_ret_word[PARA_DATA_WD+g*PARA_CB+:PARA_CB]),
              .i_achk(reg_ret_achk),
              .o_data(s_data),
              .o_sbe (s_sbe),
              .o_ue  (s_ue),
              .o_aerr(s_aerr)
          );
          always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_dmm
            if (!i_rst_n) begin
              reg_dmm[g*(PARA_ECC_GRAN+2)+:(PARA_ECC_GRAN+2)] <= '0;
            end else begin
              reg_dmm[g*(PARA_ECC_GRAN+2)+:(PARA_ECC_GRAN+2)] <= {w_dec_data[g*PARA_ECC_GRAN+:PARA_ECC_GRAN] ^ s_data,
                                                                  w_sbe_g[g] ^ s_sbe, w_ue_g[g] ^ s_ue};
            end
          end
        end
        // The decoder input is used only in the cycle a read or an RMW read returns. Other cycles are not
        // compared: the macro output may be unknown there and the source bit of the monitor is sticky.
        assign w_dec_use = reg_rd_pending | i_ph_rd;
        (* keep_hierarchy = "yes", dont_touch = "true" *)
        VLSIT_CELL_INV u_inv_dec_use (.I(w_dec_use), .ZN(w_dec_use_n));
        always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_dec_use
          if (!i_rst_n) begin
            reg_dec_use   <= 1'b0;
            reg_dec_use_n <= 1'b1;
          end else begin
            reg_dec_use   <= w_dec_use;
            reg_dec_use_n <= w_dec_use_n;
          end
        end
        assign w_dmm = (reg_dec_use & (|reg_dmm)) | ~(reg_dec_use ^ reg_dec_use_n);
      end else begin : g_nodup
        assign w_dmm = 1'b0;
      end
    end else begin : g_nodec
      assign w_dec_data = w_ret_word[PARA_DATA_WD-1:0];
      assign w_sbe_g    = '0;
      assign w_ue_g     = '0;
      assign w_dmm      = 1'b0;
    end
  endgenerate

  assign w_dec_ue = |w_ue_g;

  // Code words that an RMW rewrites: with a macro strobe per code word only the words with a
  // strobe bit (the others are not written), with a whole-word macro write all of them.
  // Without ECC there is no code word (w_sbe_g and w_ue_g are 0) and PARA_ECC_GRAN has no meaning.
  generate
    if (PARA_MGW == 1 || PARA_ECC_EN == 0) begin : g_touch_all
      assign w_touch_g = {PARA_NG{1'b1}};
    end else begin : g_touch_grp
      always_comb begin : p_com_touch
        w_touch_g = '0;
        for (int g = 0; g < PARA_NG; g++) begin
          w_touch_g[g] = |i_wr_wstrb[g*(PARA_ECC_GRAN/8)+:(PARA_ECC_GRAN/8)];
        end
      end
    end
  endgenerate

  assign w_rmw_ue_rel = |(w_ue_g & w_touch_g);
  assign w_ev_sbe     = i_ph_rd ? (|(w_sbe_g & w_touch_g)) : (|w_sbe_g);
  assign w_ev_ue      = i_ph_rd ? w_rmw_ue_rel : w_dec_ue;

  assign o_rd_data = w_dec_data;
  assign o_rd_id   = reg_ret_id;
  assign o_rd_last = reg_ret_last;
  assign o_rd_err  = reg_ret_err | w_dec_ue;
  assign o_rd_pending = reg_rd_pending;
  // reported in the RMW write phase from the registered flag (see g_skip): the decode result is not
  // routed to the BRESP error accumulator in the cycle it is computed
  assign o_rmw_ue  = w_wr_skip;

  // ============================================================================
  // RMW merge: bytes with a strobe come from the W beat, the others from the old word
  // ============================================================================
  always_comb begin : p_com_merge
    w_merged = w_dec_data;
    for (int b = 0; b < LPARA_STRB_WD; b++) begin
      if (i_wr_wstrb[b]) begin
        w_merged[b*8+:8] = i_wr_wdata[b*8+:8];
      end
    end
  end

  generate
    if (PARA_RMW_FAST == 0) begin : g_mreg
      // registered merge: the write of the next cycle starts from a flop
      always_ff @(posedge i_clk) begin : p_ff_m
        if (i_ph_rd) begin
          reg_m <= w_merged;
        end
      end
      assign w_wd_pre = i_rmw_wr_now ? reg_m : i_wr_wdata;
    end else begin : g_mthru
      // merge through: the old word is written back in the cycle it returns
      always_comb begin : p_com_m_unused
        reg_m = '0;                 // no merge register in this mode
      end
      assign w_wd_pre = i_ph_rd ? w_merged : i_wr_wdata;
    end
  endgenerate

  // ============================================================================
  // Write word: ECC encode per code word
  // ============================================================================
  generate
    if (PARA_ECC_EN != 0) begin : g_enc
      logic [PARA_NG*PARA_CB-1:0] w_chk;
      for (genvar g = 0; g < PARA_NG; g++) begin : g_grp
        m_vlsi_ecc_enc #(
            .PARA_DATA_WD(PARA_ECC_GRAN),
            .PARA_ADDR_WD(PARA_IDX_WD),
            .PARA_CHK_WD (PARA_CB)
        ) u_enc (
            .i_data(w_wd_pre[g*PARA_ECC_GRAN+:PARA_ECC_GRAN]),
            .i_achk(w_wr_achk),
            .o_chk (w_chk[g*PARA_CB+:PARA_CB])
        );
      end
      assign w_wd_word = {w_chk, w_wd_pre};
      if (PARA_DUP != 0) begin : g_dup
        logic [PARA_NG-1:0] reg_emm;
        logic w_enc_use;
        logic w_enc_use_n;
        logic reg_enc_use;                // the registered difference belongs to a committed write
        logic reg_enc_use_n;              // complementary copy: a stuck flag would switch the compare off unseen
        for (genvar g = 0; g < PARA_NG; g++) begin : g_grp
          logic [PARA_CB-1:0] s_chk;
          (* keep_hierarchy = "yes", dont_touch = "true" *)
          m_vlsi_ecc_enc #(
              .PARA_DATA_WD(PARA_ECC_GRAN),
              .PARA_ADDR_WD(PARA_IDX_WD),
              .PARA_CHK_WD (PARA_CB)
          ) u_enc_s (
              .i_data(w_wd_pre[g*PARA_ECC_GRAN+:PARA_ECC_GRAN]),
              .i_achk(w_wr_achk),
              .o_chk (s_chk)
          );
          always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_emm
            if (!i_rst_n) begin
              reg_emm[g] <= 1'b0;
            end else begin
              reg_emm[g] <= (w_chk[g*PARA_CB+:PARA_CB] != s_chk);
            end
          end
        end
        assign w_enc_use = i_wr_commit;
        (* keep_hierarchy = "yes", dont_touch = "true" *)
        VLSIT_CELL_INV u_inv_enc_use (.I(w_enc_use), .ZN(w_enc_use_n));
        always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_enc_use
          if (!i_rst_n) begin
            reg_enc_use   <= 1'b0;
            reg_enc_use_n <= 1'b1;
          end else begin
            reg_enc_use   <= w_enc_use;
            reg_enc_use_n <= w_enc_use_n;
          end
        end
        assign w_emm = (reg_enc_use & (|reg_emm)) | ~(reg_enc_use ^ reg_enc_use_n);
      end else begin : g_nodup
        assign w_emm = 1'b0;
      end
    end else begin : g_noenc
      assign w_wd_word = w_wd_pre;
      assign w_emm     = 1'b0;
    end
  endgenerate

  // ============================================================================
  // Macro write strobe groups
  // ============================================================================
  generate
    if (PARA_MGW == 1) begin : g_stb_one
      // no strobe on the macro: a whole-word write; a beat without any strobe bit writes nothing
      assign w_stb    = 1'b1;
      assign w_wen_ok = i_rmw_wr_now | i_wr_any;
    end else begin : g_stb_grp
      always_comb begin : p_com_stb
        w_stb = '0;
        for (int g = 0; g < PARA_MGW; g++) begin
          w_stb[g] = |i_wr_wstrb[g*LPARA_GB+:LPARA_GB];   // groups without a strobe bit stay as they are (an untouched bad word is not rewritten)
        end
      end
      assign w_wen_ok = 1'b1;
    end
  endgenerate

  // ============================================================================
  // Per-bank SRAM fan-out
  // ============================================================================
  always_comb begin : p_com_bank
    w_wr_sel     = {PARA_NUM_BANKS{1'b0}};
    o_sram_we    = {PARA_NUM_BANKS{1'b0}};
    o_sram_oe    = {PARA_NUM_BANKS{1'b0}};
    o_sram_wdata = '0;
    o_sram_wstrb = '0;
    o_sram_addr  = '0;
    for (int k = 0; k < PARA_NUM_BANKS; k++) begin
      w_wr_sel[k]     = (i_wr_commit | i_rmw_start) & (i_bank_sel_wr == LPARA_BANK_WD'(k));
      // i_wr_err (misaligned / oversize burst) blocks the SRAM write only: the
      // beat still pops AW/W and the BRESP is still posted as SLVERR.
      o_sram_we[k]    = i_wr_commit & (i_bank_sel_wr == LPARA_BANK_WD'(k)) & ~i_wr_err & w_wen_ok & ~w_wr_skip;
      o_sram_oe[k]    = (i_rd_issue & (i_bank_sel_rd == LPARA_BANK_WD'(k))) |
                        (i_rmw_start & (i_bank_sel_wr == LPARA_BANK_WD'(k)));
      o_sram_wdata[k] = w_wd_word;
      o_sram_wstrb[k] = w_stb;
      o_sram_addr[k]  = w_wr_sel[k] ? i_wr_addr : i_rd_addr;
    end
  end

  // An RMW that read an uncorrectable word must not write back: the write-back would turn the bad
  // word into a valid code word (silent corruption). The word stays bad, a later read reports it, and
  // the burst gets SLVERR through o_rmw_ue.
  generate
    if (PARA_ECC_EN != 0 && PARA_RMW_FAST == 0) begin : g_skip
      always_ff @(posedge i_clk) begin : p_ff_rmw_bad
        if (i_ph_rd) begin
          reg_rmw_bad <= w_rmw_ue_rel;
        end
      end
      assign w_wr_skip = i_rmw_wr_now & reg_rmw_bad;
    end else begin : g_noskip
      assign reg_rmw_bad = 1'b0;
      assign w_wr_skip   = 1'b0;
    end
  endgenerate

  // ============================================================================
  // Read return pipeline: SRAM data of a read issued in cycle t is valid in cycle t+1
  // ============================================================================
  always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_rd_pending
    if (!i_rst_n) begin
      reg_rd_pending <= 1'b0;
    end else begin
      reg_rd_pending <= i_rd_issue;
    end
  end

  always_ff @(posedge i_clk) begin : p_ff_ret_meta
    if (i_rd_issue) begin
      reg_ret_id   <= i_rd_id;
      reg_ret_last <= i_rd_last;
      reg_ret_err  <= i_rd_err;
    end
    if (i_rd_issue | i_rmw_start) begin
      reg_ret_bank <= i_rmw_start ? i_bank_sel_wr : i_bank_sel_rd;
      reg_ret_achk <= w_ret_achk_n;
    end
  end

  // ============================================================================
  // Check of the state that only this module holds (safety level >= 1)
  // ============================================================================
  generate
    if (PARA_SAFE != 0) begin : g_safe
      logic                    reg_tag_par;
      logic                    reg_bank_par_w;
      logic                    reg_bank_par_r;
      logic                    reg_bank_rmw;
      logic                    reg_ret_perr;
      logic                    w_tag_mm;
      logic                    w_bank_mm;
      logic                    w_rmw_mm;
      // parity is taken from the sources, in front of the bank multiplexer (the select is late)
      always_ff @(posedge i_clk) begin : p_ff_ret_par
        if (i_rd_issue) begin
          reg_tag_par <= ^{i_rd_id, i_rd_last, i_rd_err};
        end
        if (i_rd_issue | i_rmw_start) begin
          reg_bank_par_w <= ^i_bank_sel_wr;
          reg_bank_par_r <= ^i_bank_sel_rd;
          reg_bank_rmw   <= i_rmw_start;
        end
      end
      assign w_tag_mm  = reg_rd_pending & (^{reg_ret_id, reg_ret_last, reg_ret_err, reg_tag_par});
      assign w_bank_mm = (reg_rd_pending | i_ph_rd) & ((^reg_ret_bank) ^ (reg_bank_rmw ? reg_bank_par_w : reg_bank_par_r));

      // complementary copies of the merge register and of the uncorrectable flag; explicit INV cells so
      // that synthesis cannot fold the copy back into the main flop
      if (PARA_RMW_FAST == 0) begin : g_rmw_copy
        logic [PARA_DATA_WD-1:0] w_merged_n;
        logic [PARA_DATA_WD-1:0] reg_m_n;
        logic                    w_ue_rel_n;
        logic                    reg_rmw_bad_n;
        for (genvar i = 0; i < PARA_DATA_WD; i++) begin : g_inv_m
          (* keep_hierarchy = "yes", dont_touch = "true" *)
          VLSIT_CELL_INV u_inv_m (.I(w_merged[i]), .ZN(w_merged_n[i]));
        end
        (* keep_hierarchy = "yes", dont_touch = "true" *)
        VLSIT_CELL_INV u_inv_bad (.I(w_rmw_ue_rel), .ZN(w_ue_rel_n));
        always_ff @(posedge i_clk) begin : p_ff_copy
          if (i_ph_rd) begin
            reg_m_n       <= w_merged_n;
            reg_rmw_bad_n <= w_ue_rel_n;
          end
        end
        // reg_rmw_bad exists only with ECC; without it the pair is not compared
        assign w_rmw_mm = i_rmw_wr_now & ((|(~(reg_m ^ reg_m_n))) |
                                          ((PARA_ECC_EN != 0) & ~(reg_rmw_bad ^ reg_rmw_bad_n)));
      end else begin : g_no_rmw_copy
        assign w_rmw_mm = 1'b0;
      end

      always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_ret_perr
        if (!i_rst_n) begin
          reg_ret_perr <= 1'b0;
        end else begin
          reg_ret_perr <= w_tag_mm | w_bank_mm | w_rmw_mm;
        end
      end
      assign o_ret_perr = reg_ret_perr;
    end else begin : g_nosafe
      assign o_ret_perr = 1'b0;
    end
  endgenerate

  // ============================================================================
  // R-FIFO beat-credit counter
  // ============================================================================
  // UNIT = ONE R BEAT (one R-FIFO entry). This is a buffer-space counter, not the
  // AXI "outstanding transactions" count (see REVIEW.md of AXI_SRAM_3RD, section 4).
  // RMW reads do not use the R FIFO and take no credit.
  // Invariant: reg_rbeat_cred + R-FIFO occupancy + o_rd_pending == 2**PARA_R_PTR_WD
  always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_cred
    if (!i_rst_n) begin
      reg_rbeat_cred <= LPARA_CRED_INIT;
    end else begin
      case ({i_rd_issue, i_rfifo_pop})
        2'b10:   reg_rbeat_cred <= reg_rbeat_cred - 1'b1;
        2'b01:   reg_rbeat_cred <= reg_rbeat_cred + 1'b1;
        default: reg_rbeat_cred <= reg_rbeat_cred;
      endcase
    end
  end

  assign o_cred         = reg_rbeat_cred;
  assign o_dup_err      = w_dmm | w_emm;
  assign o_rd_credit_ok = (reg_rbeat_cred != {(PARA_R_PTR_WD + 1){1'b0}});

  // ============================================================================
  // ECC event pulses (registered, one cycle after the word was decoded)
  // ============================================================================
  always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_ecc_evt
    if (!i_rst_n) begin
      o_ecc_ce <= 1'b0;
      o_ecc_ue <= 1'b0;
    end else begin
      o_ecc_ce <= (reg_rd_pending | i_ph_rd) & w_ev_sbe;
      o_ecc_ue <= (reg_rd_pending | i_ph_rd) & w_ev_ue;
    end
  end

endmodule : m_vlsi_sram_ctrl
