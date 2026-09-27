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
  // Total addressable BYTES (byte-address wraps at this boundary) — kept as
  // a byte count, not a word count, so PARA_SRAM_DEPTH=1024 still means the
  // same "byte address wraps every 1024 bytes" as before this model gained
  // WSTRB/word-indexed addressing. Several existing directed tests rely on
  // this exact wraparound boundary (confirmed by running them: dividing the
  // raw byte address by PARA_STRB_WD without also shrinking the word count
  // pushed the wraparound out to 4x its old size and broke them).
  parameter PARA_SRAM_DEPTH = 1024,
  localparam PARA_STRB_WD  = PARA_DATA_WD / 8,
  localparam PARA_WORD_DEPTH = PARA_SRAM_DEPTH / PARA_STRB_WD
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
  // Per-byte write enable. i_addr is a byte address; only the byte lanes
  // selected by i_wstrb within the addressed word are updated, so narrow
  // (sub-word) writes don't clobber neighboring bytes.
  input  logic [PARA_STRB_WD-1:0]  i_wstrb,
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
  // Memory array (2D packed), indexed by WORD (i_addr / PARA_STRB_WD), so the
  // model behaves as a real byte-addressable memory built from PARA_DATA_WD
  // wide words — required for narrow transfers/WSTRB to mean anything.
  logic [PARA_WORD_DEPTH-1:0][PARA_DATA_WD-1:0]  mem;
  int unsigned                                   addr_idx;

  // ============================================================================
  // Address Indexing
  // Use modulo so non-power-of-two SRAM depths are handled correctly.
  // ============================================================================
  always_comb begin
    addr_idx = (i_addr / PARA_STRB_WD) % PARA_WORD_DEPTH;
  end

  // ============================================================================
  // Single-Port SRAM Model (Sequential)
  // - Reset clears memory and output.
  // - Write is synchronous, masked per byte lane by i_wstrb.
  // - Read is synchronous.
  // - If read and write happen together at same address, model write-first
  //   (read-back reflects the bytes just written; untouched lanes keep the
  //   word's prior value).
  // ============================================================================
  always_ff @(posedge i_clk, negedge i_rst_n) begin
    if (!i_rst_n) begin
      mem <= '0;
      o_rdata <= '0;
    end else begin
      if (i_we) begin
        for (int b = 0; b < PARA_STRB_WD; b++) begin
          if (i_wstrb[b]) mem[addr_idx][b*8+:8] <= i_wdata[b*8+:8];
        end
      end

      if (i_oe) begin
        if (i_we) begin
          for (int b = 0; b < PARA_STRB_WD; b++) begin
            o_rdata[b*8+:8] <= i_wstrb[b] ? i_wdata[b*8+:8] : mem[addr_idx][b*8+:8];
          end
        end else begin
          o_rdata <= mem[addr_idx];
        end
      end else begin
        o_rdata <= '0;
      end
    end
  end

endmodule: m_vlsi_sram_sp
