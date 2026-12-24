`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_axfsm
//Function: AXI Address Channel FSM (shared for AW/AR)
//Author: Trthinh (Ethan), Thang Luong (superzeldalink)
//Page: VLSI Technology
//--------------------------------------

module m_vlsi_axfsm #(
    parameter PARA_ADDR_WD = 32,
    parameter PARA_ID_WD   = 4,
    parameter PARA_DATA_WD = 32,
    parameter PARA_LEN_WD  = 8
) (
    // ============================================================================
    // Global Signals
    // ============================================================================
    input logic i_clk,
    input logic i_rst_n,

    // ============================================================================
    // AXI Address Channel (AX) — shared for AW and AR
    // ============================================================================
    input  logic [PARA_ADDR_WD-1:0] i_axaddr,
    input  logic                    i_axvalid,
    output logic                    o_axready,
    input  logic [             1:0] i_axburst,
    input  logic [ PARA_LEN_WD-1:0] i_axlen,
    input  logic [  PARA_ID_WD-1:0] i_axid,
    // AxSIZE: encodes bytes/beat as 2**i_axsize. Narrow transfers (i_axsize <
    // log2(PARA_DATA_WD/8)) are supported; the address stride and WRAP mask
    // both follow the requested size instead of the fixed full-bus width.
    input  logic [             2:0] i_axsize,

    // ============================================================================
    // FIFO Status (for AXREADY generation)
    // ============================================================================
    input logic i_fifo_not_full,

    // ============================================================================
    // Outputs to FIFO / Downstream Logic
    // ============================================================================
    output logic [PARA_ADDR_WD-1:0] o_axaddr_out,
    output logic                    o_push_fifo,
    output logic [  PARA_ID_WD-1:0] o_id,
    output logic                    o_last,
    // Latched once at the AX handshake and held for the whole burst: set when
    // the starting address is not aligned to 2**i_axsize, or i_axsize itself
    // requests more bytes/beat than the bus can carry. Downstream (sram_misc)
    // turns this into SLVERR on B/R instead of the hardwired OKAY.
    output logic                    o_err
);

  // ============================================================================
  // Parameter Declarations
  // ============================================================================
  localparam PARA_BYTE_COUNT = PARA_DATA_WD / 8;
  localparam PARA_SIZE_WD = 3;
  // Width for the log2(burst_len) computed below -- covers 0..PARA_LEN_WD
  // (a full-width WRAP burst_len maxes out at 2**PARA_LEN_WD).
  localparam PARA_LEN_LOG2_WD = $clog2(PARA_LEN_WD + 1);

  // ============================================================================
  // State Encoding
  // ============================================================================
  localparam S_IDLE = 1'b0;
  localparam S_ADDR = 1'b1;

  // ============================================================================
  // Signal Declarations
  // ============================================================================
  // State registers
  logic                    reg_state;
  logic                    nxt_state;

  // Address counter
  // One bit wider than i_axlen: a 256-beat burst (i_axlen == PARA_LEN_WD{1} == 255)
  // needs to hold beat count 256, which overflows a PARA_LEN_WD-wide register.
  logic [   PARA_LEN_WD:0] reg_cnt_addr;
  logic                    cnt_addr_done;

  // Burst type register
  logic [             1:0] reg_axburst;

  // Burst address register (for subsequent beats)
  logic [PARA_ADDR_WD-1:0] reg_axaddr;

  // AXID register
  logic [  PARA_ID_WD-1:0] reg_id;

  // AxSIZE register and derived per-beat byte stride (2**size)
  logic [PARA_SIZE_WD-1:0] reg_axsize;
  logic [PARA_ADDR_WD-1:0] size_bytes;

  // Error (misaligned WRAP start / oversized AxSIZE / reserved AxBURST), latched for the burst
  logic                    reg_err;
  logic                    err_calc;
  logic [PARA_ADDR_WD-1:0] axsize_in_bytes;
  logic [PARA_ADDR_WD-1:0] axsize_in_mask;

  // Burst address calculation wires
  logic [PARA_ADDR_WD-1:0] addr_fixed;
  logic [PARA_ADDR_WD-1:0] addr_incr;
  logic [PARA_ADDR_WD-1:0] addr_wrap;
  logic [PARA_ADDR_WD-1:0] addr_calc;

  // WRAP window: AXI4 requires WRAP burst_len to be 2/4/8/16 (a power of
  // two), so the window size_bytes*burst_len is always a power of two too
  // -- that's what lets the wrap boundary be computed with a mask instead
  // of a real divide. wrap_len_log2 = log2(i_axlen+1), found via the
  // position of i_axlen's highest set bit (i_axlen+1 being a power of two
  // means i_axlen's bits below that position are all 1).
  logic [PARA_LEN_LOG2_WD-1:0] wrap_len_log2;
  logic [    PARA_ADDR_WD-1:0] wrap_window_in;
  logic [    PARA_ADDR_WD-1:0] reg_wrap_mask;
  logic [    PARA_ADDR_WD-1:0] reg_wrap_lower;
  logic [    PARA_ADDR_WD-1:0] wrap_upper;
  integer wi;

  // Handshake detect (combinational)
  logic                    hs;

  // Beat emit control: one beat is emitted only when FIFO can accept it.
  logic                    beat_fire;

  // ============================================================================
  // Handshake Detection (Combinational)
  // ============================================================================
  assign hs = (reg_state == S_IDLE) & i_axvalid & o_axready;

  // Emit beats only in S_ADDR, and only when FIFO can accept.
  // The first beat is emitted in the cycle after AX handshake (original behavior).
  assign beat_fire = (reg_state == S_ADDR) & ~cnt_addr_done & i_fifo_not_full;

  // ============================================================================
  // FSM State Transition Logic (Combinational)
  // ============================================================================
  always_comb begin
    case (reg_state)
      S_IDLE: begin
        if (hs) nxt_state = S_ADDR;
        else nxt_state = S_IDLE;
      end
      S_ADDR: begin
        if (cnt_addr_done) nxt_state = S_IDLE;
        else nxt_state = S_ADDR;
      end
      default: nxt_state = S_IDLE;
    endcase
  end

  // ============================================================================
  // State Register (Sequential)
  // ============================================================================
  always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) reg_state <= S_IDLE;
    else reg_state <= nxt_state;
  end

  // ============================================================================
  // Address Counter Logic
  // ============================================================================
  always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) reg_cnt_addr <= {(PARA_LEN_WD + 1) {1'b0}};
    else if (hs) reg_cnt_addr <= {1'b0, i_axlen} + 1'b1;
    else if ((reg_state == S_ADDR) & ~cnt_addr_done & i_fifo_not_full)
      reg_cnt_addr <= reg_cnt_addr - 1'b1;
  end

  assign cnt_addr_done = (reg_cnt_addr == {(PARA_LEN_WD + 1) {1'b0}});

  // ============================================================================
  // Burst Type Register
  // ============================================================================
  always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) reg_axburst <= 2'b01;  // default INCR
    else if (hs) reg_axburst <= i_axburst;
  end

  // ============================================================================
  // AxSIZE Register / Byte Stride
  // ============================================================================
  always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) reg_axsize <= PARA_SIZE_WD'($clog2(PARA_BYTE_COUNT));
    else if (hs) reg_axsize <= i_axsize;
  end

  // 2**reg_axsize, computed as a shift so PARA_ADDR_WD-bit arithmetic below
  // (addr_incr/addr_wrap) always sees a same-width operand.
  assign size_bytes = {{(PARA_ADDR_WD - 1) {1'b0}}, 1'b1} << reg_axsize;

  // ============================================================================
  // Alignment / Oversize Error (Combinational at handshake, latched for burst)
  // ============================================================================
  // AxSIZE must not request more bytes/beat than the bus width provides, the
  // reserved AxBURST value 2'b11 is refused, and a WRAP start address must be a
  // multiple of 2**AxSIZE (AXI4). INCR and FIXED may start unaligned: the address
  // advances by 2**size and so stays in the bus word of the aligned beat address,
  // and WSTRB selects the bytes of the first beat.
  assign axsize_in_bytes = {{(PARA_ADDR_WD - 1) {1'b0}}, 1'b1} << i_axsize;
  assign axsize_in_mask  = axsize_in_bytes - 1'b1;

  assign err_calc = (i_axsize > PARA_SIZE_WD'($clog2(PARA_BYTE_COUNT))) |
                     (i_axburst == 2'b11) |
                     ((i_axburst == 2'b10) & ((i_axaddr & axsize_in_mask) != {PARA_ADDR_WD{1'b0}}));

  always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) reg_err <= 1'b0;
    else if (hs) reg_err <= err_calc;
  end

  // ============================================================================
  // WRAP Window (Combinational at handshake, latched for the burst)
  // ============================================================================
  // log2(i_axlen+1): the index of i_axlen's highest set bit, +1. Valid only
  // for legal WRAP requests (i_axlen+1 in {2,4,8,16}); an illegal WRAP
  // burst_len is a master protocol violation this design doesn't otherwise
  // detect (see err_calc, which only covers AxSIZE/alignment).
  always_comb begin
    wrap_len_log2 = {PARA_LEN_LOG2_WD{1'b0}};
    for (wi = 0; wi < PARA_LEN_WD; wi = wi + 1) begin
      if (i_axlen[wi]) wrap_len_log2 = PARA_LEN_LOG2_WD'(wi + 1);
    end
  end

  // window = size_bytes * burst_len, computed from the INCOMING axsize/axlen
  // (like err_calc) since this must be ready at the same hs edge that loads
  // reg_axaddr/reg_axburst.
  assign wrap_window_in = axsize_in_bytes << wrap_len_log2;

  always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      reg_wrap_mask  <= {PARA_ADDR_WD{1'b0}};
      reg_wrap_lower <= {PARA_ADDR_WD{1'b0}};
    end else if (hs) begin
      reg_wrap_mask  <= wrap_window_in - 1'b1;
      reg_wrap_lower <= i_axaddr & ~(wrap_window_in - 1'b1);
    end
  end

  assign wrap_upper = reg_wrap_lower + reg_wrap_mask + 1'b1;

  // ============================================================================
  // Burst Address Calculation
  // ============================================================================
  assign addr_fixed = reg_axaddr;
  assign addr_incr = reg_axaddr + size_bytes;
  // WRAP: increment normally unless that would land ON the upper wrap
  // boundary, in which case wrap back to the lower boundary instead (AXI4
  // spec window = [reg_wrap_lower, reg_wrap_lower + size_bytes*burst_len)).
  assign addr_wrap = ((reg_axaddr + size_bytes) == wrap_upper) ? reg_wrap_lower
                                                                : (reg_axaddr + size_bytes);

  assign addr_calc = (reg_axburst == 2'b00) ? addr_fixed :
                     (reg_axburst == 2'b01) ? addr_incr  :
                     addr_wrap;

  // ============================================================================
  // Address Register
  // ============================================================================
  always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) reg_axaddr <= {PARA_ADDR_WD{1'b0}};
    else if (hs) reg_axaddr <= i_axaddr;
    else if ((reg_state == S_ADDR) & ~cnt_addr_done & i_fifo_not_full) reg_axaddr <= addr_calc;
  end

  // ============================================================================
  // AXID Register
  // ============================================================================
  always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) reg_id <= {PARA_ID_WD{1'b0}};
    else if (hs) reg_id <= i_axid;
  end

  // ============================================================================
  // AXREADY Logic
  // ============================================================================
  // Keep READY combinational with true accept capability so VALID&READY
  // always matches a transfer the FSM will actually capture this cycle.
  assign o_axready    = (reg_state == S_IDLE) & i_fifo_not_full;

  // ============================================================================
  // Output Assignments
  // On handshake cycle: output i_axaddr/i_axid directly (combinational)
  // so FIFO captures correct data on the clock edge.
  // During burst: output reg_axaddr/reg_id.
  // ============================================================================
  assign o_axaddr_out = reg_axaddr;
  assign o_push_fifo  = beat_fire;
  assign o_id         = reg_id;
  assign o_last       = beat_fire & (reg_cnt_addr == {{PARA_LEN_WD{1'b0}}, 1'b1});
  assign o_err        = reg_err;

endmodule : m_vlsi_axfsm
