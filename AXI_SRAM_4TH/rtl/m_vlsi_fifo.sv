`timescale 1ns/1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_fifo
//Function: Parameterized Synchronous FIFO (first-word-fall-through read)
//Change vs AXI_SRAM_2ND: the payload memory has no reset (SEQ-04).
//  Entries are consumed only while the pointers say they are valid
//  (o_empty = 0), so a reset on 'mem' only costs area: it forced every
//  storage bit into an async-reset flop. wr_ptr/rd_ptr (control) keep their reset.
//Change in 4TH (timing): o_empty and o_full are flops (updated from the push/pop of the
//  cycle with a precomputed "one entry left / one space left" compare), so the pointer
//  compare is not in the request/grant path of the bridge. The values are the same as
//  the combinational compare of 3RD.
//  After reset o_data_out is undefined while o_empty = 1; the users of this
//  module (m_vlsi_axi_fifopack) mask it or ignore it until o_empty = 0.
//--------------------------------------

//Safety options (4TH):
//  PARA_PAR_W > 0 : one even-parity bit per PARA_PAR_W data bits is stored with every entry and checked
//                   on the head entry (o_perr). PARA_PAR_W = PARA_DATA_WD: one bit per entry (ASIL-B);
//                   PARA_PAR_W = 8: one bit per byte (ASIL-D).
//  PARA_CTL = 1   : one parity flop per pointer plus a flag-versus-pointer check, registered into o_lerr
//                   (catches a single upset in wr_ptr, rd_ptr, o_empty, o_full; ASIL-B, ignored when PARA_LOCK = 1).
//  PARA_LOCK = 1  : shadow copy of the pointers and flags, o_lerr = the copies differ (ASIL-D).
//                   The shadow flops are marked (* keep *); the back-end must not merge them.
module m_vlsi_fifo #(
  parameter PARA_DATA_WD = 32,
  parameter PARA_DEPTH   = 4,     // log2 of the entry count (as in 2ND), minimum 1
  parameter PARA_PAR_W   = 0,
  parameter PARA_LOCK    = 0,
  parameter PARA_CTL     = 0,     // 1 = pointer parity and flag consistency check (ASIL-B, no shadow copy)
  // data bit that arrives late (end of a deep path): it is kept out of the parity and stored as an inverted
  // copy, so no gate follows it before the flop; -1 = none
  parameter PARA_LATE_BIT = -1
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
  output logic                     o_full,
  output logic [PARA_DEPTH:0]      o_count,   // stored entries
  output logic                     o_perr,    // head entry parity mismatch (0 when PARA_PAR_W = 0)
  output logic                     o_lerr     // pointer/flag shadow mismatch (0 when PARA_LOCK = 0)
);

  // ============================================================================
  // Parameter Declarations
  // ============================================================================
  localparam LPARA_ADDR_WD    = PARA_DEPTH;
  localparam LPARA_DEPTH_SIZE = 1 << PARA_DEPTH;
  localparam LPARA_NPAR       = (PARA_PAR_W == 0) ? 1 : ((PARA_DATA_WD + PARA_PAR_W - 1) / PARA_PAR_W);
  localparam LPARA_LATE       = (PARA_LATE_BIT >= 0) ? PARA_LATE_BIT : 0;
  localparam LPARA_PADW       = LPARA_NPAR * ((PARA_PAR_W == 0) ? 1 : PARA_PAR_W);

  // ============================================================================
  // Signal Declarations
  // ============================================================================
  logic [PARA_DATA_WD-1:0] mem [LPARA_DEPTH_SIZE-1:0];

  logic [LPARA_ADDR_WD:0]   wr_ptr;
  logic [LPARA_ADDR_WD:0]   rd_ptr;

  logic                    push_en;
  logic                    pop_en;
  logic                    reg_empty;
  logic                    reg_full;
  logic                    w_one_left;     // exactly one entry stored
  logic                    w_one_space;    // exactly one free slot

  // ============================================================================
  // Push/Pop Enable Logic (prevent overflow/underflow)
  // ============================================================================
  assign push_en = i_push & ~reg_full;
  assign pop_en  = i_pop  & ~reg_empty;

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
  // one entry left: rd_ptr + 1 == wr_ptr ; one free slot: wr_ptr + 1 == rd_ptr with the wrap bit flipped
  assign w_one_left  = ((rd_ptr + 1'b1) == wr_ptr);
  assign w_one_space = ((wr_ptr + 1'b1) == {~rd_ptr[LPARA_ADDR_WD], rd_ptr[LPARA_ADDR_WD-1:0]});

  always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_flags
    if (!i_rst_n) begin
      reg_empty <= 1'b1;
      reg_full  <= 1'b0;
    end else begin
      case ({push_en, pop_en})
        2'b10: begin
          reg_empty <= 1'b0;
          reg_full  <= w_one_space;
        end
        2'b01: begin
          reg_empty <= w_one_left;
          reg_full  <= 1'b0;
        end
        default: begin
          reg_empty <= reg_empty;
          reg_full  <= reg_full;
        end
      endcase
    end
  end

  assign o_full  = reg_full;
  assign o_empty = reg_empty;
  assign o_count = wr_ptr - rd_ptr;

  // ============================================================================
  // Entry parity (PARA_PAR_W > 0)
  // ============================================================================
  generate
    if (PARA_PAR_W != 0) begin : g_par
      logic [LPARA_NPAR-1:0] pmem [LPARA_DEPTH_SIZE-1:0];
      logic [LPARA_NPAR-1:0] w_pin;
      logic [LPARA_NPAR-1:0] w_pout;
      logic [LPARA_PADW-1:0] w_din_pad;
      logic [LPARA_PADW-1:0] w_dout_pad;

      assign w_din_pad  = LPARA_PADW'(i_data);
      assign w_dout_pad = LPARA_PADW'(o_data_out);

      logic [LPARA_PADW-1:0] w_din_early;   // the late bit forced to 0
      logic [LPARA_PADW-1:0] w_dout_early;

      always_comb begin : p_com_par
        w_din_early  = w_din_pad;
        w_dout_early = w_dout_pad;
        if (PARA_LATE_BIT >= 0) begin
          w_din_early[LPARA_LATE]  = 1'b0;
          w_dout_early[LPARA_LATE] = 1'b0;
        end
        for (int g = 0; g < LPARA_NPAR; g++) begin
          w_pin[g]  = ^w_din_early[g*PARA_PAR_W+:PARA_PAR_W];
          w_pout[g] = ^w_dout_early[g*PARA_PAR_W+:PARA_PAR_W];
        end
      end

      always_ff @(posedge i_clk) begin : p_ff_pmem
        if (push_en) begin
          pmem[wr_ptr[LPARA_ADDR_WD-1:0]] <= w_pin;
        end
      end

      logic w_lerr_bit;
      if (PARA_LATE_BIT >= 0) begin : g_late
        logic lmem [LPARA_DEPTH_SIZE-1:0];       // inverted copy of the late bit
        logic w_late_n;                          // the inversion is an explicit, kept cell (synthesis must not
                                                 // fold the copy back into the main bit)
        (* keep_hierarchy = "yes", dont_touch = "true" *)
        VLSIT_CELL_INV u_inv_late (.I(i_data[LPARA_LATE]), .ZN(w_late_n));
        always_ff @(posedge i_clk) begin : p_ff_lmem
          if (push_en) begin
            lmem[wr_ptr[LPARA_ADDR_WD-1:0]] <= w_late_n;
          end
        end
        assign w_lerr_bit = (lmem[rd_ptr[LPARA_ADDR_WD-1:0]] == o_data_out[LPARA_LATE]);
      end else begin : g_nolate
        assign w_lerr_bit = 1'b0;
      end

      assign o_perr = ~reg_empty & ((pmem[rd_ptr[LPARA_ADDR_WD-1:0]] != w_pout) | w_lerr_bit);
    end else begin : g_nopar
      assign o_perr = 1'b0;
    end
  endgenerate

  // ============================================================================
  // Pointer / flag lockstep copy (PARA_LOCK = 1)
  // ============================================================================
  generate
    if (PARA_LOCK != 0) begin : g_lock
      (* keep *) logic [LPARA_ADDR_WD:0] s_wr_ptr;
      (* keep *) logic [LPARA_ADDR_WD:0] s_rd_ptr;
      (* keep *) logic s_empty;
      (* keep *) logic s_full;
      logic s_push_en;
      logic s_pop_en;
      logic s_one_left;
      logic s_one_space;

      assign s_push_en   = i_push & ~s_full;
      assign s_pop_en    = i_pop & ~s_empty;
      assign s_one_left  = ((s_rd_ptr + 1'b1) == s_wr_ptr);
      assign s_one_space = ((s_wr_ptr + 1'b1) == {~s_rd_ptr[LPARA_ADDR_WD], s_rd_ptr[LPARA_ADDR_WD-1:0]});

      always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_shadow
        if (!i_rst_n) begin
          s_wr_ptr <= {(LPARA_ADDR_WD + 1){1'b0}};
          s_rd_ptr <= {(LPARA_ADDR_WD + 1){1'b0}};
          s_empty  <= 1'b1;
          s_full   <= 1'b0;
        end else begin
          if (s_push_en) begin
            s_wr_ptr <= s_wr_ptr + 1'b1;
          end
          if (s_pop_en) begin
            s_rd_ptr <= s_rd_ptr + 1'b1;
          end
          case ({s_push_en, s_pop_en})
            2'b10: begin
              s_empty <= 1'b0;
              s_full  <= s_one_space;
            end
            2'b01: begin
              s_empty <= s_one_left;
              s_full  <= 1'b0;
            end
            default: begin
              s_empty <= s_empty;
              s_full  <= s_full;
            end
          endcase
        end
      end

      assign o_lerr = (wr_ptr != s_wr_ptr) | (rd_ptr != s_rd_ptr) | (reg_empty != s_empty) | (reg_full != s_full);
    end else if (PARA_CTL != 0) begin : g_ctl
      logic reg_pw, reg_pr, reg_cerr;
      logic w_full_cmp;
      assign w_full_cmp = ((wr_ptr ^ rd_ptr) == {1'b1, {LPARA_ADDR_WD{1'b0}}});
      always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_ctl
        if (!i_rst_n) begin
          reg_pw   <= 1'b0;
          reg_pr   <= 1'b0;
          reg_cerr <= 1'b0;
        end else begin
          reg_pw   <= push_en ? ^(wr_ptr + 1'b1) : reg_pw;
          reg_pr   <= pop_en  ? ^(rd_ptr + 1'b1) : reg_pr;
          reg_cerr <= ((^wr_ptr) != reg_pw) | ((^rd_ptr) != reg_pr) |
                      (reg_empty != (wr_ptr == rd_ptr)) | (reg_full != w_full_cmp);
        end
      end
      assign o_lerr = reg_cerr;
    end else begin : g_nolock
      assign o_lerr = 1'b0;
    end
  endgenerate

endmodule : m_vlsi_fifo
