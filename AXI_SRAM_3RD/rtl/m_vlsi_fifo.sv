`timescale 1ns/1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_fifo
//Function: Parameterized Synchronous FIFO (first-word-fall-through read)
//Change vs AXI_SRAM_2ND: the payload memory has no reset (SEQ-04).
//  Entries are consumed only while the pointers say they are valid
//  (o_empty = 0), so a reset on 'mem' only costs area: it forced every
//  storage bit into an async-reset flop. wr_ptr/rd_ptr (control) keep their reset.
//  After reset o_data_out is undefined while o_empty = 1; the users of this
//  module (m_vlsi_axi_fifopack) mask it or ignore it until o_empty = 0.
//--------------------------------------

module m_vlsi_fifo #(
  parameter PARA_DATA_WD = 32,
  parameter PARA_DEPTH   = 4      // log2 of the entry count (as in 2ND), minimum 1
) (
  // ============================================================================
  // Global Signals
  // ============================================================================
  input  logic                     i_clk,
  input  logic                     i_rst_n,

  // ============================================================================
  // Write Port
  // ============================================================================
  input  logic [PARA_DATA_WD-1:0]  i_data,
  input  logic                     i_push,

  // ============================================================================
  // Read Port
  // ============================================================================
  input  logic                     i_pop,
  output logic [PARA_DATA_WD-1:0]  o_data_out,

  // ============================================================================
  // Status Flags
  // ============================================================================
  output logic                     o_empty,
  output logic                     o_full
);

  // ============================================================================
  // Parameter Declarations
  // ============================================================================
  localparam LPARA_ADDR_WD    = PARA_DEPTH;
  localparam LPARA_DEPTH_SIZE = 1 << PARA_DEPTH;

  // ============================================================================
  // Signal Declarations
  // ============================================================================
  logic [PARA_DATA_WD-1:0] mem [LPARA_DEPTH_SIZE-1:0];

  logic [LPARA_ADDR_WD:0]   wr_ptr;
  logic [LPARA_ADDR_WD:0]   rd_ptr;

  logic                    push_en;
  logic                    pop_en;

  // ============================================================================
  // Push/Pop Enable Logic (prevent overflow/underflow)
  // ============================================================================
  assign push_en = i_push & ~o_full;
  assign pop_en  = i_pop  & ~o_empty;

  // ============================================================================
  // Pointers (control state: reset)
  // ============================================================================
  always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_ptr
    if (!i_rst_n) begin
      wr_ptr <= {(LPARA_ADDR_WD + 1){1'b0}};
      rd_ptr <= {(LPARA_ADDR_WD + 1){1'b0}};
    end else begin
      if (push_en) begin
        wr_ptr <= wr_ptr + 1'b1;
      end
      if (pop_en) begin
        rd_ptr <= rd_ptr + 1'b1;
      end
    end
  end

  // ============================================================================
  // Memory Write (payload: resetless, valid only between rd_ptr and wr_ptr)
  // ============================================================================
  always_ff @(posedge i_clk) begin : p_ff_mem
    if (push_en) begin
      mem[wr_ptr[LPARA_ADDR_WD-1:0]] <= i_data;
    end
  end

  // ============================================================================
  // Memory Read (Combinational, first-word-fall-through)
  // ============================================================================
  assign o_data_out = mem[rd_ptr[LPARA_ADDR_WD-1:0]];

  // ============================================================================
  // Full / Empty Flags (Combinational)
  // ============================================================================
  assign o_full  = (wr_ptr[LPARA_ADDR_WD] != rd_ptr[LPARA_ADDR_WD]) &
                   (wr_ptr[LPARA_ADDR_WD-1:0] == rd_ptr[LPARA_ADDR_WD-1:0]);

  assign o_empty = (wr_ptr == rd_ptr);

endmodule : m_vlsi_fifo
