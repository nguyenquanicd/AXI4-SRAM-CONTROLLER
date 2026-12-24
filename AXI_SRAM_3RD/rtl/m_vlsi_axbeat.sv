`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_axbeat
//Function: AXI address channel (AW or AR) burst beat generator.
//          Replaces m_vlsi_axfsm + the AW/AR beat FIFO of AXI_SRAM_2ND.
//
// 2ND expanded every burst into one FIFO entry per beat ({last,err,id,addr},
// 38 bits x 8 entries per channel) and needed N+2 cycles for an N-beat burst.
// Here the burst is kept as ONE command (address, id, count, ...) in the head
// registers of this module, and the next beat is produced on demand:
//   - no beat FIFO (about 300 flops and one 8:1 x 38-bit read mux per channel),
//   - the registered head drives the SRAM address directly,
//   - the next AX command is accepted in the cycle the last beat is consumed,
//     so back-to-back bursts have no bubble (N cycles for N beats).
//
// Address arithmetic: AXI4 forbids a burst to cross a 4 KB boundary, so only
// the low PARA_INC_WD (=12) address bits can change inside a burst. The adder,
// the WRAP window and its comparator work on those bits only; the upper
// address bits are held. 2ND used three 32-bit adders, a 32-bit comparator and
// two 32-bit window registers per channel. Set PARA_INC_WD = PARA_ADDR_WD for
// the exact 2ND behaviour on a (protocol-violating) 4 KB crossing burst.
//
// Reset policy (SEQ-04): only reg_hvalid is reset. All other registers are
// payload that the consumer reads only while o_hvalid = 1.
//--------------------------------------

module m_vlsi_axbeat #(
    parameter PARA_ADDR_WD = 32,
    parameter PARA_ID_WD   = 4,
    parameter PARA_DATA_WD = 32,
    parameter PARA_LEN_WD  = 8,
    // Number of low address bits that can change inside one burst (AXI4: 4 KB).
    parameter PARA_INC_WD  = 12,
    localparam LPARA_INCW   = (PARA_INC_WD > PARA_ADDR_WD) ? PARA_ADDR_WD : PARA_INC_WD
) (
    // ============================================================================
    // Global Signals
    // ============================================================================
    input logic i_clk,
    input logic i_rst_n,

    // ============================================================================
    // AXI Address Channel (AX) -- shared for AW and AR
    // ============================================================================
    input  logic [PARA_ADDR_WD-1:0] i_axaddr,
    input  logic                    i_axvalid,
    output logic                    o_axready,
    input  logic [             1:0] i_axburst,
    input  logic [ PARA_LEN_WD-1:0] i_axlen,
    input  logic [  PARA_ID_WD-1:0] i_axid,
    input  logic [             2:0] i_axsize,

    // ============================================================================
    // Head beat interface (to the SRAM request logic)
    // ============================================================================
    input  logic                    i_hadv,    // the head beat is consumed this cycle
    output logic                    o_hvalid,
    output logic [PARA_ADDR_WD-1:0] o_haddr,
    output logic [  PARA_ID_WD-1:0] o_hid,
    output logic                    o_hlast,
    // Latched at the AX handshake and held for the whole burst: start address
    // misaligned to 2**AxSIZE, or AxSIZE wider than the bus.
    output logic                    o_herr
);

  // ============================================================================
  // Parameter Declarations
  // ============================================================================
  localparam LPARA_BYTE_LSB    = $clog2(PARA_DATA_WD / 8);
  localparam LPARA_LEN_LOG2_WD = $clog2(PARA_LEN_WD + 1);
  localparam LPARA_WBITS_WD    = $clog2(8 + PARA_LEN_WD + 1);

  // ============================================================================
  // Signal Declarations
  // ============================================================================
  logic                    reg_hvalid;

  // Head burst state (payload)
  logic [PARA_ADDR_WD-1:0] reg_addr;
  logic [  PARA_ID_WD-1:0] reg_id;
  logic                    reg_err;
  logic [             1:0] reg_burst;
  logic [             2:0] reg_size;
  logic [ PARA_LEN_WD-1:0] reg_cnt;      // beats remaining after the current one
  logic [    LPARA_INCW-1:0] reg_wmask;   // WRAP window mask (window size - 1)

  logic                    w_hlast;
  logic                    w_adv;
  logic                    w_done;
  logic                    w_hs;

  // Handshake-time calculations
  logic                    w_err_calc;
  logic [LPARA_LEN_LOG2_WD-1:0] w_wl2;
  logic [   LPARA_WBITS_WD-1:0] w_wbits;
  logic [        LPARA_INCW-1:0] w_wmask_calc;

  // Next-address calculation (low LPARA_INCW bits only)
  logic [LPARA_INCW-1:0]    w_addr_low;
  logic [LPARA_INCW-1:0]    w_size_bytes;
  logic [LPARA_INCW-1:0]    w_sum;
  logic [LPARA_INCW-1:0]    w_wrap_low;
  logic [LPARA_INCW-1:0]    w_next_low;
  logic [PARA_ADDR_WD-1:0] w_next_addr;

  // ============================================================================
  // Handshake / head control
  // ============================================================================
  assign w_hlast = (reg_cnt == {PARA_LEN_WD{1'b0}});
  assign w_adv   = reg_hvalid & i_hadv;
  assign w_done  = w_adv & w_hlast;

  // Ready when the head is empty or its last beat is consumed this cycle.
  // Depends only on internal state (never on i_axvalid).
  assign o_axready = ~reg_hvalid | w_done;
  assign w_hs      = i_axvalid & o_axready;

  always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_hvalid
    if (!i_rst_n) begin
      reg_hvalid <= 1'b0;
    end else if (w_hs) begin
      reg_hvalid <= 1'b1;
    end else if (w_done) begin
      reg_hvalid <= 1'b0;
    end
  end

  // ============================================================================
  // Burst error (computed at the handshake from the AX inputs): AxSIZE wider than the
  // bus, reserved AxBURST 2'b11, or a WRAP start not aligned to 2**AxSIZE. INCR and FIXED
  // may start unaligned (AXI4): adding 2**AxSIZE keeps every beat in the bus word of the
  // aligned beat address, and WSTRB selects the bytes of the first beat.
  // AxSIZE is 3 bits, so the alignment mask is at most 7 bits wide.
  // ============================================================================
  assign w_err_calc = (i_axsize > 3'(LPARA_BYTE_LSB)) |
                      (i_axburst == 2'b11) |
                      ((i_axburst == 2'b10) & (|(i_axaddr[6:0] & ((7'd1 << i_axsize) - 7'd1))));

  // ============================================================================
  // WRAP window mask: window = 2**AxSIZE * (AxLEN + 1), AxLEN + 1 a power of two
  // for a legal WRAP burst. log2(AxLEN + 1) = index of the highest set AxLEN bit + 1.
  // ============================================================================
  always_comb begin : p_com_wmask
    w_wl2        = {LPARA_LEN_LOG2_WD{1'b0}};
    w_wmask_calc = {LPARA_INCW{1'b0}};
    for (int i = 0; i < PARA_LEN_WD; i++) begin
      if (i_axlen[i]) begin
        w_wl2 = LPARA_LEN_LOG2_WD'(i + 1);
      end
    end
    w_wbits = LPARA_WBITS_WD'(i_axsize) + LPARA_WBITS_WD'(w_wl2);
    for (int j = 0; j < LPARA_INCW; j++) begin
      w_wmask_calc[j] = (LPARA_WBITS_WD'(j) < w_wbits);
    end
  end

  // ============================================================================
  // Next beat address
  //   FIXED: unchanged            INCR: +2**size
  //   WRAP : the bits inside the window advance, the bits above it are held.
  // ============================================================================
  assign w_addr_low   = reg_addr[LPARA_INCW-1:0];
  assign w_size_bytes = LPARA_INCW'(1) << reg_size;
  assign w_sum        = w_addr_low + w_size_bytes;
  assign w_wrap_low   = (w_addr_low & ~reg_wmask) | (w_sum & reg_wmask);

  always_comb begin : p_com_next_low
    w_next_low = w_addr_low;
    case (reg_burst)
      2'b00:   w_next_low = w_addr_low;                 // FIXED
      2'b01:   w_next_low = w_sum;                      // INCR
      default: w_next_low = w_wrap_low;                 // WRAP
    endcase
  end

  generate
    if (LPARA_INCW == PARA_ADDR_WD) begin : g_inc_full
      assign w_next_addr = w_next_low;
    end else begin : g_inc_low
      assign w_next_addr = {reg_addr[PARA_ADDR_WD-1:LPARA_INCW], w_next_low};
    end
  endgenerate

  // ============================================================================
  // Head payload registers (resetless; consumed only while reg_hvalid = 1)
  // ============================================================================
  always_ff @(posedge i_clk) begin : p_ff_head
    if (w_hs) begin
      reg_addr  <= i_axaddr;
      reg_id    <= i_axid;
      reg_err   <= w_err_calc;
      reg_burst <= i_axburst;
      reg_size  <= i_axsize;
      reg_cnt   <= i_axlen;
      reg_wmask <= w_wmask_calc;
    end else if (w_adv & ~w_hlast) begin
      reg_addr  <= w_next_addr;
      reg_cnt   <= reg_cnt - 1'b1;
    end
  end

  // ============================================================================
  // Outputs
  // ============================================================================
  assign o_hvalid = reg_hvalid;
  assign o_haddr  = reg_addr;
  assign o_hid    = reg_id;
  assign o_hlast  = w_hlast;
  assign o_herr   = reg_err;

endmodule : m_vlsi_axbeat
