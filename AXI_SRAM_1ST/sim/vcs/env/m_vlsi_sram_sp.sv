`timescale 1ns/1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_sram_sp
//Function: Single-Port SRAM (behavioral model)
//Author: ltthinh, Thang Luong (superzeldalink)
//Page: VLSI Technology
//--------------------------------------

module m_vlsi_sram_sp #(
  parameter PARA_DATA_WD   = 32,
  parameter PARA_ADDR_WD   = 32,
  parameter PARA_SRAM_DEPTH = 1024
) (
  // ============================================================================
  // Global Signals
  // ============================================================================
  input  logic                     i_clk,
  input  logic                     i_rst_n,

  // ============================================================================
  // Address & Data
  // ============================================================================
  input  logic [PARA_ADDR_WD-1:0]  i_addr,
  input  logic [PARA_DATA_WD-1:0]  i_wdata,
  output logic [PARA_DATA_WD-1:0]  o_rdata,

  // ============================================================================
  // Control
  // ============================================================================
  input  logic                     i_we,
  input  logic                     i_oe
);

  // ============================================================================
  // Signal Declarations
  // ============================================================================
  // Memory array (2D packed)
  logic [PARA_SRAM_DEPTH-1:0][PARA_DATA_WD-1:0]  mem;
  int unsigned                                   addr_idx;

  // ============================================================================
  // Address Indexing
  // Use modulo so non-power-of-two SRAM depths are handled correctly.
  // ============================================================================
  always_comb begin
    addr_idx = i_addr % PARA_SRAM_DEPTH;
  end

  // ============================================================================
  // Single-Port SRAM Model (Sequential)
  // - Reset clears memory and output.
  // - Write is synchronous.
  // - Read is synchronous.
  // - If read and write happen together at same address, model write-first.
  // ============================================================================
  always_ff @(posedge i_clk, negedge i_rst_n) begin
    if (!i_rst_n) begin
      mem <= '0;
      o_rdata <= '0;
    end else begin
      if (i_we)
        mem[addr_idx] <= i_wdata;

      if (i_oe) begin
        if (i_we)
          o_rdata <= i_wdata;
        else
          o_rdata <= mem[addr_idx];
      end else begin
        o_rdata <= '0;
      end
    end
  end

endmodule: m_vlsi_sram_sp
