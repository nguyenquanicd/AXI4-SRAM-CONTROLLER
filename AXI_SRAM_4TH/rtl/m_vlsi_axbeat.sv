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
// Timing (4TH): the next address is a prefix-AND incrementer driven by one registered
// "flip mask" reg_fm (bit i set = bit i may toggle), which replaces the size/burst/window
// registers and the 12-bit adder:
//     next[i] = addr[i] ^ (fm[i] & AND_{j<i}(addr[j] | ~fm[j]))
//   INCR : fm[i] = (i >= AxSIZE)         FIXED: fm = 0
//   WRAP : fm[i] = (i >= AxSIZE) & AxLEN[i - AxSIZE]  (window = 2**AxSIZE * (AxLEN+1), AxLEN+1 a
//          power of two as the AXI4 spec requires; AxLEN = 1, 3, 7, 15; other lengths are illegal)
// The longest path is a 3-level decode + 4-level AND tree + XOR (about 9 gate levels).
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
    // 1: one parity bit over the whole head state (address, id, error flag, count, last flag, flip mask),
    //    checked while the head is valid (o_perr)
    parameter PARA_PARITY  = 0,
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
    output logic [ PARA_LEN_WD-1:0] o_hcnt,    // beats remaining after the head beat (lockstep compare)
    // Latched at the AX handshake and held for the whole burst: start address
    // misaligned to 2**AxSIZE, or AxSIZE wider than the bus.
    output logic                    o_herr,
    output logic                    o_perr     // head state parity mismatch (0 when PARA_PARITY = 0)
);

  // ============================================================================
  // Parameter Declarations
  // ============================================================================
  localparam LPARA_BYTE_LSB    = $clog2(PARA_DATA_WD / 8);

  // ============================================================================
  // Signal Declarations
  // ============================================================================
  logic                    reg_hvalid;

  // Head burst state (payload)
  logic [PARA_ADDR_WD-1:0] reg_addr;
  logic [  PARA_ID_WD-1:0] reg_id;
  logic                    reg_err;
  logic [ PARA_LEN_WD-1:0] reg_cnt;      // beats remaining after the current one
  logic                    reg_last;     // the current beat is the last one (reg_cnt == 0)
  logic [    LPARA_INCW-1:0] reg_fm;      // flip mask of the address incrementer

  logic                    w_hlast;
  logic                    w_adv;
  logic                    w_done;
  logic                    w_hs;

  // Handshake-time calculations
  logic                    w_err_calc;
  logic [LPARA_INCW-1:0]   w_ge;          // bit i >= AxSIZE
  logic [LPARA_INCW-1:0]   w_lenx;        // AxLEN << AxSIZE
  logic [LPARA_INCW-1:0]   w_fm_calc;

  // Next-address calculation (low LPARA_INCW bits only)
  logic [LPARA_INCW-1:0]    w_addr_low;
  logic [LPARA_INCW-1:0]    w_next_low;
  logic [PARA_ADDR_WD-1:0] w_next_addr;

  // ============================================================================
  // Handshake / head control
  // ============================================================================
  assign w_hlast = reg_last;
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
  // Flip mask (computed at the handshake from the AX inputs)
  // ============================================================================
  always_comb begin : p_com_fm
    w_ge   = '0;
    for (int i = 0; i < LPARA_INCW; i++) begin
      w_ge[i] = (i >= 7) ? 1'b1 : ({1'b0, i_axsize} <= 4'(i));
    end
    w_lenx = LPARA_INCW'(i_axlen) << i_axsize;
    case (i_axburst)
      2'b00:   w_fm_calc = '0;          // FIXED
      2'b01:   w_fm_calc = w_ge;        // INCR
      default: w_fm_calc = w_lenx;      // WRAP
    endcase
  end

  // ============================================================================
  // Next beat address: prefix-AND incrementer on the flip mask
  // ============================================================================
  assign w_addr_low = reg_addr[LPARA_INCW-1:0];

  logic [LPARA_INCW-1:0] w_t;       // bit does not stop the carry (below the size, or 1)
  logic [LPARA_INCW-1:0] w_carry;   // carry into bit i

  assign w_t = w_addr_low | ~reg_fm;

  // Sklansky parallel-prefix AND: w_pfx[L][i] = AND(w_t[i:0]); depth ceil(log2(width)).
  localparam LPARA_PL = $clog2(LPARA_INCW);
  logic [LPARA_INCW-1:0] w_pfx [0:LPARA_PL];
  assign w_pfx[0] = w_t;
  generate
    for (genvar gl = 0; gl < LPARA_PL; gl++) begin : g_lvl
      for (genvar gb = 0; gb < LPARA_INCW; gb++) begin : g_bit
        if (((gb >> gl) & 1) != 0) begin : g_comb
          assign w_pfx[gl+1][gb] = w_pfx[gl][gb] & w_pfx[gl][((gb >> gl) << gl) - 1];
        end else begin : g_pass
          assign w_pfx[gl+1][gb] = w_pfx[gl][gb];
        end
      end
    end
  endgenerate

  assign w_carry[0] = 1'b1;
  generate
    for (genvar gi = 1; gi < LPARA_INCW; gi++) begin : g_carry
      assign w_carry[gi] = w_pfx[LPARA_PL][gi-1];
    end
  endgenerate

  assign w_next_low = w_addr_low ^ (reg_fm & w_carry);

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
      reg_cnt   <= i_axlen;
      reg_last  <= (i_axlen == {PARA_LEN_WD{1'b0}});
      reg_fm    <= w_fm_calc;
    end else if (w_adv & ~w_hlast) begin
      reg_addr  <= w_next_addr;
      reg_cnt   <= reg_cnt - 1'b1;
      reg_last  <= (reg_cnt == {{(PARA_LEN_WD-1){1'b0}}, 1'b1});
    end
  end

  // ============================================================================
  // Outputs
  // ============================================================================
  // ============================================================================
  // Head state parity (PARA_PARITY = 1)
  // ============================================================================
  generate
    if (PARA_PARITY != 0) begin : g_par
      // parity bits: one per 4 low address bits (the incrementer output, computed directly from the
      // next address) and one over the rest of the head state (upper address, id, error flag, count,
      // last flag, flip mask); the count part is updated incrementally
      localparam LPARA_NPL = (LPARA_INCW + 3) / 4;      // one parity bit per 4 low address bits (short XOR after the incrementer)
      localparam LPARA_LPAD = LPARA_NPL * 4;
      logic [LPARA_NPL-1:0] reg_par_l;
      logic [LPARA_NPL-1:0] w_par_in, w_par_nx, w_par_cur;
      logic [LPARA_LPAD-1:0] w_in_pad, w_nx_pad, w_cur_pad;
      logic reg_par_r;
      logic [PARA_LEN_WD-1:0] w_cnt_dec;
      logic w_last_nx;

      assign w_cnt_dec = reg_cnt - 1'b1;
      assign w_last_nx = (reg_cnt == {{(PARA_LEN_WD-1){1'b0}}, 1'b1});

      assign w_in_pad  = LPARA_LPAD'(i_axaddr[LPARA_INCW-1:0]);
      assign w_nx_pad  = LPARA_LPAD'(w_next_low);
      assign w_cur_pad = LPARA_LPAD'(reg_addr[LPARA_INCW-1:0]);
      always_comb begin : p_com_parl
        for (int k = 0; k < LPARA_NPL; k++) begin
          w_par_in[k]  = ^w_in_pad[4*k+:4];
          w_par_nx[k]  = ^w_nx_pad[4*k+:4];
          w_par_cur[k] = ^w_cur_pad[4*k+:4];
        end
      end

      // the error flag arrives late (burst error check): kept out of the parity and stored as an inverted copy
      logic reg_errn;
      logic w_err_n;                       // explicit kept inverter cell on the D path of every complement copy
      (* keep_hierarchy = "yes", dont_touch = "true" *)
      VLSIT_CELL_INV u_inv_err (.I(w_err_calc), .ZN(w_err_n));

      always_ff @(posedge i_clk) begin : p_ff_par
        if (w_hs) begin
          reg_par_l <= w_par_in;
          reg_par_r <= ^{(^(i_axaddr >> LPARA_INCW)), i_axid, i_axlen,
                         (i_axlen == {PARA_LEN_WD{1'b0}}), w_fm_calc};
          reg_errn  <= w_err_n;
        end else if (w_adv & ~w_hlast) begin
          reg_par_l <= w_par_nx;
          reg_par_r <= reg_par_r ^ (^reg_cnt) ^ (^w_cnt_dec) ^ reg_last ^ w_last_nx;
        end
      end

      // the head-valid flag is a control flop outside the parity: complementary copy with the same
      // set/clear conditions, registered mismatch
      logic reg_hvn, reg_hvm;
      logic w_hv_nx, w_hv_nx_n;
      assign w_hv_nx = w_hs | (reg_hvalid & ~w_done);        // next value of reg_hvalid
      (* keep_hierarchy = "yes", dont_touch = "true" *)
      VLSIT_CELL_INV u_inv_hv (.I(w_hv_nx), .ZN(w_hv_nx_n));
      always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_hvn
        if (!i_rst_n) begin
          reg_hvn <= 1'b1;
          reg_hvm <= 1'b0;
        end else begin
          reg_hvm <= ~(reg_hvalid ^ reg_hvn);
          reg_hvn <= w_hv_nx_n;
        end
      end

      assign o_perr = reg_hvm | reg_hvalid & ((reg_par_l != w_par_cur) | (reg_errn == reg_err) |
                                    (reg_par_r != (^{(^(reg_addr >> LPARA_INCW)), reg_id,
                                                     reg_cnt, reg_last, reg_fm})));
    end else begin : g_nopar
      assign o_perr = 1'b0;
    end
  endgenerate

  assign o_hvalid = reg_hvalid;
  assign o_haddr  = reg_addr;
  assign o_hid    = reg_id;
  assign o_hlast  = w_hlast;
  assign o_hcnt   = reg_cnt;
  assign o_herr   = reg_err;

endmodule : m_vlsi_axbeat
