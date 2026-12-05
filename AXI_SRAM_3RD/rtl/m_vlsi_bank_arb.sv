`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_bank_arb
//Function: Request generation, address-to-bank hash and grant/issue decision.
//Change vs AXI_SRAM_2ND:
//  - the requests come from the head of the beat generators (m_vlsi_axbeat)
//    instead of the head of the AW/AR beat FIFOs;
//  - o_req_read no longer waits for the previous read to drain (reg_rd_pending
//    gate, the 0.5 beat/cycle read limit); it waits for an R-FIFO credit
//    (i_rd_credit_ok) that m_vlsi_sram_fanout counts, so a read can issue
//    every cycle while the R FIFO has room for it;
//  - FIFO push/pop strobes are derived in the top from o_wr_issue/o_rd_issue.
//--------------------------------------

module m_vlsi_bank_arb #(
    parameter PARA_ADDR_WD  = 32,
    parameter PARA_DATA_WD  = 32,
    // Number of parallel SRAM banks. Must be a power of 2.
    parameter PARA_NUM_BANKS = 1,
    localparam LPARA_BANK_WD = (PARA_NUM_BANKS <= 1) ? 1 : $clog2(PARA_NUM_BANKS),
    localparam LPARA_BYTE_LSB = $clog2(PARA_DATA_WD / 8)
) (
    // ============================================================================
    // Head beats of the AW / AR generators
    // ============================================================================
    input logic                    i_wh_valid,
    input logic                    i_wh_last,
    input logic [PARA_ADDR_WD-1:0] i_wh_addr,
    input logic                    i_rh_valid,
    input logic [PARA_ADDR_WD-1:0] i_rh_addr,

    // ============================================================================
    // FIFO status / read credit
    // ============================================================================
    input logic i_wfifo_empty,
    input logic i_bfifo_full,
    input logic i_rd_credit_ok,

    // ============================================================================
    // Arbiter result (m_vlsi_arbiter)
    // ============================================================================
    input logic i_arb_sel,
    input logic i_arb_write_en,

    // ============================================================================
    // Requests to the arbiter, bank select and issue strobes
    // ============================================================================
    output logic o_req_write,
    output logic o_req_read,
    output logic [LPARA_BANK_WD-1:0] o_bank_sel_wr,
    output logic [LPARA_BANK_WD-1:0] o_bank_sel_rd,
    output logic                    o_wr_issue,
    output logic                    o_rd_issue
);

  // ============================================================================
  // Requests
  // ============================================================================
  // A write needs its address beat and its data beat. Stall only when the beat
  // is a burst's last one (it pushes a BRESP) and BFIFO has no room.
  assign o_req_write = i_wh_valid & ~i_wfifo_empty & (~i_wh_last | ~i_bfifo_full);
  assign o_req_read  = i_rh_valid & i_rd_credit_ok;

  // ============================================================================
  // Bank hash / grant
  // ============================================================================
  // Bank select = index bits above the byte offset XOR the top address bits.
  //
  // PARA_NUM_BANKS = 1 keeps its own branch with the select forced to 0
  // (i_wh_addr / i_rh_addr are then unused).
  // Root cause of the failure that 2ND's README says "was never root-caused":
  // LPARA_BANK_WD is floored to 1, so with a single bank the hash is still a
  // 1-bit value that can be 1 while only bank 0 exists. Such an access matches
  // no bank (o_sram_we/oe never asserted, a lost write) and the read-data mux
  // i_sram_rdata[1] indexes outside the 1-entry array (X read data). Reproduced
  // by forcing 2ND's multi-bank formula at PARA_NUM_BANKS = 1.
  generate
    if (PARA_NUM_BANKS <= 1) begin : g_single_bank
      assign o_bank_sel_wr = '0;
      assign o_bank_sel_rd = '0;
      assign o_wr_issue    = i_arb_write_en;
      assign o_rd_issue    = i_arb_sel;
    end else begin : g_multi_bank
      logic bank_conflict;

      assign o_bank_sel_wr = i_wh_addr[LPARA_BYTE_LSB+:LPARA_BANK_WD] ^
                             i_wh_addr[PARA_ADDR_WD-1-:LPARA_BANK_WD];
      assign o_bank_sel_rd = i_rh_addr[LPARA_BYTE_LSB+:LPARA_BANK_WD] ^
                             i_rh_addr[PARA_ADDR_WD-1-:LPARA_BANK_WD];
      // Arbitrate only when the write and the read hit the same bank.
      assign bank_conflict = o_req_write & o_req_read & (o_bank_sel_wr == o_bank_sel_rd);
      assign o_wr_issue    = o_req_write & (bank_conflict ? i_arb_write_en : 1'b1);
      assign o_rd_issue    = o_req_read  & (bank_conflict ? i_arb_sel      : 1'b1);
    end
  endgenerate

endmodule : m_vlsi_bank_arb
