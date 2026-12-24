`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_bank_arb
//Function: Request generation, address-to-bank hash, grant and issue decision.
//Change vs AXI_SRAM_3RD: read-modify-write support.
//  - a partial write beat (i_wh_rmw) first gets the port as a READ (rmw_start,
//    nothing is popped), and writes in the RMW write phase (i_rmw_wr_now), which
//    is forced: it wins over a read of the same bank and a new beat is not
//    requested while the RMW is busy;
//  - a normal read is not issued in the cycle of an rmw_start, so the single
//    read-return path (bank mux + ECC decoder) serves one reader per cycle;
//  - o_wr_commit is the cycle in which the head beat of the write channel is
//    consumed (W FIFO pop, AW beat advance, B push, SRAM write).
//--------------------------------------

module m_vlsi_bank_arb #(
    parameter PARA_ADDR_WD  = 32,
    parameter PARA_DATA_WD  = 32,
    // Number of parallel SRAM banks. Must be a power of 2.
    parameter PARA_NUM_BANKS = 1,
    localparam LPARA_BANK_WD = (PARA_NUM_BANKS <= 1) ? 1 : $clog2(PARA_NUM_BANKS),
    localparam LPARA_BYTE_LSB = $clog2(PARA_DATA_WD / 8)
) (
    // Head beats of the AW / AR generators
    input logic                    i_wh_valid,
    input logic                    i_wh_last,
    input logic [PARA_ADDR_WD-1:0] i_wh_addr,
    input logic                    i_wh_rmw,       // head beat is a partial write that needs RMW
    input logic                    i_rh_valid,
    input logic [PARA_ADDR_WD-1:0] i_rh_addr,

    // FIFO status / read credit / RMW state
    input logic i_wfifo_empty,
    input logic i_bfifo_full,
    input logic i_rd_credit_ok,
    input logic i_rmw_busy,
    input logic i_rmw_wr_now,

    // Arbiter result (m_vlsi_arbiter)
    input logic i_arb_sel,
    input logic i_arb_write_en,

    // Requests to the arbiter, bank select and issue strobes
    output logic o_req_write,
    output logic o_req_read,
    output logic [LPARA_BANK_WD-1:0] o_bank_sel_wr,
    output logic [LPARA_BANK_WD-1:0] o_bank_sel_rd,
    output logic                    o_wr_grant,    // new write-channel beat granted (direct write or RMW read)
    output logic                    o_rmw_start,   // RMW read granted
    output logic                    o_wr_commit,   // write channel head consumed this cycle
    output logic                    o_rd_issue
);

  logic w_same_bank;
  logic w_rd_ok;

  // A write needs its address beat and its data beat. Stall only when the beat
  // is a burst's last one (it pushes a BRESP) and BFIFO has no room. The room is
  // checked when the beat is first requested, so a later RMW write phase cannot
  // be refused (only this channel pushes into BFIFO).
  assign o_req_write = i_wh_valid & ~i_wfifo_empty & (~i_wh_last | ~i_bfifo_full) & ~i_rmw_busy;
  // A read of the bank that the forced RMW write uses cannot issue in this cycle, so it does not
  // request: the arbiter would count it as served and the write stream could starve it.
  assign o_req_read  = i_rh_valid & i_rd_credit_ok & ~(i_rmw_wr_now & w_same_bank);

  generate
    if (PARA_NUM_BANKS <= 1) begin : g_single_bank
      assign o_bank_sel_wr = '0;
      assign o_bank_sel_rd = '0;
      assign w_same_bank   = 1'b1;
      assign o_wr_grant    = i_arb_write_en;
      assign w_rd_ok       = i_arb_sel;
    end else begin : g_multi_bank
      logic bank_conflict;

      assign o_bank_sel_wr = i_wh_addr[LPARA_BYTE_LSB+:LPARA_BANK_WD] ^
                             i_wh_addr[PARA_ADDR_WD-1-:LPARA_BANK_WD];
      assign o_bank_sel_rd = i_rh_addr[LPARA_BYTE_LSB+:LPARA_BANK_WD] ^
                             i_rh_addr[PARA_ADDR_WD-1-:LPARA_BANK_WD];
      assign w_same_bank   = (o_bank_sel_wr == o_bank_sel_rd);
      // Arbitrate only when the write and the read hit the same bank.
      assign bank_conflict = o_req_write & o_req_read & w_same_bank;
      assign o_wr_grant    = o_req_write & (bank_conflict ? i_arb_write_en : 1'b1);
      assign w_rd_ok       = o_req_read  & (bank_conflict ? i_arb_sel      : 1'b1);
    end
  endgenerate

  assign o_rmw_start = o_wr_grant & i_wh_rmw;
  assign o_wr_commit = (o_wr_grant & ~i_wh_rmw) | i_rmw_wr_now;
  // The forced RMW write blocks a read of its bank (see o_req_read), an rmw_start blocks every read.
  assign o_rd_issue  = w_rd_ok & ~o_rmw_start;

endmodule : m_vlsi_bank_arb
