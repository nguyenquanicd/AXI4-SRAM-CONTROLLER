`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_axi_fifopack
//Function: AW/AR/W FIFO input packing + field unpack, R/B FIFO input packing,
//          AXI R/B channel output unpack. Split out of m_vlsi_sram_misc —
//          pure combinational glue, no dependency on bank-select/arbitration.
//Author: Split from m_vlsi_sram_misc
//--------------------------------------

module m_vlsi_axi_fifopack #(
    parameter PARA_DATA_WD  = 32,
    parameter PARA_ADDR_WD  = 32,
    parameter PARA_ID_WD    = 4,
    parameter PARA_NUM_BANKS = 1,
    localparam PARA_STRB_WD = PARA_DATA_WD / 8,
    localparam PARA_BANK_WD = (PARA_NUM_BANKS <= 1) ? 1 : $clog2(PARA_NUM_BANKS)
) (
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
    // FIFO Data Outputs (to unpack)
    // ============================================================================
    input logic [  PARA_ADDR_WD+PARA_ID_WD+1:0] i_awfifo_data_out,
    input logic [ PARA_DATA_WD+PARA_STRB_WD-1:0] i_wfifo_data_out,
    input logic [  PARA_ADDR_WD+PARA_ID_WD+1:0] i_arfifo_data_out,
    input logic [  PARA_DATA_WD+PARA_ID_WD+2:0] i_rfifo_data_out,
    input logic                                  i_rfifo_empty,
    input logic [               PARA_ID_WD+1:0] i_bfifo_data_out,
    input logic                                  i_bfifo_empty,

    // ============================================================================
    // SRAM Read Data Input (one word per bank) + selected-bank index
    // ============================================================================
    input logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0] i_sram_rdata,
    input logic [PARA_BANK_WD-1:0]                      i_reg_rd_bank_d,

    // ============================================================================
    // Latched read-response fields (from m_vlsi_sram_fanout's pipeline reg)
    // ============================================================================
    input logic [PARA_ID_WD-1:0] i_reg_rd_id_d,
    input logic                  i_reg_rd_last_d,
    input logic                  i_reg_rd_err_d,

    // ============================================================================
    // FIFO Control/Data Outputs
    // ============================================================================
    output logic [PARA_ADDR_WD+PARA_ID_WD+1:0] o_awfifo_data_in,
    output logic [PARA_ADDR_WD+PARA_ID_WD+1:0] o_arfifo_data_in,
    output logic [PARA_DATA_WD+PARA_ID_WD+2:0] o_rfifo_data_in,
    output logic [PARA_ID_WD+1:0]              o_bfifo_data_in,

    // ============================================================================
    // Unpacked fields (consumed by m_vlsi_bank_arb / m_vlsi_sram_fanout)
    // ============================================================================
    output logic [PARA_ADDR_WD-1:0] o_wr_addr_field,
    output logic [PARA_ADDR_WD-1:0] o_rd_addr_field,
    output logic [PARA_DATA_WD-1:0] o_wr_wdata_field,
    output logic [PARA_STRB_WD-1:0] o_wr_wstrb_field,
    output logic                    o_wr_last_field,
    output logic                    o_wr_err_field,
    output logic                    o_rd_last_field,
    output logic                    o_rd_err_field,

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
    output logic                    o_bvalid
);

  logic [PARA_ID_WD-1:0] wr_id_field;

  // ============================================================================
  // AW/AR FIFO Packing: {last, err, id, addr}
  // ============================================================================
  assign o_awfifo_data_in = {i_awlast_wr, i_err_wr, i_id_wr, i_axaddr_wr};
  assign o_arfifo_data_in = {i_arlast, i_err_rd, i_id_rd, i_axaddr_rd};

  assign o_wr_addr_field = i_awfifo_data_out[PARA_ADDR_WD-1:0];
  assign wr_id_field     = i_awfifo_data_out[PARA_ADDR_WD+PARA_ID_WD-1:PARA_ADDR_WD];
  assign o_wr_err_field  = i_awfifo_data_out[PARA_ADDR_WD+PARA_ID_WD];
  assign o_wr_last_field = i_awfifo_data_out[PARA_ADDR_WD+PARA_ID_WD+1];

  assign o_rd_addr_field = i_arfifo_data_out[PARA_ADDR_WD-1:0];
  assign o_rd_err_field  = i_arfifo_data_out[PARA_ADDR_WD+PARA_ID_WD];
  assign o_rd_last_field = i_arfifo_data_out[PARA_ADDR_WD+PARA_ID_WD+1];

  assign o_wr_wdata_field = i_wfifo_data_out[PARA_DATA_WD-1:0];
  assign o_wr_wstrb_field = i_wfifo_data_out[PARA_DATA_WD+PARA_STRB_WD-1:PARA_DATA_WD];

  // ============================================================================
  // R/B FIFO Packing (BRESP/RRESP become SLVERR when the AXFSM flagged the
  // burst's start address as misaligned/oversized instead of being hardwired
  // to OKAY).
  // ============================================================================
  assign o_rfifo_data_in = {
    i_reg_rd_id_d,
    (i_reg_rd_err_d ? 2'b10 : 2'b00),
    i_sram_rdata[i_reg_rd_bank_d],
    i_reg_rd_last_d
  };

  assign o_bfifo_data_in = {wr_id_field, (o_wr_err_field ? 2'b10 : 2'b00)};

  // ============================================================================
  // AXI R/B Channel Output Unpack
  // ============================================================================
  assign o_rid    = i_rfifo_data_out[PARA_DATA_WD+PARA_ID_WD+2:PARA_DATA_WD+3];
  assign o_rdata  = i_rfifo_data_out[PARA_DATA_WD:1];
  assign o_rresp  = i_rfifo_data_out[PARA_DATA_WD+2:PARA_DATA_WD+1];
  assign o_rlast  = i_rfifo_data_out[0];
  assign o_rvalid = ~i_rfifo_empty;

  assign o_bid    = i_bfifo_data_out[PARA_ID_WD+1:2];
  assign o_bresp  = i_bfifo_data_out[1:0];
  assign o_bvalid = ~i_bfifo_empty;

endmodule : m_vlsi_axi_fifopack
