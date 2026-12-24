`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_axi4_sram
//Function: AXI4 to SRAM Bridge Top-Level (optimized, see ../REVIEW.md)
//Port list is identical to AXI_SRAM_2ND, so it is a drop-in replacement.
//
//Structure change vs AXI_SRAM_2ND:
//  AW -> m_vlsi_axbeat (head beat) ----+
//  W  -> W FIFO ----------------------+--> bank_arb/arbiter --> SRAM bank(s)
//  AR -> m_vlsi_axbeat (head beat) ----+          |
//  B  <- B FIFO <--------------------------------+
//  R  <- R FIFO <-- read pipeline (credit controlled) <-- SRAM read data
//  The AW/AR beat FIFOs, m_vlsi_axfsm and the m_vlsi_sram_misc wrapper are gone.
//--------------------------------------

module m_vlsi_axi4_sram #(
    parameter PARA_DATA_WD    = 32,
    parameter PARA_ADDR_WD    = 32,
    parameter PARA_ID_WD      = 4,
    parameter PARA_LEN_WD     = 8,
    // Default depth of the W, R and B FIFOs (power of 2). The AW/AR beat FIFOs
    // of 2ND no longer exist, so it only sets these three.
    parameter PARA_FIFO_DEPTH = 8,
    // Number of parallel SRAM banks (power of 2).
    parameter PARA_NUM_BANKS  = 1,
    // Per-FIFO depth overrides. The R FIFO needs >= 4 entries for 1 beat/cycle reads.
    parameter PARA_WFIFO_DEPTH = PARA_FIFO_DEPTH,
    parameter PARA_RFIFO_DEPTH = PARA_FIFO_DEPTH,
    parameter PARA_BFIFO_DEPTH = PARA_FIFO_DEPTH,
    // Address bits that may change inside a burst (AXI4: 4 KB -> 12).
    parameter PARA_INC_WD     = 12,
    // AR transaction queue: number of AR descriptors (one entry per burst, not
    // per beat) that wait in front of the AR beat generator. The outstanding AR
    // capacity then counts transactions, independent of the burst length (the
    // capacity is this depth + 2). Rounded up to a power of 2, minimum 2.
    // 0 = no queue: the generator's head register is the only AR storage, the
    // outstanding AR count follows from the R FIFO and the burst length, and the
    // read latency is 1 cycle shorter (smallest area, see REVIEW.md).
    parameter PARA_AR_QUEUE_DEPTH = 4,
    localparam LPARA_STRB_WD   = PARA_DATA_WD / 8
) (
    // ============================================================================
    // Global Signals
    // ============================================================================
    input logic i_clk,
    input logic i_rst_n,

    // ============================================================================
    // AXI Write Address Channel (AW)
    // ============================================================================
    input  logic [PARA_ADDR_WD-1:0] i_awaddr,
    input  logic                    i_awvalid,
    output logic                    o_awready,
    input  logic [             1:0] i_awburst,
    input  logic [ PARA_LEN_WD-1:0] i_awlen,
    input  logic [  PARA_ID_WD-1:0] i_awid,
    input  logic [             2:0] i_awsize,

    // ============================================================================
    // AXI Write Data Channel (W)
    // ============================================================================
    input  logic [PARA_DATA_WD-1:0] i_wdata,
    input  logic [LPARA_STRB_WD-1:0] i_wstrb,
    input  logic                    i_wvalid,
    output logic                    o_wready,
    input  logic                    i_wlast,

    // ============================================================================
    // AXI Write Response Channel (B)
    // ============================================================================
    output logic [PARA_ID_WD-1:0] o_bid,
    output logic [           1:0] o_bresp,
    output logic                  o_bvalid,
    input  logic                  i_bready,

    // ============================================================================
    // AXI Read Address Channel (AR)
    // ============================================================================
    input  logic [PARA_ADDR_WD-1:0] i_araddr,
    input  logic                    i_arvalid,
    output logic                    o_arready,
    input  logic [             1:0] i_arburst,
    input  logic [ PARA_LEN_WD-1:0] i_arlen,
    input  logic [  PARA_ID_WD-1:0] i_arid,
    input  logic [             2:0] i_arsize,

    // ============================================================================
    // AXI Read Data Channel (R)
    // ============================================================================
    output logic [  PARA_ID_WD-1:0] o_rid,
    output logic [PARA_DATA_WD-1:0] o_rdata,
    output logic [             1:0] o_rresp,
    output logic                    o_rvalid,
    output logic                    o_rlast,
    input  logic                    i_rready,

    // ============================================================================
    // SRAM Interface -- one set of signals per bank
    // ============================================================================
    output logic [PARA_NUM_BANKS-1:0][PARA_ADDR_WD-1:0] o_sram_addr,
    output logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0] o_sram_wdata,
    output logic [PARA_NUM_BANKS-1:0][LPARA_STRB_WD-1:0] o_sram_wstrb,
    output logic [PARA_NUM_BANKS-1:0]                   o_sram_we,
    output logic [PARA_NUM_BANKS-1:0]                   o_sram_oe,
    input  logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0] i_sram_rdata
);

  // log2 of each FIFO depth (minimum 1)
  localparam LPARA_W_PTR_WD = (PARA_WFIFO_DEPTH <= 2) ? 1 : $clog2(PARA_WFIFO_DEPTH);
  localparam LPARA_R_PTR_WD = (PARA_RFIFO_DEPTH <= 2) ? 1 : $clog2(PARA_RFIFO_DEPTH);
  localparam LPARA_B_PTR_WD = (PARA_BFIFO_DEPTH <= 2) ? 1 : $clog2(PARA_BFIFO_DEPTH);
  localparam LPARA_BANK_WD  = (PARA_NUM_BANKS <= 1) ? 1 : $clog2(PARA_NUM_BANKS);
  localparam LPARA_AQ_PTR_WD = (PARA_AR_QUEUE_DEPTH <= 2) ? 1 : $clog2(PARA_AR_QUEUE_DEPTH);

  // AR descriptor: {addr, id, len, size, burst}
  localparam LPARA_AQ_ENTRY_WD = PARA_ADDR_WD + PARA_ID_WD + PARA_LEN_WD + 5;
  localparam LPARA_W_ENTRY_WD = PARA_DATA_WD + LPARA_STRB_WD;       // {wstrb, wdata}
  localparam LPARA_R_ENTRY_WD = PARA_DATA_WD + PARA_ID_WD + 2;     // {id, err, data, last}
  localparam LPARA_B_ENTRY_WD = PARA_ID_WD + 1;                    // {id, err}

  // The bank select uses $clog2(PARA_NUM_BANKS) address bits: a count that is not a power of 2 would
  // drop the accesses whose select has no bank.
  generate
    if (PARA_NUM_BANKS < 1 || (PARA_NUM_BANKS & (PARA_NUM_BANKS - 1)) != 0) begin : g_bad_banks
      $error("PARA_NUM_BANKS must be a power of 2 (1, 2, 4, ...)");
    end
  endgenerate

  // Head beats
  logic                    w_wh_valid;
  logic [PARA_ADDR_WD-1:0] w_wh_addr;
  logic [PARA_ID_WD-1:0]   w_wh_id;
  logic                    w_wh_last;
  logic                    w_wh_err;
  logic                    w_rh_valid;
  logic [PARA_ADDR_WD-1:0] w_rh_addr;
  logic [PARA_ID_WD-1:0]   w_rh_id;
  logic                    w_rh_last;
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
  logic                    w_wr_issue, w_rd_issue;
  logic [LPARA_BANK_WD-1:0] w_bank_sel_wr, w_bank_sel_rd;

  // Read pipeline / credit
  logic                    w_rd_credit_ok;
  logic                    w_reg_rd_pending;
  logic [PARA_ID_WD-1:0]   w_reg_rd_id_d;
  logic                    w_reg_rd_last_d;
  logic                    w_reg_rd_err_d;
  logic [LPARA_BANK_WD-1:0] w_reg_rd_bank_d;

  // AR channel as seen by the AR beat generator (after the optional queue)
  logic                    w_ar_valid;
  logic                    w_ar_ready;
  logic [PARA_ADDR_WD-1:0] w_ar_addr;
  logic [PARA_ID_WD-1:0]   w_ar_id;
  logic [PARA_LEN_WD-1:0]  w_ar_len;
  logic [2:0]              w_ar_size;
  logic [1:0]              w_ar_burst;

  // Unpacked W fields
  logic [PARA_DATA_WD-1:0] w_wr_wdata;
  logic [LPARA_STRB_WD-1:0] w_wr_wstrb;

  // ============================================================================
  // AW / AR burst beat generators
  // ============================================================================
  m_vlsi_axbeat #(
      .PARA_ADDR_WD(PARA_ADDR_WD),
      .PARA_ID_WD  (PARA_ID_WD),
      .PARA_DATA_WD(PARA_DATA_WD),
      .PARA_LEN_WD (PARA_LEN_WD),
      .PARA_INC_WD (PARA_INC_WD)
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
      .i_hadv   (w_wr_issue),
      .o_hvalid (w_wh_valid),
      .o_haddr  (w_wh_addr),
      .o_hid    (w_wh_id),
      .o_hlast  (w_wh_last),
      .o_herr   (w_wh_err)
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
    end else begin : g_ar_queue
      logic                          aq_full;
      logic                          aq_empty;
      logic [LPARA_AQ_ENTRY_WD-1:0]  aq_out;

      m_vlsi_fifo #(
          .PARA_DATA_WD(LPARA_AQ_ENTRY_WD),
          .PARA_DEPTH  (LPARA_AQ_PTR_WD)
      ) u_arq (
          .i_clk     (i_clk),
          .i_rst_n   (i_rst_n),
          .i_data    ({i_araddr, i_arid, i_arlen, i_arsize, i_arburst}),
          .i_push    (i_arvalid & ~aq_full),
          .i_pop     (w_ar_valid & w_ar_ready),
          .o_data_out(aq_out),
          .o_empty   (aq_empty),
          .o_full    (aq_full)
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
      .PARA_INC_WD (PARA_INC_WD)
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
      .o_herr   (w_rh_err)
  );

  // ============================================================================
  // W / R / B FIFOs
  // ============================================================================
  m_vlsi_fifo #(
      .PARA_DATA_WD(LPARA_W_ENTRY_WD),
      .PARA_DEPTH  (LPARA_W_PTR_WD)
  ) u_wfifo (
      .i_clk     (i_clk),
      .i_rst_n   (i_rst_n),
      .i_data    (w_wfifo_data_in),
      .i_push    (w_wfifo_push),
      .i_pop     (w_wfifo_pop),
      .o_data_out(w_wfifo_data_out),
      .o_empty   (w_wfifo_empty),
      .o_full    (w_wfifo_full)
  );

  m_vlsi_fifo #(
      .PARA_DATA_WD(LPARA_R_ENTRY_WD),
      .PARA_DEPTH  (LPARA_R_PTR_WD)
  ) u_rfifo (
      .i_clk     (i_clk),
      .i_rst_n   (i_rst_n),
      .i_data    (w_rfifo_data_in),
      .i_push    (w_rfifo_push),
      .i_pop     (w_rfifo_pop),
      .o_data_out(w_rfifo_data_out),
      .o_empty   (w_rfifo_empty),
      .o_full    ()               // never full: the read credit limits the entries in flight
  );

  m_vlsi_fifo #(
      .PARA_DATA_WD(LPARA_B_ENTRY_WD),
      .PARA_DEPTH  (LPARA_B_PTR_WD)
  ) u_bfifo (
      .i_clk     (i_clk),
      .i_rst_n   (i_rst_n),
      .i_data    (w_bfifo_data_in),
      .i_push    (w_bfifo_push),
      .i_pop     (w_bfifo_pop),
      .o_data_out(w_bfifo_data_out),
      .o_empty   (w_bfifo_empty),
      .o_full    (w_bfifo_full)
  );

  // FIFO strobes
  assign o_wready      = ~w_wfifo_full;
  assign w_wfifo_push  = i_wvalid & ~w_wfifo_full;
  assign w_wfifo_pop   = w_wr_issue;
  assign w_bfifo_push  = w_wr_issue & w_wh_last;
  assign w_bfifo_pop   = i_bready & ~w_bfifo_empty;
  assign w_rfifo_push  = w_reg_rd_pending;      // a credit guarantees room (never full here)
  assign w_rfifo_pop   = i_rready & ~w_rfifo_empty;

  // ============================================================================
  // Pack / unpack
  // ============================================================================
  m_vlsi_axi_fifopack #(
      .PARA_DATA_WD  (PARA_DATA_WD),
      .PARA_ID_WD    (PARA_ID_WD),
      .PARA_NUM_BANKS(PARA_NUM_BANKS)
  ) u_fifopack (
      .i_wdata          (i_wdata),
      .i_wstrb          (i_wstrb),
      .i_wfifo_data_out (w_wfifo_data_out),
      .o_wfifo_data_in  (w_wfifo_data_in),
      .o_wr_wdata       (w_wr_wdata),
      .o_wr_wstrb       (w_wr_wstrb),
      .i_sram_rdata     (i_sram_rdata),
      .i_reg_rd_bank_d  (w_reg_rd_bank_d),
      .i_reg_rd_id_d    (w_reg_rd_id_d),
      .i_reg_rd_last_d  (w_reg_rd_last_d),
      .i_reg_rd_err_d   (w_reg_rd_err_d),
      .i_rfifo_data_out (w_rfifo_data_out),
      .i_rfifo_empty    (w_rfifo_empty),
      .o_rfifo_data_in  (w_rfifo_data_in),
      .o_rid            (o_rid),
      .o_rdata          (o_rdata),
      .o_rresp          (o_rresp),
      .o_rvalid         (o_rvalid),
      .o_rlast          (o_rlast),
      .i_wr_id          (w_wh_id),
      .i_wr_err         (w_wh_err),
      .i_bfifo_data_out (w_bfifo_data_out),
      .i_bfifo_empty    (w_bfifo_empty),
      .o_bfifo_data_in  (w_bfifo_data_in),
      .o_bid            (o_bid),
      .o_bresp          (o_bresp),
      .o_bvalid         (o_bvalid)
  );

  // ============================================================================
  // Request / bank hash / arbitration
  // ============================================================================
  m_vlsi_bank_arb #(
      .PARA_ADDR_WD  (PARA_ADDR_WD),
      .PARA_DATA_WD  (PARA_DATA_WD),
      .PARA_NUM_BANKS(PARA_NUM_BANKS)
  ) u_bank_arb (
      .i_wh_valid     (w_wh_valid),
      .i_wh_last      (w_wh_last),
      .i_wh_addr      (w_wh_addr),
      .i_rh_valid     (w_rh_valid),
      .i_rh_addr      (w_rh_addr),
      .i_wfifo_empty  (w_wfifo_empty),
      .i_bfifo_full   (w_bfifo_full),
      .i_rd_credit_ok (w_rd_credit_ok),
      .i_arb_sel      (w_arb_sel),
      .i_arb_write_en (w_arb_write_en),
      .o_req_write    (w_req_write),
      .o_req_read     (w_req_read),
      .o_bank_sel_wr  (w_bank_sel_wr),
      .o_bank_sel_rd  (w_bank_sel_rd),
      .o_wr_issue     (w_wr_issue),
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
  // SRAM fan-out, read pipeline and read credit
  // ============================================================================
  m_vlsi_sram_fanout #(
      .PARA_DATA_WD  (PARA_DATA_WD),
      .PARA_ADDR_WD  (PARA_ADDR_WD),
      .PARA_ID_WD    (PARA_ID_WD),
      .PARA_NUM_BANKS(PARA_NUM_BANKS),
      .PARA_R_PTR_WD (LPARA_R_PTR_WD)
  ) u_sram_fanout (
      .i_clk           (i_clk),
      .i_rst_n         (i_rst_n),
      .i_wr_issue      (w_wr_issue),
      .i_rd_issue      (w_rd_issue),
      .i_bank_sel_wr   (w_bank_sel_wr),
      .i_bank_sel_rd   (w_bank_sel_rd),
      .i_wr_addr       (w_wh_addr),
      .i_wr_err        (w_wh_err),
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
      .o_rd_credit_ok  (w_rd_credit_ok),
      .o_reg_rd_pending(w_reg_rd_pending),
      .o_reg_rd_id_d   (w_reg_rd_id_d),
      .o_reg_rd_last_d (w_reg_rd_last_d),
      .o_reg_rd_err_d  (w_reg_rd_err_d),
      .o_reg_rd_bank_d (w_reg_rd_bank_d)
  );

endmodule : m_vlsi_axi4_sram
