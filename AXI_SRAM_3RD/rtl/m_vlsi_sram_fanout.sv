`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_sram_fanout
//Function: Per-bank SRAM control/data fan-out, the read pipeline register
//          (SRAM read latency is 1 cycle) and the R-FIFO credit counter.
//Change vs AXI_SRAM_2ND:
//  - the read pipeline no longer blocks the next read: reg_rbeat_cred counts the
//    free R-FIFO slots (initial value = FIFO depth, -1 per read issue, +1 per
//    R beat popped by the master). A read may issue while reg_rbeat_cred != 0, so
//    entries + the beat in flight never exceed the FIFO depth and the R FIFO
//    cannot overflow. Full read rate needs an R FIFO of at least 4 entries.
//  - o_sram_addr no longer forces 0 when idle (the AND gates cost area and
//    toggle power): it follows the write address while a write issues on that
//    bank and the read address otherwise. It is a don't-care while we = oe = 0.
//  - read pipeline payload registers are resetless (SEQ-04): they are read only
//    while o_reg_rd_pending = 1.
//--------------------------------------

module m_vlsi_sram_fanout #(
    parameter PARA_DATA_WD   = 32,
    parameter PARA_ADDR_WD   = 32,
    parameter PARA_ID_WD     = 4,
    parameter PARA_NUM_BANKS = 1,
    // log2 of the R FIFO depth (number of read credits = 2**PARA_R_PTR_WD)
    parameter PARA_R_PTR_WD  = 3,
    localparam LPARA_STRB_WD  = PARA_DATA_WD / 8,
    localparam LPARA_BANK_WD  = (PARA_NUM_BANKS <= 1) ? 1 : $clog2(PARA_NUM_BANKS)
) (
    input logic i_clk,
    input logic i_rst_n,

    // ============================================================================
    // Issue / bank-select inputs (from m_vlsi_bank_arb)
    // ============================================================================
    input logic                    i_wr_issue,
    input logic                    i_rd_issue,
    input logic [LPARA_BANK_WD-1:0] i_bank_sel_wr,
    input logic [LPARA_BANK_WD-1:0] i_bank_sel_rd,

    // ============================================================================
    // Head beat fields
    // ============================================================================
    input logic [PARA_ADDR_WD-1:0] i_wr_addr,
    input logic                    i_wr_err,
    input logic [PARA_DATA_WD-1:0] i_wr_wdata,
    input logic [LPARA_STRB_WD-1:0] i_wr_wstrb,
    input logic [PARA_ADDR_WD-1:0] i_rd_addr,
    input logic [PARA_ID_WD-1:0]   i_rd_id,
    input logic                    i_rd_last,
    input logic                    i_rd_err,

    // ============================================================================
    // R beat popped by the master (credit return)
    // ============================================================================
    input logic i_rfifo_pop,

    // ============================================================================
    // SRAM Outputs (one set per bank)
    // ============================================================================
    output logic [PARA_NUM_BANKS-1:0][PARA_ADDR_WD-1:0] o_sram_addr,
    output logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0] o_sram_wdata,
    output logic [PARA_NUM_BANKS-1:0][LPARA_STRB_WD-1:0] o_sram_wstrb,
    output logic [PARA_NUM_BANKS-1:0]                   o_sram_we,
    output logic [PARA_NUM_BANKS-1:0]                   o_sram_oe,

    // ============================================================================
    // Read pipeline register / credit outputs
    // ============================================================================
    output logic                    o_rd_credit_ok,
    output logic                    o_reg_rd_pending,
    output logic [PARA_ID_WD-1:0]   o_reg_rd_id_d,
    output logic                    o_reg_rd_last_d,
    output logic                    o_reg_rd_err_d,
    output logic [LPARA_BANK_WD-1:0] o_reg_rd_bank_d
);

  localparam [PARA_R_PTR_WD:0] LPARA_CRED_INIT = {1'b1, {PARA_R_PTR_WD{1'b0}}};

  logic [PARA_R_PTR_WD:0] reg_rbeat_cred;
  logic [PARA_NUM_BANKS-1:0] w_wr_sel;

  // ============================================================================
  // Per-Bank SRAM Fan-Out
  // ============================================================================
  always_comb begin : p_com_bank
    w_wr_sel     = {PARA_NUM_BANKS{1'b0}};
    o_sram_we    = {PARA_NUM_BANKS{1'b0}};
    o_sram_oe    = {PARA_NUM_BANKS{1'b0}};
    o_sram_wdata = '0;
    o_sram_wstrb = '0;
    o_sram_addr  = '0;
    for (int k = 0; k < PARA_NUM_BANKS; k++) begin
      w_wr_sel[k]     = i_wr_issue & (i_bank_sel_wr == LPARA_BANK_WD'(k));
      // i_wr_err (misaligned / oversize burst) blocks the SRAM write only: the
      // beat still pops AW/W and the BRESP is still posted as SLVERR.
      o_sram_we[k]    = w_wr_sel[k] & ~i_wr_err;
      o_sram_oe[k]    = i_rd_issue & (i_bank_sel_rd == LPARA_BANK_WD'(k));
      o_sram_wdata[k] = i_wr_wdata;
      o_sram_wstrb[k] = i_wr_wstrb;
      o_sram_addr[k]  = w_wr_sel[k] ? i_wr_addr : i_rd_addr;
    end
  end

  // ============================================================================
  // Read pipeline: SRAM data of a read issued in cycle t is valid in cycle t+1
  // ============================================================================
  always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_rd_pending
    if (!i_rst_n) begin
      o_reg_rd_pending <= 1'b0;
    end else begin
      o_reg_rd_pending <= i_rd_issue;
    end
  end

  always_ff @(posedge i_clk) begin : p_ff_rd_meta
    if (i_rd_issue) begin
      o_reg_rd_id_d   <= i_rd_id;
      o_reg_rd_last_d <= i_rd_last;
      o_reg_rd_err_d  <= i_rd_err;
      o_reg_rd_bank_d <= i_bank_sel_rd;
    end
  end

  // ============================================================================
  // R-FIFO beat-credit counter
  // ============================================================================
  // UNIT = ONE R BEAT (one R-FIFO entry). This is a buffer-space counter, not
  // the AXI "outstanding transactions" count: the resource it protects (R-FIFO
  // entries) is consumed one entry per beat, so the exact, overflow-free unit
  // is the beat. A per-transaction count would have to reserve the whole burst
  // (up to 2**PARA_LEN_WD beats) before the first beat issues. The number of
  // outstanding AR transactions is therefore not a fixed limit: it follows from
  // the burst length (see README, "Outstanding transactions").
  // Invariant (checked by the testbench, CHECK_CRED):
  //   reg_rbeat_cred + R-FIFO occupancy + o_reg_rd_pending == 2**PARA_R_PTR_WD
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

  assign o_rd_credit_ok = (reg_rbeat_cred != {(PARA_R_PTR_WD + 1){1'b0}});

endmodule : m_vlsi_sram_fanout
