`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_sram_fanout
//Function: Per-bank SRAM control/data fan-out, and the one-cycle read
//          pipeline register that remembers which bank a pending read
//          landed on (SRAM read latency is 1 cycle). Split out of
//          m_vlsi_sram_misc.
//Author: Split from m_vlsi_sram_misc
//--------------------------------------

module m_vlsi_sram_fanout #(
    parameter PARA_DATA_WD  = 32,
    parameter PARA_ADDR_WD  = 32,
    parameter PARA_ID_WD    = 4,
    parameter PARA_NUM_BANKS = 1,
    localparam PARA_STRB_WD = PARA_DATA_WD / 8,
    localparam PARA_BANK_WD = (PARA_NUM_BANKS <= 1) ? 1 : $clog2(PARA_NUM_BANKS)
) (
    input logic i_clk,
    input logic i_rst_n,

    // ============================================================================
    // Issue / bank-select inputs (from m_vlsi_bank_arb)
    // ============================================================================
    input logic                    i_w_wr_issue,
    input logic                    i_w_rd_issue,
    input logic [PARA_BANK_WD-1:0] i_bank_sel_wr,
    input logic [PARA_BANK_WD-1:0] i_bank_sel_rd,

    // ============================================================================
    // Unpacked fields (from m_vlsi_axi_fifopack)
    // ============================================================================
    input logic [PARA_ADDR_WD-1:0] i_wr_addr_field,
    input logic [PARA_ADDR_WD-1:0] i_rd_addr_field,
    input logic [PARA_DATA_WD-1:0] i_wr_wdata_field,
    input logic [PARA_STRB_WD-1:0] i_wr_wstrb_field,
    input logic                    i_wr_err_field,
    input logic                    i_rd_last_field,
    input logic                    i_rd_err_field,

    // ============================================================================
    // ARFIFO data (for the ID captured into the read pipeline register)
    // ============================================================================
    input logic [PARA_ADDR_WD+PARA_ID_WD+1:0] i_arfifo_data_out,

    // ============================================================================
    // SRAM Outputs (one set per bank)
    // ============================================================================
    output logic [PARA_NUM_BANKS-1:0][PARA_ADDR_WD-1:0] o_sram_addr,
    output logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0] o_sram_wdata,
    output logic [PARA_NUM_BANKS-1:0][PARA_STRB_WD-1:0] o_sram_wstrb,
    output logic [PARA_NUM_BANKS-1:0]                   o_sram_we,
    output logic [PARA_NUM_BANKS-1:0]                   o_sram_oe,

    // ============================================================================
    // Read pipeline register outputs (consumed by m_vlsi_bank_arb /
    // m_vlsi_axi_fifopack)
    // ============================================================================
    output logic                    o_reg_rd_pending,
    output logic [PARA_ID_WD-1:0]   o_reg_rd_id_d,
    output logic                    o_reg_rd_last_d,
    output logic                    o_reg_rd_err_d,
    output logic [PARA_BANK_WD-1:0] o_reg_rd_bank_d
);

  // ============================================================================
  // Per-Bank SRAM Fan-Out
  // ============================================================================
  always_comb begin
    for (int k = 0; k < PARA_NUM_BANKS; k++) begin
      // i_wr_err_field (latched alignment/oversize error, see m_vlsi_axfsm) blocks
      // the actual SRAM write -- a SLVERR beat still pops AWFIFO/WFIFO and still
      // posts its BRESP=SLVERR normally, it just performs no memory side effect.
      o_sram_we[k]    = i_w_wr_issue & ~i_wr_err_field & (i_bank_sel_wr == PARA_BANK_WD'(k));
      o_sram_oe[k]    = i_w_rd_issue & (i_bank_sel_rd == PARA_BANK_WD'(k));
      o_sram_wdata[k] = i_wr_wdata_field;
      o_sram_wstrb[k] = i_wr_wstrb_field;
      o_sram_addr[k]  = o_sram_we[k] ? i_wr_addr_field :
                         (o_sram_oe[k] ? i_rd_addr_field : {PARA_ADDR_WD{1'b0}});
    end
  end

  always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      o_reg_rd_pending <= 1'b0;
      o_reg_rd_id_d    <= '0;
      o_reg_rd_last_d  <= 1'b0;
      o_reg_rd_err_d   <= 1'b0;
      o_reg_rd_bank_d  <= '0;
    end else begin
      o_reg_rd_pending <= i_w_rd_issue;
      if (i_w_rd_issue) begin
        o_reg_rd_id_d   <= i_arfifo_data_out[PARA_ADDR_WD+PARA_ID_WD-1:PARA_ADDR_WD];
        o_reg_rd_last_d <= i_rd_last_field;
        o_reg_rd_err_d  <= i_rd_err_field;
        o_reg_rd_bank_d <= i_bank_sel_rd;
      end
    end
  end

endmodule : m_vlsi_sram_fanout
