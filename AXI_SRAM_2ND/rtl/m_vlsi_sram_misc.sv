`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_sram_misc
//Function: Centralized control/datapath glue logic for AXI4-SRAM top.
//          Structural wrapper only — the original monolithic body was split
//          into three sub-modules for maintainability (m_vlsi_axi_fifopack,
//          m_vlsi_bank_arb, m_vlsi_sram_fanout). This module's own port list
//          is unchanged so m_vlsi_axi4_sram.sv's instantiation needs no edit.
//Author: Refactor from m_vlsi_axi4_sram; split into sub-modules
//--------------------------------------

module m_vlsi_sram_misc #(
    parameter PARA_DATA_WD  = 32,
    parameter PARA_ADDR_WD  = 32,
    parameter PARA_ID_WD    = 4,
    // Number of parallel SRAM banks. Must be a power of 2. 1 = original
    // single-SRAM behavior (bank hashing degenerates to a constant 0 select,
    // so every assign below collapses back to the pre-bank-hashing logic).
    parameter PARA_NUM_BANKS = 1,
    // Declared here (not as a body localparam) so it's visible to the port
    // list below, which needs it for i_wfifo_data_out/o_sram_wstrb widths.
    localparam PARA_STRB_WD = PARA_DATA_WD / 8,
    localparam PARA_BANK_WD = (PARA_NUM_BANKS <= 1) ? 1 : $clog2(PARA_NUM_BANKS)
) (
    // ============================================================================
    // Global Signals
    // ============================================================================
    input logic i_clk,
    input logic i_rst_n,

    // ============================================================================
    // AXI Side Handshake Inputs
    // ============================================================================
    input logic i_wvalid,
    input logic i_rready,
    input logic i_bready,

    // ============================================================================
    // AXFSM Outputs (for AW/AR FIFO input packing)
    // ============================================================================
    input logic [PARA_ADDR_WD-1:0] i_axaddr_wr,
    input logic [  PARA_ID_WD-1:0] i_id_wr,
    input logic                    i_awlast_wr,
    input logic                    i_err_wr,
    input logic [PARA_ADDR_WD-1:0] i_axaddr_rd,
    input logic [  PARA_ID_WD-1:0] i_id_rd,
    input logic                    i_arlast,
    input logic                    i_err_rd,

    // ============================================================================
    // Arbiter Result Inputs
    // ============================================================================
    input logic i_arb_sel,
    input logic i_arb_write_en,

    // ============================================================================
    // FIFO Status/Data Inputs
    // ============================================================================
    input logic [  PARA_ADDR_WD+PARA_ID_WD+1:0] i_awfifo_data_out,
    input logic                                  i_awfifo_empty,
    input logic [ PARA_DATA_WD+PARA_STRB_WD-1:0] i_wfifo_data_out,
    input logic                                  i_wfifo_empty,
    input logic                                  i_wfifo_full,
    input logic [  PARA_ADDR_WD+PARA_ID_WD+1:0] i_arfifo_data_out,
    input logic                                  i_arfifo_empty,
    input logic [  PARA_DATA_WD+PARA_ID_WD+2:0] i_rfifo_data_out,
    input logic                                  i_rfifo_empty,
    input logic                                  i_rfifo_full,
    input logic [               PARA_ID_WD+1:0] i_bfifo_data_out,
    input logic                                  i_bfifo_empty,
    input logic                                  i_bfifo_full,

    // ============================================================================
    // SRAM Read Data Input (one word per bank)
    // ============================================================================
    input logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0] i_sram_rdata,

    // ============================================================================
    // FIFO Control/Data Outputs
    // ============================================================================
    output logic [PARA_ADDR_WD+PARA_ID_WD+1:0]    o_awfifo_data_in,
    output logic                                   o_awfifo_pop,
    output logic                                   o_wfifo_push,
    output logic                                   o_wfifo_pop,
    output logic [PARA_ADDR_WD+PARA_ID_WD+1:0]    o_arfifo_data_in,
    output logic                                   o_arfifo_pop,
    output logic [PARA_DATA_WD+PARA_ID_WD+2:0]    o_rfifo_data_in,
    output logic                                   o_rfifo_push,
    output logic                                   o_rfifo_pop,
    output logic [PARA_ID_WD+1:0]                  o_bfifo_data_in,
    output logic                                   o_bfifo_push,
    output logic                                   o_bfifo_pop,

    // ============================================================================
    // Arbiter Request Outputs
    // ============================================================================
    output logic o_req_write,
    output logic o_req_read,

    // ============================================================================
    // AXI Outputs
    // ============================================================================
    output logic [  PARA_ID_WD-1:0] o_rid,
    output logic [PARA_DATA_WD-1:0] o_rdata,
    output logic [             1:0] o_rresp,
    output logic                    o_rvalid,
    output logic                    o_rlast,
    output logic [  PARA_ID_WD-1:0] o_bid,
    output logic [             1:0] o_bresp,
    output logic                    o_bvalid,
    output logic                    o_wready,

    // ============================================================================
    // SRAM Outputs (one set per bank)
    // ============================================================================
    output logic [PARA_NUM_BANKS-1:0][PARA_ADDR_WD-1:0] o_sram_addr,
    output logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0] o_sram_wdata,
    output logic [PARA_NUM_BANKS-1:0][PARA_STRB_WD-1:0] o_sram_wstrb,
    output logic [PARA_NUM_BANKS-1:0]                   o_sram_we,
    output logic [PARA_NUM_BANKS-1:0]                   o_sram_oe
);

  // ============================================================================
  // Inter-submodule wiring
  // ============================================================================
  logic [PARA_ADDR_WD-1:0] w_wr_addr_field;
  logic [PARA_ADDR_WD-1:0] w_rd_addr_field;
  logic [PARA_DATA_WD-1:0] w_wr_wdata_field;
  logic [PARA_STRB_WD-1:0] w_wr_wstrb_field;
  logic                    w_wr_last_field;
  logic                    w_wr_err_field;
  logic                    w_rd_last_field;
  logic                    w_rd_err_field;

  logic [PARA_BANK_WD-1:0] w_bank_sel_wr;
  logic [PARA_BANK_WD-1:0] w_bank_sel_rd;
  logic                    w_wr_issue;
  logic                    w_rd_issue;

  logic                    w_reg_rd_pending;
  logic [PARA_ID_WD-1:0]   w_reg_rd_id_d;
  logic                    w_reg_rd_last_d;
  logic                    w_reg_rd_err_d;
  logic [PARA_BANK_WD-1:0] w_reg_rd_bank_d;

  m_vlsi_axi_fifopack #(
      .PARA_DATA_WD  (PARA_DATA_WD),
      .PARA_ADDR_WD  (PARA_ADDR_WD),
      .PARA_ID_WD    (PARA_ID_WD),
      .PARA_NUM_BANKS(PARA_NUM_BANKS)
  ) u_fifopack (
      .i_axaddr_wr     (i_axaddr_wr),
      .i_id_wr         (i_id_wr),
      .i_awlast_wr     (i_awlast_wr),
      .i_err_wr        (i_err_wr),
      .i_axaddr_rd     (i_axaddr_rd),
      .i_id_rd         (i_id_rd),
      .i_arlast        (i_arlast),
      .i_err_rd        (i_err_rd),
      .i_awfifo_data_out(i_awfifo_data_out),
      .i_wfifo_data_out(i_wfifo_data_out),
      .i_arfifo_data_out(i_arfifo_data_out),
      .i_rfifo_data_out(i_rfifo_data_out),
      .i_rfifo_empty   (i_rfifo_empty),
      .i_bfifo_data_out(i_bfifo_data_out),
      .i_bfifo_empty   (i_bfifo_empty),
      .i_sram_rdata    (i_sram_rdata),
      .i_reg_rd_bank_d (w_reg_rd_bank_d),
      .i_reg_rd_id_d   (w_reg_rd_id_d),
      .i_reg_rd_last_d (w_reg_rd_last_d),
      .i_reg_rd_err_d  (w_reg_rd_err_d),
      .o_awfifo_data_in(o_awfifo_data_in),
      .o_arfifo_data_in(o_arfifo_data_in),
      .o_rfifo_data_in (o_rfifo_data_in),
      .o_bfifo_data_in (o_bfifo_data_in),
      .o_wr_addr_field (w_wr_addr_field),
      .o_rd_addr_field (w_rd_addr_field),
      .o_wr_wdata_field(w_wr_wdata_field),
      .o_wr_wstrb_field(w_wr_wstrb_field),
      .o_wr_last_field (w_wr_last_field),
      .o_wr_err_field  (w_wr_err_field),
      .o_rd_last_field (w_rd_last_field),
      .o_rd_err_field  (w_rd_err_field),
      .o_rid           (o_rid),
      .o_rdata         (o_rdata),
      .o_rresp         (o_rresp),
      .o_rvalid        (o_rvalid),
      .o_rlast         (o_rlast),
      .o_bid           (o_bid),
      .o_bresp         (o_bresp),
      .o_bvalid        (o_bvalid)
  );

  m_vlsi_bank_arb #(
      .PARA_ADDR_WD  (PARA_ADDR_WD),
      .PARA_DATA_WD  (PARA_DATA_WD),
      .PARA_NUM_BANKS(PARA_NUM_BANKS)
  ) u_bank_arb (
      .i_wvalid       (i_wvalid),
      .i_rready       (i_rready),
      .i_bready       (i_bready),
      .i_arb_sel      (i_arb_sel),
      .i_arb_write_en (i_arb_write_en),
      .i_awfifo_empty (i_awfifo_empty),
      .i_wfifo_empty  (i_wfifo_empty),
      .i_wfifo_full   (i_wfifo_full),
      .i_arfifo_empty (i_arfifo_empty),
      .i_rfifo_empty  (i_rfifo_empty),
      .i_rfifo_full   (i_rfifo_full),
      .i_bfifo_empty  (i_bfifo_empty),
      .i_bfifo_full   (i_bfifo_full),
      .i_wr_addr_field(w_wr_addr_field),
      .i_rd_addr_field(w_rd_addr_field),
      .i_wr_last_field(w_wr_last_field),
      .i_reg_rd_pending(w_reg_rd_pending),
      .o_awfifo_pop   (o_awfifo_pop),
      .o_wfifo_push   (o_wfifo_push),
      .o_wfifo_pop    (o_wfifo_pop),
      .o_arfifo_pop   (o_arfifo_pop),
      .o_rfifo_push   (o_rfifo_push),
      .o_rfifo_pop    (o_rfifo_pop),
      .o_bfifo_push   (o_bfifo_push),
      .o_bfifo_pop    (o_bfifo_pop),
      .o_wready       (o_wready),
      .o_req_write    (o_req_write),
      .o_req_read     (o_req_read),
      .o_bank_sel_wr  (w_bank_sel_wr),
      .o_bank_sel_rd  (w_bank_sel_rd),
      .o_w_wr_issue   (w_wr_issue),
      .o_w_rd_issue   (w_rd_issue)
  );

  m_vlsi_sram_fanout #(
      .PARA_DATA_WD  (PARA_DATA_WD),
      .PARA_ADDR_WD  (PARA_ADDR_WD),
      .PARA_ID_WD    (PARA_ID_WD),
      .PARA_NUM_BANKS(PARA_NUM_BANKS)
  ) u_sram_fanout (
      .i_clk            (i_clk),
      .i_rst_n          (i_rst_n),
      .i_w_wr_issue     (w_wr_issue),
      .i_w_rd_issue     (w_rd_issue),
      .i_bank_sel_wr    (w_bank_sel_wr),
      .i_bank_sel_rd    (w_bank_sel_rd),
      .i_wr_addr_field  (w_wr_addr_field),
      .i_rd_addr_field  (w_rd_addr_field),
      .i_wr_wdata_field (w_wr_wdata_field),
      .i_wr_wstrb_field (w_wr_wstrb_field),
      .i_wr_err_field   (w_wr_err_field),
      .i_rd_last_field  (w_rd_last_field),
      .i_rd_err_field   (w_rd_err_field),
      .i_arfifo_data_out(i_arfifo_data_out),
      .o_sram_addr      (o_sram_addr),
      .o_sram_wdata     (o_sram_wdata),
      .o_sram_wstrb     (o_sram_wstrb),
      .o_sram_we        (o_sram_we),
      .o_sram_oe        (o_sram_oe),
      .o_reg_rd_pending (w_reg_rd_pending),
      .o_reg_rd_id_d    (w_reg_rd_id_d),
      .o_reg_rd_last_d  (w_reg_rd_last_d),
      .o_reg_rd_err_d   (w_reg_rd_err_d),
      .o_reg_rd_bank_d  (w_reg_rd_bank_d)
  );

endmodule : m_vlsi_sram_misc
