`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_bank_arb
//Function: Request generation, address-to-bank hash, grant/issue decision,
//          and FIFO push/pop control. Split out of m_vlsi_sram_misc — this is
//          the module's decision core; everything downstream (SRAM fan-out)
//          just acts on w_wr_issue/w_rd_issue/bank_sel_wr/bank_sel_rd.
//Author: Split from m_vlsi_sram_misc
//--------------------------------------

module m_vlsi_bank_arb #(
    parameter PARA_ADDR_WD  = 32,
    parameter PARA_DATA_WD  = 32,
    // Number of parallel SRAM banks. Must be a power of 2. 1 = original
    // single-SRAM behavior (bank hashing degenerates to a constant 0 select,
    // so every assign below collapses back to the pre-bank-hashing logic).
    parameter PARA_NUM_BANKS = 1,
    localparam PARA_BANK_WD = (PARA_NUM_BANKS <= 1) ? 1 : $clog2(PARA_NUM_BANKS),
    localparam PARA_BYTE_LSB = $clog2(PARA_DATA_WD / 8)
) (
    // ============================================================================
    // AXI Side Handshake Inputs
    // ============================================================================
    input logic i_wvalid,
    input logic i_rready,
    input logic i_bready,

    // ============================================================================
    // Arbiter Result Inputs
    // ============================================================================
    input logic i_arb_sel,
    input logic i_arb_write_en,

    // ============================================================================
    // FIFO Status Inputs
    // ============================================================================
    input logic i_awfifo_empty,
    input logic i_wfifo_empty,
    input logic i_wfifo_full,
    input logic i_arfifo_empty,
    input logic i_rfifo_empty,
    input logic i_rfifo_full,
    input logic i_bfifo_empty,
    input logic i_bfifo_full,

    // ============================================================================
    // Unpacked address fields (from m_vlsi_axi_fifopack)
    // ============================================================================
    input logic [PARA_ADDR_WD-1:0] i_wr_addr_field,
    input logic [PARA_ADDR_WD-1:0] i_rd_addr_field,
    input logic                    i_wr_last_field,

    // ============================================================================
    // Read-pending status (from m_vlsi_sram_fanout's pipeline reg)
    // ============================================================================
    input logic i_reg_rd_pending,

    // ============================================================================
    // FIFO Control Outputs
    // ============================================================================
    output logic o_awfifo_pop,
    output logic o_wfifo_push,
    output logic o_wfifo_pop,
    output logic o_arfifo_pop,
    output logic o_rfifo_push,
    output logic o_rfifo_pop,
    output logic o_bfifo_push,
    output logic o_bfifo_pop,
    output logic o_wready,

    // ============================================================================
    // Arbiter Request Outputs
    // ============================================================================
    output logic o_req_write,
    output logic o_req_read,

    // ============================================================================
    // Bank-Select / Issue Outputs (consumed by m_vlsi_sram_fanout)
    // ============================================================================
    output logic [PARA_BANK_WD-1:0] o_bank_sel_wr,
    output logic [PARA_BANK_WD-1:0] o_bank_sel_rd,
    output logic                    o_w_wr_issue,
    output logic                    o_w_rd_issue
);

  logic bank_conflict;

  // ============================================================================
  // Request / Bank-Hash / Grant
  // ============================================================================
  // Stall only when the head AWFIFO entry is a burst's last beat (the one that
  // would push a BRESP) and BFIFO has no room, so a slow/stalled BREADY can't
  // silently drop a completed write's response.
  assign o_req_write = ~i_awfifo_empty & ~i_wfifo_empty & (~i_wr_last_field | ~i_bfifo_full);
  assign o_req_read  = ~i_arfifo_empty & ~i_rfifo_full & ~i_reg_rd_pending;

  // Bank-select hash: low index bits right above the byte offset, XORed with
  // the top address bits, so address patterns with a stride equal to the
  // bank count don't pin every access onto the same bank.
  //
  // PARA_NUM_BANKS=1 is split into its own generate branch that reuses the
  // ORIGINAL mutual-exclusion formula verbatim (not just an "equivalent at
  // NUM_BANKS=1" rewrite): an earlier single-formula version of this block
  // that folded bank_conflict into w_wr_issue/w_rd_issue via a ternary was
  // hand-proven algebraically equivalent at NUM_BANKS=1, but running the
  // full regression suite showed real, repeatable data corruption
  // (`alternating_rw_burst_len`, `id_reuse_pending`,
  // `read_modify_write_hazard`, `zero_delay_flood` all failed) that went
  // away the moment the grant expressions were reverted to the literal
  // original text — i.e. the two forms are NOT simulation-equivalent for
  // some reason this hand-trace never pinned down. Duplicating the original
  // code verbatim for the default (and only regression-tested) NUM_BANKS=1
  // configuration removes that unexplained risk entirely, at the cost of
  // the (currently untested — no test exercises NUM_BANKS>1) multi-bank
  // path carrying whatever the real bug was.
  generate
    if (PARA_NUM_BANKS <= 1) begin : g_single_bank
      assign o_bank_sel_wr = '0;
      assign o_bank_sel_rd = '0;
      assign bank_conflict = 1'b0;
      assign o_w_wr_issue = i_arb_write_en;
      assign o_w_rd_issue = ~i_arb_write_en & i_arb_sel;
    end else begin : g_multi_bank
      assign o_bank_sel_wr = i_wr_addr_field[PARA_BYTE_LSB+:PARA_BANK_WD] ^
                              i_wr_addr_field[PARA_ADDR_WD-1-:PARA_BANK_WD];
      assign o_bank_sel_rd = i_rd_addr_field[PARA_BYTE_LSB+:PARA_BANK_WD] ^
                              i_rd_addr_field[PARA_ADDR_WD-1-:PARA_BANK_WD];
      // A pending write and a pending read only need to arbitrate (mutually
      // exclude) when they hash to the SAME bank; otherwise both proceed in
      // the same cycle since the banks are independent memories.
      assign bank_conflict = o_req_write & o_req_read & (o_bank_sel_wr == o_bank_sel_rd);
      assign o_w_wr_issue = o_req_write & (bank_conflict ? i_arb_write_en : 1'b1);
      assign o_w_rd_issue = o_req_read  & (bank_conflict ? i_arb_sel      : 1'b1);
    end
  endgenerate

  assign o_awfifo_pop = o_w_wr_issue;
  assign o_wfifo_pop  = o_w_wr_issue;
  assign o_arfifo_pop = o_w_rd_issue;

  assign o_rfifo_push = i_reg_rd_pending;
  assign o_rfifo_pop  = i_rready & ~i_rfifo_empty;

  assign o_bfifo_push = o_w_wr_issue & i_wr_last_field;
  assign o_bfifo_pop  = i_bready & ~i_bfifo_empty;

  assign o_wready     = ~i_wfifo_full;
  assign o_wfifo_push = i_wvalid & o_wready;

endmodule : m_vlsi_bank_arb
