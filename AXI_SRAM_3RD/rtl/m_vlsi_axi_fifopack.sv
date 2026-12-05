`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_axi_fifopack
//Function: W/R/B FIFO packing and unpacking, AXI R/B channel output unpack.
//          Pure combinational glue.
//Change vs AXI_SRAM_2ND:
//  - the AW/AR packing is gone (there is no AW/AR beat FIFO any more);
//  - R and B entries store the error flag as ONE bit. RRESP/BRESP are only
//    OKAY (2'b00) or SLVERR (2'b10), so the bit is rebuilt as {err, 1'b0};
//  - the R/B payload outputs are forced to 0 while the channel is not valid.
//    The FIFO memory is resetless, so without the mask the master would see
//    X on RDATA/RID/BID after reset until the first entry is written.
//--------------------------------------

module m_vlsi_axi_fifopack #(
    parameter PARA_DATA_WD   = 32,
    parameter PARA_ID_WD     = 4,
    parameter PARA_NUM_BANKS = 1,
    localparam LPARA_STRB_WD  = PARA_DATA_WD / 8,
    localparam LPARA_BANK_WD  = (PARA_NUM_BANKS <= 1) ? 1 : $clog2(PARA_NUM_BANKS)
) (
    // ============================================================================
    // W channel
    // ============================================================================
    input  logic [PARA_DATA_WD-1:0]               i_wdata,
    input  logic [LPARA_STRB_WD-1:0]               i_wstrb,
    input  logic [PARA_DATA_WD+LPARA_STRB_WD-1:0]  i_wfifo_data_out,
    output logic [PARA_DATA_WD+LPARA_STRB_WD-1:0]  o_wfifo_data_in,
    output logic [PARA_DATA_WD-1:0]               o_wr_wdata,
    output logic [LPARA_STRB_WD-1:0]               o_wr_wstrb,

    // ============================================================================
    // SRAM read data (one word per bank) + the pipeline fields of the read
    // ============================================================================
    input  logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0] i_sram_rdata,
    input  logic [LPARA_BANK_WD-1:0]                     i_reg_rd_bank_d,
    input  logic [PARA_ID_WD-1:0]                       i_reg_rd_id_d,
    input  logic                                        i_reg_rd_last_d,
    input  logic                                        i_reg_rd_err_d,

    // ============================================================================
    // R FIFO entry {id, err, data, last} and AXI R channel
    // ============================================================================
    input  logic [PARA_DATA_WD+PARA_ID_WD+1:0] i_rfifo_data_out,
    input  logic                               i_rfifo_empty,
    output logic [PARA_DATA_WD+PARA_ID_WD+1:0] o_rfifo_data_in,
    output logic [  PARA_ID_WD-1:0]            o_rid,
    output logic [PARA_DATA_WD-1:0]            o_rdata,
    output logic [             1:0]            o_rresp,
    output logic                               o_rvalid,
    output logic                               o_rlast,

    // ============================================================================
    // B FIFO entry {id, err} and AXI B channel
    // ============================================================================
    input  logic [PARA_ID_WD-1:0]              i_wr_id,
    input  logic                               i_wr_err,
    input  logic [PARA_ID_WD:0]                i_bfifo_data_out,
    input  logic                               i_bfifo_empty,
    output logic [PARA_ID_WD:0]                o_bfifo_data_in,
    output logic [PARA_ID_WD-1:0]              o_bid,
    output logic [             1:0]            o_bresp,
    output logic                               o_bvalid
);

  logic                    w_r_err;
  logic                    w_b_err;
  logic [PARA_ID_WD-1:0]   w_r_id;
  logic [PARA_DATA_WD-1:0] w_r_data;
  logic                    w_r_last;
  logic [PARA_ID_WD-1:0]   w_b_id;

  // ============================================================================
  // W FIFO: {wstrb, wdata}
  // ============================================================================
  assign o_wfifo_data_in = {i_wstrb, i_wdata};
  assign o_wr_wdata      = i_wfifo_data_out[PARA_DATA_WD-1:0];
  assign o_wr_wstrb      = i_wfifo_data_out[PARA_DATA_WD+LPARA_STRB_WD-1:PARA_DATA_WD];

  // ============================================================================
  // R FIFO: {id, err, data, last}
  // ============================================================================
  assign o_rfifo_data_in = {i_reg_rd_id_d, i_reg_rd_err_d, i_sram_rdata[i_reg_rd_bank_d], i_reg_rd_last_d};

  assign w_r_id   = i_rfifo_data_out[PARA_DATA_WD+PARA_ID_WD+1:PARA_DATA_WD+2];
  assign w_r_err  = i_rfifo_data_out[PARA_DATA_WD+1];
  assign w_r_data = i_rfifo_data_out[PARA_DATA_WD:1];
  assign w_r_last = i_rfifo_data_out[0];

  assign o_rvalid = ~i_rfifo_empty;
  assign o_rid    = w_r_id   & {PARA_ID_WD{o_rvalid}};
  assign o_rdata  = w_r_data & {PARA_DATA_WD{o_rvalid}};
  assign o_rresp  = {w_r_err & o_rvalid, 1'b0};
  assign o_rlast  = w_r_last & o_rvalid;

  // ============================================================================
  // B FIFO: {id, err}
  // ============================================================================
  assign o_bfifo_data_in = {i_wr_id, i_wr_err};

  assign w_b_id  = i_bfifo_data_out[PARA_ID_WD:1];
  assign w_b_err = i_bfifo_data_out[0];

  assign o_bvalid = ~i_bfifo_empty;
  assign o_bid    = w_b_id & {PARA_ID_WD{o_bvalid}};
  assign o_bresp  = {w_b_err & o_bvalid, 1'b0};

endmodule : m_vlsi_axi_fifopack
