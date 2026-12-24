`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_axi_fifopack
//Function: W/R/B FIFO packing and unpacking, AXI R/B channel output unpack.
//          Pure combinational glue.
//Change vs AXI_SRAM_3RD:
//  - the W FIFO entry carries two flags computed from WSTRB when the beat is pushed:
//    partial (a write strobe pattern that the macro cannot apply by itself, so the
//    beat needs read-modify-write) and any (at least one strobe bit set), so the
//    request logic does not have to evaluate WSTRB behind the FIFO read mux;
//  - the read data comes already decoded (ECC) from m_vlsi_sram_ctrl.
//  Resetless FIFO memory, so the R/B payload outputs are masked with valid.
//--------------------------------------

module m_vlsi_axi_fifopack #(
    parameter PARA_DATA_WD   = 32,
    parameter PARA_ID_WD     = 4,
    // macro strobe groups (1 = no strobe, PARA_DATA_WD/8 = byte strobes, other = ECC groups)
    parameter PARA_MGW       = 4,
    localparam LPARA_STRB_WD  = PARA_DATA_WD / 8,
    // flags are stored only when a macro group can see a partial strobe
    localparam LPARA_WFLAG_WD = (PARA_MGW < LPARA_STRB_WD) ? 2 : 0,
    localparam LPARA_WENT_WD  = PARA_DATA_WD + LPARA_STRB_WD + LPARA_WFLAG_WD
) (
    // W channel
    input  logic [PARA_DATA_WD-1:0]   i_wdata,
    input  logic [LPARA_STRB_WD-1:0]  i_wstrb,
    input  logic [LPARA_WENT_WD-1:0]  i_wfifo_data_out,
    output logic [LPARA_WENT_WD-1:0]  o_wfifo_data_in,
    output logic [PARA_DATA_WD-1:0]   o_wr_wdata,
    output logic [LPARA_STRB_WD-1:0]  o_wr_wstrb,
    output logic                      o_wr_partial,
    output logic                      o_wr_any,

    // R FIFO entry {id, err, data, last} and AXI R channel
    input  logic [PARA_DATA_WD-1:0]   i_rd_data,
    input  logic [PARA_ID_WD-1:0]     i_rd_id,
    input  logic                      i_rd_last,
    input  logic                      i_rd_err,
    input  logic [PARA_DATA_WD+PARA_ID_WD+1:0] i_rfifo_data_out,
    input  logic                      i_rfifo_empty,
    output logic [PARA_DATA_WD+PARA_ID_WD+1:0] o_rfifo_data_in,
    output logic [PARA_ID_WD-1:0]     o_rid,
    output logic [PARA_DATA_WD-1:0]   o_rdata,
    output logic [1:0]                o_rresp,
    output logic                      o_rvalid,
    output logic                      o_rlast,

    // B FIFO entry {id, err} and AXI B channel
    input  logic [PARA_ID_WD-1:0]     i_wr_id,
    input  logic                      i_wr_err,
    input  logic [PARA_ID_WD:0]       i_bfifo_data_out,
    input  logic                      i_bfifo_empty,
    output logic [PARA_ID_WD:0]       o_bfifo_data_in,
    output logic [PARA_ID_WD-1:0]     o_bid,
    output logic [1:0]                o_bresp,
    output logic                      o_bvalid
);

  logic                    w_r_err;
  logic                    w_b_err;
  logic [PARA_ID_WD-1:0]   w_r_id;
  logic [PARA_DATA_WD-1:0] w_r_data;
  logic                    w_r_last;
  logic [PARA_ID_WD-1:0]   w_b_id;

  // ============================================================================
  // W FIFO: {[any, partial,] wstrb, wdata}
  // ============================================================================
  generate
    if (LPARA_WFLAG_WD == 2) begin : g_wflag
      logic w_partial;
      logic w_any;
      always_comb begin : p_com_flag
        w_partial = 1'b0;
        w_any     = |i_wstrb;
        for (int g = 0; g < PARA_MGW; g++) begin
          if ((|i_wstrb[g*(LPARA_STRB_WD/PARA_MGW)+:(LPARA_STRB_WD/PARA_MGW)]) &
              ~(&i_wstrb[g*(LPARA_STRB_WD/PARA_MGW)+:(LPARA_STRB_WD/PARA_MGW)])) begin
            w_partial = 1'b1;
          end
        end
      end
      assign o_wfifo_data_in = {w_any, w_partial, i_wstrb, i_wdata};
      assign o_wr_partial    = i_wfifo_data_out[PARA_DATA_WD+LPARA_STRB_WD];
      assign o_wr_any        = i_wfifo_data_out[PARA_DATA_WD+LPARA_STRB_WD+1];
    end else begin : g_nowflag
      assign o_wfifo_data_in = {i_wstrb, i_wdata};
      assign o_wr_partial    = 1'b0;
      // no stored flags: every macro group is one byte, so the strobe itself tells whether a byte is written
      assign o_wr_any        = |i_wfifo_data_out[PARA_DATA_WD+LPARA_STRB_WD-1:PARA_DATA_WD];
    end
  endgenerate

  assign o_wr_wdata = i_wfifo_data_out[PARA_DATA_WD-1:0];
  assign o_wr_wstrb = i_wfifo_data_out[PARA_DATA_WD+LPARA_STRB_WD-1:PARA_DATA_WD];

  // ============================================================================
  // R FIFO: {id, err, data, last}
  // ============================================================================
  assign o_rfifo_data_in = {i_rd_id, i_rd_err, i_rd_data, i_rd_last};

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
