`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_axi4_sram
//Function: AXI4 to SRAM bridge top level with optional read-modify-write (macro
//          without write strobe), ECC (SEC-DED with address) and ASIL-B/ASIL-D
//          safety mechanisms. See ../doc/DESIGN.md.
//Derived from AXI_SRAM_3RD; with the default parameters (no RMW, no ECC, QM) the
//ports and the behavior are those of AXI_SRAM_3RD, plus the alarm outputs.
//
//  AW -> [AR queue] m_vlsi_axbeat (head beat) --+
//  W  -> W FIFO ---------------------------------+--> bank_arb/arbiter --> SRAM bank(s)
//  AR -> [AR queue] m_vlsi_axbeat (head beat) --+          |
//  B  <- B FIFO <-----------------------------------------+
//  R  <- R FIFO <-- read return (ECC decode) <-- SRAM read data
//--------------------------------------

module m_vlsi_axi4_sram #(
    parameter PARA_DATA_WD    = 32,
    parameter PARA_ADDR_WD    = 32,
    parameter PARA_ID_WD      = 4,
    parameter PARA_LEN_WD     = 8,
    // Default depth of the W, R and B FIFOs (power of 2).
    parameter PARA_FIFO_DEPTH = 8,
    // Number of parallel SRAM banks (power of 2).
    parameter PARA_NUM_BANKS  = 1,
    // Per-FIFO depth overrides. The R FIFO needs >= 4 entries for 1 beat/cycle reads.
    parameter PARA_WFIFO_DEPTH = PARA_FIFO_DEPTH,
    parameter PARA_RFIFO_DEPTH = PARA_FIFO_DEPTH,
    parameter PARA_BFIFO_DEPTH = PARA_FIFO_DEPTH,
    // Address bits that may change inside a burst (AXI4: 4 KB -> 12).
    parameter PARA_INC_WD     = 12,
    // AR transaction queue depth (see AXI_SRAM_3RD/REVIEW.md, section 4). 0 = none.
    parameter PARA_AR_QUEUE_DEPTH = 4,
    // ------------------------------------------------------------------------
    // SRAM macro description
    // ------------------------------------------------------------------------
    // 1: the macro has write strobes (one per byte, or one per ECC code word when
    //    PARA_ECC_EN = 1). 0: no strobe, a write always replaces the whole word, so a
    //    partial AXI write is done as read-modify-write (RMW).
    parameter PARA_SRAM_BYTE_WE = 1,
    // 1: RMW writes the old word back in the cycle it returns (merge through, 2-cycle RMW,
    //    ECC must be off); 0: the merged word is registered first (3-cycle RMW, short paths).
    parameter PARA_RMW_FAST   = 0,
    // Word-address bits that the macro decodes (index width); folded into the ECC.
    parameter PARA_SRAM_IDX_WD = 10,
    // ------------------------------------------------------------------------
    // Functional safety
    // ------------------------------------------------------------------------
    // 1: SEC-DED ECC on the SRAM word (check bits stored next to the data in the macro).
    parameter PARA_ECC_EN     = 0,
    // Data bits per ECC code word (divides PARA_DATA_WD, multiple of 8). Equal to
    // PARA_DATA_WD: one code word, any partial write is an RMW. 8: one code word per byte,
    // byte writes need no RMW when the macro has one write strobe per code word.
    parameter PARA_ECC_GRAN   = 32,
    // Safety level: 0 = none (QM), 1 = ASIL-B mechanisms, 2 = ASIL-D mechanisms. Levels 1 and 2 need
    // PARA_ECC_EN = 1. Level 1: ECC, one parity bit per FIFO entry, head-state parity, credit
    // invariant, arbitration watchdog, RMW phase check. Level 2 adds: per-byte FIFO parity, lockstep
    // copies of the control (beat generators, arbiter, bank arbiter, RMW control, credit counter, FIFO
    // pointers) and duplicated ECC encoder/decoder, all with comparators.
    parameter PARA_SAFETY_LEVEL = 0,
    // Arbitration watchdog limit in cycles (level >= 1)
    parameter PARA_SAFE_TMO   = 64,
    // Derived (do not override)
    localparam LPARA_STRB_WD  = PARA_DATA_WD / 8,
    localparam LPARA_NG       = (PARA_ECC_EN != 0) ? (PARA_DATA_WD / PARA_ECC_GRAN) : 1,
    // check bits of one code word: smallest r with enough odd-weight columns for GRAN + IDX
    localparam LPARA_CB       = (PARA_ECC_EN == 0) ? 0 :
                                ((PARA_ECC_GRAN + PARA_SRAM_IDX_WD <= 4)   ? 4 :
                                 (PARA_ECC_GRAN + PARA_SRAM_IDX_WD <= 11)  ? 5 :
                                 (PARA_ECC_GRAN + PARA_SRAM_IDX_WD <= 26)  ? 6 :
                                 (PARA_ECC_GRAN + PARA_SRAM_IDX_WD <= 57)  ? 7 :
                                 (PARA_ECC_GRAN + PARA_SRAM_IDX_WD <= 120) ? 8 : 9),
    localparam LPARA_SDW      = PARA_DATA_WD + LPARA_NG * LPARA_CB,
    // macro write-strobe groups
    localparam LPARA_MGW      = (PARA_SRAM_BYTE_WE == 0) ? 1 :
                                ((PARA_ECC_EN != 0) ? LPARA_NG : LPARA_STRB_WD)
) (
    // Global Signals
    input logic i_clk,
    input logic i_rst_n,

    // AXI Write Address Channel (AW)
    input  logic [PARA_ADDR_WD-1:0] i_awaddr,
    input  logic                    i_awvalid,
    output logic                    o_awready,
    input  logic [             1:0] i_awburst,
    input  logic [ PARA_LEN_WD-1:0] i_awlen,
    input  logic [  PARA_ID_WD-1:0] i_awid,
    input  logic [             2:0] i_awsize,

    // AXI Write Data Channel (W)
    input  logic [PARA_DATA_WD-1:0] i_wdata,
    input  logic [LPARA_STRB_WD-1:0] i_wstrb,
    input  logic                    i_wvalid,
    output logic                    o_wready,
    input  logic                    i_wlast,

    // AXI Write Response Channel (B)
    output logic [PARA_ID_WD-1:0] o_bid,
    output logic [           1:0] o_bresp,
    output logic                  o_bvalid,
    input  logic                  i_bready,

    // AXI Read Address Channel (AR)
    input  logic [PARA_ADDR_WD-1:0] i_araddr,
    input  logic                    i_arvalid,
    output logic                    o_arready,
    input  logic [             1:0] i_arburst,
    input  logic [ PARA_LEN_WD-1:0] i_arlen,
    input  logic [  PARA_ID_WD-1:0] i_arid,
    input  logic [             2:0] i_arsize,

    // AXI Read Data Channel (R)
    output logic [  PARA_ID_WD-1:0] o_rid,
    output logic [PARA_DATA_WD-1:0] o_rdata,
    output logic [             1:0] o_rresp,
    output logic                    o_rvalid,
    output logic                    o_rlast,
    input  logic                    i_rready,

    // SRAM Interface -- one set of signals per bank.
    // Word = {check bits of code words NG-1..0, data}; o_sram_wstrb has LPARA_MGW bits
    // (1 = the macro has no write strobe, the bit is a constant 1).
    output logic [PARA_NUM_BANKS-1:0][PARA_ADDR_WD-1:0] o_sram_addr,
    output logic [PARA_NUM_BANKS-1:0][LPARA_SDW-1:0]    o_sram_wdata,
    output logic [PARA_NUM_BANKS-1:0][LPARA_MGW-1:0]    o_sram_wstrb,
    output logic [PARA_NUM_BANKS-1:0]                   o_sram_we,
    output logic [PARA_NUM_BANKS-1:0]                   o_sram_oe,
    input  logic [PARA_NUM_BANKS-1:0][LPARA_SDW-1:0]    i_sram_rdata,

    // Safety alarms (one-cycle pulses, registered)
    output logic o_safe_ce,   // a single-bit SRAM error was corrected
    output logic o_safe_ue,   // an uncorrectable error was detected (data returned with SLVERR)
    output logic o_safe_flt,  // a fault was detected (sticky until reset), see o_safe_src
    output logic [7:0] o_safe_src // sticky source bits, see m_vlsi_safe_mon
);

  // log2 of each FIFO depth (minimum 1)
  localparam LPARA_W_PTR_WD = (PARA_WFIFO_DEPTH <= 2) ? 1 : $clog2(PARA_WFIFO_DEPTH);
  localparam LPARA_R_PTR_WD = (PARA_RFIFO_DEPTH <= 2) ? 1 : $clog2(PARA_RFIFO_DEPTH);
  localparam LPARA_B_PTR_WD = (PARA_BFIFO_DEPTH <= 2) ? 1 : $clog2(PARA_BFIFO_DEPTH);
  localparam LPARA_BANK_WD  = (PARA_NUM_BANKS <= 1) ? 1 : $clog2(PARA_NUM_BANKS);
  localparam LPARA_AQ_PTR_WD = (PARA_AR_QUEUE_DEPTH <= 2) ? 1 : $clog2(PARA_AR_QUEUE_DEPTH);

  // AR descriptor: {addr, id, len, size, burst}
  localparam LPARA_AQ_ENTRY_WD = PARA_ADDR_WD + PARA_ID_WD + PARA_LEN_WD + 5;
  localparam LPARA_WFLAG_WD    = (LPARA_MGW < LPARA_STRB_WD) ? 2 : 0;
  localparam LPARA_W_ENTRY_WD  = PARA_DATA_WD + LPARA_STRB_WD + LPARA_WFLAG_WD;
  localparam LPARA_R_ENTRY_WD  = PARA_DATA_WD + PARA_ID_WD + 2;     // {id, err, data, last}
  localparam LPARA_B_ENTRY_WD  = PARA_ID_WD + 1;                    // {id, err}
  // safety options
  localparam LPARA_PAR_EN      = (PARA_SAFETY_LEVEL >= 1) ? 1 : 0;
  localparam LPARA_LOCK        = (PARA_SAFETY_LEVEL >= 2) ? 1 : 0;
  localparam LPARA_CTL         = (PARA_SAFETY_LEVEL == 1) ? 1 : 0;   // pointer parity + flag check (ASIL-B)
  localparam LPARA_PAR_W_W     = (PARA_SAFETY_LEVEL == 0) ? 0 : ((PARA_SAFETY_LEVEL == 1) ? LPARA_W_ENTRY_WD : 8);
  // R entry: the data come out of the ECC decoder late, so level 1 uses one parity bit per 16 bits (short XOR tree)
  localparam LPARA_PAR_W_R     = (PARA_SAFETY_LEVEL == 0) ? 0 : ((PARA_SAFETY_LEVEL == 1) ? 16 : 8);
  localparam LPARA_PAR_W_B     = (PARA_SAFETY_LEVEL == 0) ? 0 : ((PARA_SAFETY_LEVEL == 1) ? LPARA_B_ENTRY_WD : 8);
  localparam LPARA_PAR_W_AQ    = (PARA_SAFETY_LEVEL == 0) ? 0 : ((PARA_SAFETY_LEVEL == 1) ? LPARA_AQ_ENTRY_WD : 8);

  generate
    if (PARA_RMW_FAST != 0 && PARA_ECC_EN != 0) begin : g_bad_fast
      initial $error("PARA_RMW_FAST needs PARA_ECC_EN = 0 (ECC decode/encode would be in the merge-through path)");
    end
    if (PARA_SAFETY_LEVEL != 0 && PARA_ECC_GRAN > 32) begin : g_bad_safe_gran
      initial $error("PARA_SAFETY_LEVEL > 0 needs PARA_ECC_GRAN <= 32: wider code words exceed the 18-level path budget (19-20 levels measured)");
    end
    if (PARA_SAFETY_LEVEL != 0 && PARA_DATA_WD > 32) begin : g_bad_safe_wd
      initial $error("PARA_SAFETY_LEVEL > 0 needs PARA_DATA_WD <= 32: with 64-bit data the read-return path (decode, UE OR, late-bit INV copy) measured 18-19 levels at ASIL-D, no margin on the 18-level budget");
    end
    if (PARA_SAFETY_LEVEL != 0 && PARA_ECC_EN == 0) begin : g_bad_safe
      initial $error("PARA_SAFETY_LEVEL > 0 needs PARA_ECC_EN = 1");
    end
    if (PARA_SAFETY_LEVEL < 0 || PARA_SAFETY_LEVEL > 2) begin : g_bad_level
      initial $error("PARA_SAFETY_LEVEL must be 0, 1 or 2");
    end
    if (PARA_ECC_EN != 0 && (PARA_DATA_WD % PARA_ECC_GRAN != 0 || PARA_ECC_GRAN % 8 != 0)) begin : g_bad_gran
      initial $error("PARA_ECC_GRAN must divide PARA_DATA_WD and be a multiple of 8");
    end
    // m_vlsi_ecc_func.svh builds at most 128 columns (data bits + word address bits) and 10-bit syndromes
    if (PARA_ECC_EN != 0 && (PARA_ECC_GRAN > 64 || PARA_ECC_GRAN + PARA_SRAM_IDX_WD > 128)) begin : g_bad_gran_max
      $error("PARA_ECC_GRAN must be 8, 16, 32 or 64, and PARA_ECC_GRAN + PARA_SRAM_IDX_WD at most 128");
    end
    // the bank select uses $clog2(PARA_NUM_BANKS) address bits: other counts would drop accesses
    if (PARA_NUM_BANKS < 1 || (PARA_NUM_BANKS & (PARA_NUM_BANKS - 1)) != 0) begin : g_bad_banks
      $error("PARA_NUM_BANKS must be a power of 2 (1, 2, 4, ...)");
    end
  endgenerate

  // Safety detector wires
  logic       w_perr_axb_wr, w_perr_axb_rd;
  logic [3:0] w_perr_f;
  logic [3:0] w_lerr_f;
  logic [LPARA_R_PTR_WD:0] w_rcount;
  logic [LPARA_R_PTR_WD:0] w_cred;
  logic       w_perr_rmw;
  logic       w_lock_err;
  logic       w_dup_err;
  logic       w_perr_ret;
  logic       w_ecc_ue_pulse;

  // Head beats
  logic                    w_wh_valid;
  logic [PARA_ADDR_WD-1:0] w_wh_addr;
  logic [PARA_ID_WD-1:0]   w_wh_id;
  logic                    w_wh_last;
  logic [ PARA_LEN_WD-1:0] w_wh_cnt;      // used by the lockstep compare only
  logic                    w_wh_err;
  logic                    w_rh_valid;
  logic [PARA_ADDR_WD-1:0] w_rh_addr;
  logic [PARA_ID_WD-1:0]   w_rh_id;
  logic                    w_rh_last;
  logic [ PARA_LEN_WD-1:0] w_rh_cnt;      // used by the lockstep compare only
  logic                    w_rh_err;

  // FIFOs
  logic [LPARA_W_ENTRY_WD-1:0] w_wfifo_data_in, w_wfifo_data_out;
  logic                       w_wfifo_empty, w_wfifo_full, w_wfifo_push, w_wfifo_pop;
  logic [LPARA_R_ENTRY_WD-1:0] w_rfifo_data_in, w_rfifo_data_out;
  logic                       w_rfifo_empty, w_rfifo_push, w_rfifo_pop;
  logic [LPARA_B_ENTRY_WD-1:0] w_bfifo_data_in, w_bfifo_data_out;
  logic                       w_bfifo_empty, w_bfifo_full, w_bfifo_push, w_bfifo_pop;

  // Issue / arbitration
  logic                    w_req_write, w_req_read;
  logic                    w_arb_sel, w_arb_write_en;
  logic                    w_wr_grant, w_rmw_start, w_wr_commit, w_rd_issue;
  logic [LPARA_BANK_WD-1:0] w_bank_sel_wr, w_bank_sel_rd;

  // RMW
  logic                    w_ph_rd, w_ph_wr, w_rmw_wr_now, w_rmw_busy;
  logic                    w_wh_rmw;
  logic                    w_rmw_ue;
  logic                    reg_ue_acc;
  logic                    w_wr_err_b;

  // Read return
  logic                    w_rd_credit_ok;
  logic                    w_rd_pending;
  logic [PARA_DATA_WD-1:0] w_rd_data;
  logic [PARA_ID_WD-1:0]   w_rd_id;
  logic                    w_rd_last;
  logic                    w_rd_err;

  // Unpacked W fields
  logic [PARA_DATA_WD-1:0] w_wr_wdata;
  logic [LPARA_STRB_WD-1:0] w_wr_wstrb;
  logic                    w_wr_partial;
  logic                    w_wr_any;

  // AR channel as seen by the AR beat generator (after the optional queue)
  logic                    w_ar_valid;
  logic                    w_ar_ready;
  logic [PARA_ADDR_WD-1:0] w_ar_addr;
  logic [PARA_ID_WD-1:0]   w_ar_id;
  logic [PARA_LEN_WD-1:0]  w_ar_len;
  logic [2:0]              w_ar_size;
  logic [1:0]              w_ar_burst;

  // ============================================================================
  // AW / AR burst beat generators
  // ============================================================================
  m_vlsi_axbeat #(
      .PARA_ADDR_WD(PARA_ADDR_WD),
      .PARA_ID_WD  (PARA_ID_WD),
      .PARA_DATA_WD(PARA_DATA_WD),
      .PARA_LEN_WD (PARA_LEN_WD),
      .PARA_INC_WD (PARA_INC_WD),
      .PARA_PARITY (LPARA_PAR_EN)
  ) u_axbeat_wr (
      .i_clk    (i_clk),
      .i_rst_n  (i_rst_n),
      .i_axaddr (i_awaddr),
      .i_axvalid(i_awvalid),
      .o_axready(o_awready),
      .i_axburst(i_awburst),
      .i_axlen  (i_awlen),
      .i_axid   (i_awid),
      .i_axsize (i_awsize),
      .i_hadv   (w_wr_commit),
      .o_hvalid (w_wh_valid),
      .o_haddr  (w_wh_addr),
      .o_hid    (w_wh_id),
      .o_hlast  (w_wh_last),
      .o_hcnt   (w_wh_cnt),
      .o_herr   (w_wh_err),
      .o_perr   (w_perr_axb_wr)
  );

  // Optional AR transaction queue (one entry per burst)
  generate
    if (PARA_AR_QUEUE_DEPTH == 0) begin : g_ar_direct
      assign o_arready  = w_ar_ready;
      assign w_ar_valid = i_arvalid;
      assign w_ar_addr  = i_araddr;
      assign w_ar_id    = i_arid;
      assign w_ar_len   = i_arlen;
      assign w_ar_size  = i_arsize;
      assign w_ar_burst = i_arburst;
      // no queue, so no queue checker: the safety monitor must not see floating bits
      assign w_perr_f[3] = 1'b0;
      assign w_lerr_f[3] = 1'b0;
    end else begin : g_ar_queue
      logic                          aq_full;
      logic                          aq_empty;
      logic [LPARA_AQ_ENTRY_WD-1:0]  aq_out;

      m_vlsi_fifo #(
          .PARA_DATA_WD(LPARA_AQ_ENTRY_WD),
          .PARA_DEPTH  (LPARA_AQ_PTR_WD),
          .PARA_PAR_W  (LPARA_PAR_W_AQ),
          .PARA_LOCK   (LPARA_LOCK),
          .PARA_CTL    (LPARA_CTL)
      ) u_arq (
          .i_clk     (i_clk),
          .i_rst_n   (i_rst_n),
          .i_data    ({i_araddr, i_arid, i_arlen, i_arsize, i_arburst}),
          .i_push    (i_arvalid & ~aq_full),
          .i_pop     (w_ar_valid & w_ar_ready),
          .o_data_out(aq_out),
          .o_empty   (aq_empty),
          .o_full    (aq_full),
          .o_count   (),
          .o_perr    (w_perr_f[3]),
          .o_lerr    (w_lerr_f[3])
      );

      assign o_arready  = ~aq_full;
      assign w_ar_valid = ~aq_empty;
      assign {w_ar_addr, w_ar_id, w_ar_len, w_ar_size, w_ar_burst} = aq_out;
    end
  endgenerate

  m_vlsi_axbeat #(
      .PARA_ADDR_WD(PARA_ADDR_WD),
      .PARA_ID_WD  (PARA_ID_WD),
      .PARA_DATA_WD(PARA_DATA_WD),
      .PARA_LEN_WD (PARA_LEN_WD),
      .PARA_INC_WD (PARA_INC_WD),
      .PARA_PARITY (LPARA_PAR_EN)
  ) u_axbeat_rd (
      .i_clk    (i_clk),
      .i_rst_n  (i_rst_n),
      .i_axaddr (w_ar_addr),
      .i_axvalid(w_ar_valid),
      .o_axready(w_ar_ready),
      .i_axburst(w_ar_burst),
      .i_axlen  (w_ar_len),
      .i_axid   (w_ar_id),
      .i_axsize (w_ar_size),
      .i_hadv   (w_rd_issue),
      .o_hvalid (w_rh_valid),
      .o_haddr  (w_rh_addr),
      .o_hid    (w_rh_id),
      .o_hlast  (w_rh_last),
      .o_hcnt   (w_rh_cnt),
      .o_herr   (w_rh_err),
      .o_perr   (w_perr_axb_rd)
  );

  // ============================================================================
  // W / R / B FIFOs
  // ============================================================================
  m_vlsi_fifo #(
      .PARA_DATA_WD(LPARA_W_ENTRY_WD),
      .PARA_DEPTH  (LPARA_W_PTR_WD),
      .PARA_PAR_W  (LPARA_PAR_W_W),
      .PARA_LOCK   (LPARA_LOCK),
          .PARA_CTL    (LPARA_CTL)
  ) u_wfifo (
      .i_clk     (i_clk),
      .i_rst_n   (i_rst_n),
      .i_data    (w_wfifo_data_in),
      .i_push    (w_wfifo_push),
      .i_pop     (w_wfifo_pop),
      .o_data_out(w_wfifo_data_out),
      .o_empty   (w_wfifo_empty),
      .o_full    (w_wfifo_full),
      .o_count   (),
      .o_perr    (w_perr_f[0]),
      .o_lerr    (w_lerr_f[0])
  );

  m_vlsi_fifo #(
      .PARA_DATA_WD(LPARA_R_ENTRY_WD),
      .PARA_DEPTH  (LPARA_R_PTR_WD),
      .PARA_PAR_W  (LPARA_PAR_W_R),
      .PARA_LOCK   (LPARA_LOCK),
          .PARA_CTL    (LPARA_CTL),
      .PARA_LATE_BIT(PARA_DATA_WD + 1)           // the err flag of {id, err, data, last} comes from the ECC decode
  ) u_rfifo (
      .i_clk     (i_clk),
      .i_rst_n   (i_rst_n),
      .i_data    (w_rfifo_data_in),
      .i_push    (w_rfifo_push),
      .i_pop     (w_rfifo_pop),
      .o_data_out(w_rfifo_data_out),
      .o_empty   (w_rfifo_empty),
      .o_full    (),              // never full: the read credit limits the entries in flight
      .o_count   (w_rcount),
      .o_perr    (w_perr_f[1]),
      .o_lerr    (w_lerr_f[1])
  );

  m_vlsi_fifo #(
      .PARA_DATA_WD(LPARA_B_ENTRY_WD),
      .PARA_DEPTH  (LPARA_B_PTR_WD),
      .PARA_PAR_W  (LPARA_PAR_W_B),
      .PARA_LOCK   (LPARA_LOCK),
          .PARA_CTL    (LPARA_CTL)
  ) u_bfifo (
      .i_clk     (i_clk),
      .i_rst_n   (i_rst_n),
      .i_data    (w_bfifo_data_in),
      .i_push    (w_bfifo_push),
      .i_pop     (w_bfifo_pop),
      .o_data_out(w_bfifo_data_out),
      .o_empty   (w_bfifo_empty),
      .o_full    (w_bfifo_full),
      .o_count   (),
      .o_perr    (w_perr_f[2]),
      .o_lerr    (w_lerr_f[2])
  );

  // FIFO strobes
  assign o_wready      = ~w_wfifo_full;
  assign w_wfifo_push  = i_wvalid & ~w_wfifo_full;
  assign w_wfifo_pop   = w_wr_commit;
  assign w_bfifo_push  = w_wr_commit & w_wh_last;
  assign w_bfifo_pop   = i_bready & ~w_bfifo_empty;
  assign w_rfifo_push  = w_rd_pending;          // a credit guarantees room (never full here)
  assign w_rfifo_pop   = i_rready & ~w_rfifo_empty;

  // An uncorrectable word met by an RMW read is reported in the BRESP of the burst
  always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_ue_acc
    if (!i_rst_n) begin
      reg_ue_acc <= 1'b0;
    end else if (w_bfifo_push) begin
      reg_ue_acc <= 1'b0;
    end else if (w_rmw_ue) begin
      reg_ue_acc <= 1'b1;
    end
  end

  // The accumulator decides the BRESP of the burst, so with a safety level it has a complementary copy; a
  // flop upset breaks the complement and is reported on source bit 3 (RMW state) one cycle later.
  logic w_perr_ue_acc;
  generate
    if (PARA_SAFETY_LEVEL >= 1) begin : g_ue_chk
      logic reg_ue_accn, reg_ue_mm;
      logic w_ue_acc_nx, w_ue_acc_nx_n;
      assign w_ue_acc_nx = ~w_bfifo_push & (reg_ue_acc | w_rmw_ue);      // next value of reg_ue_acc
      (* keep_hierarchy = "yes", dont_touch = "true" *)
      VLSIT_CELL_INV u_inv_ue (.I(w_ue_acc_nx), .ZN(w_ue_acc_nx_n));
      always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_ue_accn
        if (!i_rst_n) begin
          reg_ue_accn <= 1'b1;
          reg_ue_mm   <= 1'b0;
        end else begin
          reg_ue_mm <= ~(reg_ue_acc ^ reg_ue_accn);
          reg_ue_accn <= w_ue_acc_nx_n;
        end
      end
      assign w_perr_ue_acc = reg_ue_mm;
    end else begin : g_no_ue_chk
      assign w_perr_ue_acc = 1'b0;
    end
  endgenerate

  assign w_wr_err_b = w_wh_err | reg_ue_acc | w_rmw_ue;
  assign w_wh_rmw   = w_wr_partial & ~w_wh_err;

  // ============================================================================
  // Pack / unpack
  // ============================================================================
  m_vlsi_axi_fifopack #(
      .PARA_DATA_WD(PARA_DATA_WD),
      .PARA_ID_WD  (PARA_ID_WD),
      .PARA_MGW    (LPARA_MGW)
  ) u_fifopack (
      .i_wdata          (i_wdata),
      .i_wstrb          (i_wstrb),
      .i_wfifo_data_out (w_wfifo_data_out),
      .o_wfifo_data_in  (w_wfifo_data_in),
      .o_wr_wdata       (w_wr_wdata),
      .o_wr_wstrb       (w_wr_wstrb),
      .o_wr_partial     (w_wr_partial),
      .o_wr_any         (w_wr_any),
      .i_rd_data        (w_rd_data),
      .i_rd_id          (w_rd_id),
      .i_rd_last        (w_rd_last),
      .i_rd_err         (w_rd_err),
      .i_rfifo_data_out (w_rfifo_data_out),
      .i_rfifo_empty    (w_rfifo_empty),
      .o_rfifo_data_in  (w_rfifo_data_in),
      .o_rid            (o_rid),
      .o_rdata          (o_rdata),
      .o_rresp          (o_rresp),
      .o_rvalid         (o_rvalid),
      .o_rlast          (o_rlast),
      .i_wr_id          (w_wh_id),
      .i_wr_err         (w_wr_err_b),
      .i_bfifo_data_out (w_bfifo_data_out),
      .i_bfifo_empty    (w_bfifo_empty),
      .o_bfifo_data_in  (w_bfifo_data_in),
      .o_bid            (o_bid),
      .o_bresp          (o_bresp),
      .o_bvalid         (o_bvalid)
  );

  // ============================================================================
  // RMW phase control, request / bank hash / arbitration
  // ============================================================================
  m_vlsi_rmw_ctl #(
      .PARA_RMW_FAST(PARA_RMW_FAST),
      .PARA_SAFE    (PARA_SAFETY_LEVEL >= 1 ? 1 : 0)
  ) u_rmw_ctl (
      .i_clk      (i_clk),
      .i_rst_n    (i_rst_n),
      .i_rmw_start(w_rmw_start),
      .o_ph_rd    (w_ph_rd),
      .o_ph_wr    (w_ph_wr),
      .o_wr_now   (w_rmw_wr_now),
      .o_busy     (w_rmw_busy),
      .o_perr     (w_perr_rmw)
  );

  m_vlsi_bank_arb #(
      .PARA_ADDR_WD  (PARA_ADDR_WD),
      .PARA_DATA_WD  (PARA_DATA_WD),
      .PARA_NUM_BANKS(PARA_NUM_BANKS)
  ) u_bank_arb (
      .i_wh_valid     (w_wh_valid),
      .i_wh_last      (w_wh_last),
      .i_wh_addr      (w_wh_addr),
      .i_wh_rmw       (w_wh_rmw),
      .i_rh_valid     (w_rh_valid),
      .i_rh_addr      (w_rh_addr),
      .i_wfifo_empty  (w_wfifo_empty),
      .i_bfifo_full   (w_bfifo_full),
      .i_rd_credit_ok (w_rd_credit_ok),
      .i_rmw_busy     (w_rmw_busy),
      .i_rmw_wr_now   (w_rmw_wr_now),
      .i_arb_sel      (w_arb_sel),
      .i_arb_write_en (w_arb_write_en),
      .o_req_write    (w_req_write),
      .o_req_read     (w_req_read),
      .o_bank_sel_wr  (w_bank_sel_wr),
      .o_bank_sel_rd  (w_bank_sel_rd),
      .o_wr_grant     (w_wr_grant),
      .o_rmw_start    (w_rmw_start),
      .o_wr_commit    (w_wr_commit),
      .o_rd_issue     (w_rd_issue)
  );

  m_vlsi_arbiter u_arbiter (
      .i_clk         (i_clk),
      .i_rst_n       (i_rst_n),
      .i_req_write   (w_req_write),
      .i_req_read    (w_req_read),
      .o_arb_sel     (w_arb_sel),
      .o_arb_write_en(w_arb_write_en)
  );

  // ============================================================================
  // SRAM control, read return (ECC), RMW merge, read credit
  // ============================================================================
  m_vlsi_sram_ctrl #(
      .PARA_DATA_WD  (PARA_DATA_WD),
      .PARA_ADDR_WD  (PARA_ADDR_WD),
      .PARA_ID_WD    (PARA_ID_WD),
      .PARA_NUM_BANKS(PARA_NUM_BANKS),
      .PARA_R_PTR_WD (LPARA_R_PTR_WD),
      .PARA_ECC_EN   (PARA_ECC_EN),
      .PARA_ECC_GRAN (PARA_ECC_GRAN),
      .PARA_NG       (LPARA_NG),
      .PARA_CB       (LPARA_CB),
      .PARA_IDX_WD   (PARA_SRAM_IDX_WD),
      .PARA_MGW      (LPARA_MGW),
      .PARA_RMW_FAST (PARA_RMW_FAST),
      .PARA_DUP      (LPARA_LOCK),
      .PARA_SAFE     (PARA_SAFETY_LEVEL >= 1 ? 1 : 0)
  ) u_sram_ctrl (
      .i_clk           (i_clk),
      .i_rst_n         (i_rst_n),
      .i_wr_commit     (w_wr_commit),
      .i_rmw_start     (w_rmw_start),
      .i_rmw_wr_now    (w_rmw_wr_now),
      .i_ph_rd         (w_ph_rd),
      .i_rd_issue      (w_rd_issue),
      .i_bank_sel_wr   (w_bank_sel_wr),
      .i_bank_sel_rd   (w_bank_sel_rd),
      .i_wr_addr       (w_wh_addr),
      .i_wr_err        (w_wh_err),
      .i_wr_any        (w_wr_any),
      .i_wr_wdata      (w_wr_wdata),
      .i_wr_wstrb      (w_wr_wstrb),
      .i_rd_addr       (w_rh_addr),
      .i_rd_id         (w_rh_id),
      .i_rd_last       (w_rh_last),
      .i_rd_err        (w_rh_err),
      .i_rfifo_pop     (w_rfifo_pop),
      .o_sram_addr     (o_sram_addr),
      .o_sram_wdata    (o_sram_wdata),
      .o_sram_wstrb    (o_sram_wstrb),
      .o_sram_we       (o_sram_we),
      .o_sram_oe       (o_sram_oe),
      .i_sram_rdata    (i_sram_rdata),
      .o_rd_credit_ok  (w_rd_credit_ok),
      .o_rd_pending    (w_rd_pending),
      .o_rd_data       (w_rd_data),
      .o_rd_id         (w_rd_id),
      .o_rd_last       (w_rd_last),
      .o_rd_err        (w_rd_err),
      .o_rmw_ue        (w_rmw_ue),
      .o_ecc_ce        (o_safe_ce),
      .o_ecc_ue        (w_ecc_ue_pulse),
      .o_cred          (w_cred),
      .o_dup_err       (w_dup_err),
      .o_ret_perr      (w_perr_ret)
  );

  assign o_safe_ue = w_ecc_ue_pulse;

  // ============================================================================
  // Safety: lockstep copies (level 2) and the monitor (level >= 1)
  // ============================================================================
  generate
    if (LPARA_LOCK != 0) begin : g_lock
      // Shadow copy of the whole control chain, same inputs. The instances keep their hierarchy so that the
      // copies are not merged with the main logic (the back-end must treat them as dont_touch).
      logic                    s_wh_valid, s_wh_last, s_wh_err, s_rh_valid, s_rh_last, s_rh_err;
      logic [PARA_ADDR_WD-1:0] s_wh_addr, s_rh_addr;
      logic [PARA_ID_WD-1:0]   s_wh_id, s_rh_id;
      logic [PARA_LEN_WD-1:0]  s_wh_cnt, s_rh_cnt;
      logic                    s_awready, s_arready;
      logic                    s_req_write, s_req_read, s_arb_sel, s_arb_write_en;
      logic [LPARA_BANK_WD-1:0] s_bank_wr, s_bank_rd;
      logic                    s_wr_grant, s_rmw_start, s_wr_commit, s_rd_issue;
      logic                    s_ph_rd, s_ph_wr, s_wr_now, s_busy, s_perr_unused;
      logic                    s_perr_wr_unused, s_perr_rd_unused;
      (* keep *) logic [LPARA_R_PTR_WD:0] reg_cred_s;
      logic [15:0]             reg_mm_c;
      logic                    reg_mm_wr, reg_mm_rd, reg_mm_cred;

      (* keep_hierarchy = "yes", dont_touch = "true" *)
      m_vlsi_axbeat #(
          .PARA_ADDR_WD(PARA_ADDR_WD), .PARA_ID_WD(PARA_ID_WD), .PARA_DATA_WD(PARA_DATA_WD),
          .PARA_LEN_WD(PARA_LEN_WD), .PARA_INC_WD(PARA_INC_WD), .PARA_PARITY(0)
      ) u_axbeat_wr_s (
          .i_clk(i_clk), .i_rst_n(i_rst_n),
          .i_axaddr(i_awaddr), .i_axvalid(i_awvalid), .o_axready(s_awready),
          .i_axburst(i_awburst), .i_axlen(i_awlen), .i_axid(i_awid), .i_axsize(i_awsize),
          .i_hadv(s_wr_commit), .o_hvalid(s_wh_valid), .o_haddr(s_wh_addr), .o_hid(s_wh_id),
          .o_hlast(s_wh_last), .o_hcnt(s_wh_cnt), .o_herr(s_wh_err), .o_perr(s_perr_wr_unused)
      );
      (* keep_hierarchy = "yes", dont_touch = "true" *)
      m_vlsi_axbeat #(
          .PARA_ADDR_WD(PARA_ADDR_WD), .PARA_ID_WD(PARA_ID_WD), .PARA_DATA_WD(PARA_DATA_WD),
          .PARA_LEN_WD(PARA_LEN_WD), .PARA_INC_WD(PARA_INC_WD), .PARA_PARITY(0)
      ) u_axbeat_rd_s (
          .i_clk(i_clk), .i_rst_n(i_rst_n),
          .i_axaddr(w_ar_addr), .i_axvalid(w_ar_valid), .o_axready(s_arready),
          .i_axburst(w_ar_burst), .i_axlen(w_ar_len), .i_axid(w_ar_id), .i_axsize(w_ar_size),
          .i_hadv(s_rd_issue), .o_hvalid(s_rh_valid), .o_haddr(s_rh_addr), .o_hid(s_rh_id),
          .o_hlast(s_rh_last), .o_hcnt(s_rh_cnt), .o_herr(s_rh_err), .o_perr(s_perr_rd_unused)
      );
      (* keep_hierarchy = "yes", dont_touch = "true" *)
      m_vlsi_rmw_ctl #(.PARA_RMW_FAST(PARA_RMW_FAST)) u_rmw_ctl_s (
          .i_clk(i_clk), .i_rst_n(i_rst_n), .i_rmw_start(s_rmw_start),
          .o_ph_rd(s_ph_rd), .o_ph_wr(s_ph_wr), .o_wr_now(s_wr_now), .o_busy(s_busy), .o_perr(s_perr_unused)
      );
      (* keep_hierarchy = "yes", dont_touch = "true" *)
      m_vlsi_bank_arb #(
          .PARA_ADDR_WD(PARA_ADDR_WD), .PARA_DATA_WD(PARA_DATA_WD), .PARA_NUM_BANKS(PARA_NUM_BANKS)
      ) u_bank_arb_s (
          .i_wh_valid(s_wh_valid), .i_wh_last(s_wh_last), .i_wh_addr(s_wh_addr), .i_wh_rmw(w_wh_rmw),
          .i_rh_valid(s_rh_valid), .i_rh_addr(s_rh_addr),
          .i_wfifo_empty(w_wfifo_empty), .i_bfifo_full(w_bfifo_full), .i_rd_credit_ok(w_rd_credit_ok),
          .i_rmw_busy(s_busy), .i_rmw_wr_now(s_wr_now),
          .i_arb_sel(s_arb_sel), .i_arb_write_en(s_arb_write_en),
          .o_req_write(s_req_write), .o_req_read(s_req_read),
          .o_bank_sel_wr(s_bank_wr), .o_bank_sel_rd(s_bank_rd),
          .o_wr_grant(s_wr_grant), .o_rmw_start(s_rmw_start), .o_wr_commit(s_wr_commit), .o_rd_issue(s_rd_issue)
      );
      (* keep_hierarchy = "yes", dont_touch = "true" *)
      m_vlsi_arbiter u_arbiter_s (
          .i_clk(i_clk), .i_rst_n(i_rst_n), .i_req_write(s_req_write), .i_req_read(s_req_read),
          .o_arb_sel(s_arb_sel), .o_arb_write_en(s_arb_write_en)
      );

      // shadow read credit counter (same events as the main counter)
      always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_cred_s
        if (!i_rst_n) begin
          reg_cred_s <= {1'b1, {LPARA_R_PTR_WD{1'b0}}};
        end else begin
          case ({w_rd_issue, w_rfifo_pop})
            2'b10:   reg_cred_s <= reg_cred_s - 1'b1;
            2'b01:   reg_cred_s <= reg_cred_s + 1'b1;
            default: reg_cred_s <= reg_cred_s;
          endcase
        end
      end

      // registered comparison: state of the heads (flops) and one flop per control output.
      // The head payload flops have no reset (m_vlsi_axbeat): main and shadow power up with unrelated values,
      // so the payload and the bank selects derived from it are compared only while the head is valid.
      always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_mm
        if (!i_rst_n) begin
          reg_mm_c    <= '0;
          reg_mm_wr   <= 1'b0;
          reg_mm_rd   <= 1'b0;
          reg_mm_cred <= 1'b0;
        end else begin
          reg_mm_wr   <= (w_wh_valid != s_wh_valid) |
                         (w_wh_valid & ({w_wh_addr, w_wh_id, w_wh_cnt, w_wh_last, w_wh_err} !=
                                        {s_wh_addr, s_wh_id, s_wh_cnt, s_wh_last, s_wh_err}));
          reg_mm_rd   <= (w_rh_valid != s_rh_valid) |
                         (w_rh_valid & ({w_rh_addr, w_rh_id, w_rh_cnt, w_rh_last, w_rh_err} !=
                                        {s_rh_addr, s_rh_id, s_rh_cnt, s_rh_last, s_rh_err}));
          reg_mm_cred <= (reg_cred_s != w_cred);
          reg_mm_c[0]  <= (o_awready != s_awready);
          reg_mm_c[1]  <= (w_ar_ready != s_arready);
          reg_mm_c[2]  <= (w_req_write != s_req_write);
          reg_mm_c[3]  <= (w_req_read != s_req_read);
          reg_mm_c[4]  <= (w_arb_sel != s_arb_sel);
          reg_mm_c[5]  <= (w_arb_write_en != s_arb_write_en);
          reg_mm_c[6]  <= (w_wr_grant != s_wr_grant);
          reg_mm_c[7]  <= (w_rmw_start != s_rmw_start);
          reg_mm_c[8]  <= (w_wr_commit != s_wr_commit);
          reg_mm_c[9]  <= (w_rd_issue != s_rd_issue);
          reg_mm_c[10] <= w_wh_valid & (w_bank_sel_wr != s_bank_wr);
          reg_mm_c[11] <= w_rh_valid & (w_bank_sel_rd != s_bank_rd);
          reg_mm_c[12] <= (w_ph_rd != s_ph_rd);
          reg_mm_c[13] <= (w_ph_wr != s_ph_wr);
          reg_mm_c[14] <= (w_rmw_wr_now != s_wr_now);
          reg_mm_c[15] <= (w_rmw_busy != s_busy);
        end
      end

      assign w_lock_err = reg_mm_wr | reg_mm_rd | reg_mm_cred | (|reg_mm_c) | (|w_lerr_f);
    end else begin : g_nolock
      assign w_lock_err = 1'b0;
    end

    if (PARA_SAFETY_LEVEL >= 1) begin : g_mon
      m_vlsi_safe_mon #(
          .PARA_R_PTR_WD(LPARA_R_PTR_WD),
          .PARA_TMO     (PARA_SAFE_TMO),
          .PARA_LEVEL   (PARA_SAFETY_LEVEL)
      ) u_safe_mon (
          .i_clk      (i_clk),
          .i_rst_n    (i_rst_n),
          .i_ecc_ue   (w_ecc_ue_pulse),
          .i_fifo_perr((|w_perr_f) | (LPARA_CTL != 0 ? (|w_lerr_f) : 1'b0)),
          .i_axb_perr (w_perr_axb_wr | w_perr_axb_rd),
          .i_rmw_perr (w_perr_rmw | w_perr_ue_acc | w_perr_ret),
          .i_lock_err (w_lock_err),
          .i_dup_err  (w_dup_err),
          .i_cred     (w_cred),
          .i_rcount   (w_rcount),
          .i_rpend    (w_rd_pending),
          .i_req      (w_req_write | w_req_read),
          .i_progress (w_wr_grant | w_rd_issue | w_rmw_wr_now),
          .o_flt      (o_safe_flt),
          .o_src      (o_safe_src)
      );
    end else begin : g_nomon
      assign o_safe_flt = 1'b0;
      assign o_safe_src = 8'd0;
    end
  endgenerate


endmodule : m_vlsi_axi4_sram
