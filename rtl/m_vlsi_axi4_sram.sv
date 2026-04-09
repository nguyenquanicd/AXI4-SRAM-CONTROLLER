`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_axi4_sram
//Function: AXI4 to SRAM Bridge Top-Level
//Author: Trthinh (Ethan), Thang Luong (superzeldalink)
//Page: VLSI Technology
//--------------------------------------

module m_vlsi_axi4_sram #(
    parameter PARA_DATA_WD    = 32,
    parameter PARA_ADDR_WD    = 32,
    parameter PARA_ID_WD      = 4,
    parameter PARA_LEN_WD     = 8,
    parameter PARA_FIFO_DEPTH = 8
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

    // ============================================================================
    // AXI Write Data Channel (W)
    // ============================================================================
    input  logic [PARA_DATA_WD-1:0] i_wdata,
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
    // SRAM Interface (exposed for external SRAM instance)
    // ============================================================================
    output logic [PARA_ADDR_WD-1:0] o_sram_addr,
    output logic [PARA_DATA_WD-1:0] o_sram_wdata,
    output logic                    o_sram_we,
    output logic                    o_sram_oe,
    input  logic [PARA_DATA_WD-1:0] i_sram_rdata
);

  // ============================================================================
  // Parameter Declarations
  // ============================================================================
  localparam PARA_BYTE_COUNT = PARA_DATA_WD / 8;
  localparam PARA_FIFO_AW = (PARA_FIFO_DEPTH <= 2) ? 1 : $clog2(PARA_FIFO_DEPTH);
  localparam PARA_AW_DEPTH = PARA_FIFO_AW;
  localparam PARA_W_DEPTH = PARA_FIFO_AW;
  localparam PARA_AR_DEPTH = PARA_FIFO_AW;
  localparam PARA_R_DEPTH = PARA_FIFO_AW;
  localparam PARA_B_DEPTH = PARA_FIFO_AW;

  // ============================================================================
  // Signal Declarations — AXFSM Interfaces
  // ============================================================================
  logic [           PARA_ADDR_WD-1:0] w_axaddr_wr;
  logic                               w_push_wr;
  logic [             PARA_ID_WD-1:0] w_id_wr;

  logic [           PARA_ADDR_WD-1:0] w_axaddr_rd;
  logic                               w_push_rd;
  logic [             PARA_ID_WD-1:0] w_id_rd;

  // ============================================================================
  // Signal Declarations — AWFIFO (Write Address FIFO)
  // ============================================================================
  logic [  PARA_ADDR_WD+PARA_ID_WD:0] w_awfifo_data_out;
  logic [  PARA_ADDR_WD+PARA_ID_WD:0] w_awfifo_data_in;
  logic                               w_awfifo_empty;
  logic                               w_awfifo_full;
  logic                               w_awfifo_pop;
  logic                               w_awlast_wr;

  // ============================================================================
  // Signal Declarations — WFIFO (Write Data FIFO)
  // ============================================================================
  logic [           PARA_DATA_WD-1:0] w_wfifo_data_out;
  logic                               w_wfifo_empty;
  logic                               w_wfifo_full;
  logic                               w_wfifo_pop;

  // ============================================================================
  // Signal Declarations — ARFIFO (Read Address FIFO)
  // Data format: {RLAST, ID[PARA_ID_WD-1:0], ADDR[PARA_ADDR_WD-1:0]}
  // ============================================================================
  logic [  PARA_ADDR_WD+PARA_ID_WD:0] w_arfifo_data_out;
  logic [  PARA_ADDR_WD+PARA_ID_WD:0] w_arfifo_data_in;
  logic                               w_arfifo_empty;
  logic                               w_arfifo_full;
  logic                               w_arfifo_pop;

  // ============================================================================
  // Signal Declarations — RFIFO (Read Data FIFO)
  // Data format: {RID[PARA_ID_WD-1:0], RRESP[1:0], RDATA[PARA_DATA_WD-1:0]}
  // ============================================================================
  logic [PARA_DATA_WD+PARA_ID_WD+2:0] w_rfifo_data_out;
  logic [PARA_DATA_WD+PARA_ID_WD+2:0] w_rfifo_data_in;
  logic                               w_rfifo_empty;
  logic                               w_rfifo_full;
  logic                               w_rfifo_pop;
  logic                               w_rfifo_push;
  logic                               w_arlast;
  logic                               w_rd_issue;
  logic                               reg_rd_pending;
  logic [             PARA_ID_WD-1:0] reg_rd_id_d;
  logic                               reg_rd_last_d;

  // ============================================================================
  // Signal Declarations — BFIFO (Write Response FIFO)
  // Data format: {BID[PARA_ID_WD-1:0], BRESP[1:0]}
  // ============================================================================
  logic [             PARA_ID_WD+1:0] w_bfifo_data_out;
  logic [             PARA_ID_WD+1:0] w_bfifo_data_in;
  logic                               w_bfifo_empty;
  logic                               w_bfifo_full;
  logic                               w_bfifo_pop;
  logic                               w_bfifo_push;

  // ============================================================================
  // SRAM Interface Signals (exposed to top-level for testbench SRAM instance)
  // ============================================================================
  logic [           PARA_ADDR_WD-1:0] w_sram_addr;
  logic [           PARA_DATA_WD-1:0] w_sram_wdata;
  logic                               w_sram_we;
  logic                               w_sram_oe;
  logic [           PARA_DATA_WD-1:0] w_sram_rdata;

  // ============================================================================
  // Arbiter Requests
  // ============================================================================
  logic                               w_req_write;
  logic                               w_req_read;

  // ============================================================================
  // AXFSM Instance — Write Address Channel
  // ============================================================================
  m_vlsi_axfsm #(
      .PARA_ADDR_WD(PARA_ADDR_WD),
      .PARA_ID_WD  (PARA_ID_WD),
      .PARA_DATA_WD(PARA_DATA_WD),
      .PARA_LEN_WD (PARA_LEN_WD)
  ) u_axfsm_wr (
      .i_clk          (i_clk),
      .i_rst_n        (i_rst_n),
      .i_axaddr       (i_awaddr),
      .i_axvalid      (i_awvalid),
      .o_axready      (o_awready),
      .i_axburst      (i_awburst),
      .i_axlen        (i_awlen),
      .i_axid         (i_awid),
      .i_fifo_not_full(!w_awfifo_full),
      .o_axaddr_out   (w_axaddr_wr),
      .o_push_fifo    (w_push_wr),
      .o_id           (w_id_wr),
      .o_last         (w_awlast_wr)
  );

  // ============================================================================
  // AXFSM Instance — Read Address Channel
  // ============================================================================
  m_vlsi_axfsm #(
      .PARA_ADDR_WD(PARA_ADDR_WD),
      .PARA_ID_WD  (PARA_ID_WD),
      .PARA_DATA_WD(PARA_DATA_WD),
      .PARA_LEN_WD (PARA_LEN_WD)
  ) u_axfsm_rd (
      .i_clk          (i_clk),
      .i_rst_n        (i_rst_n),
      .i_axaddr       (i_araddr),
      .i_axvalid      (i_arvalid),
      .o_axready      (o_arready),
      .i_axburst      (i_arburst),
      .i_axlen        (i_arlen),
      .i_axid         (i_arid),
      .i_fifo_not_full(!w_arfifo_full),
      .o_axaddr_out   (w_axaddr_rd),
      .o_push_fifo    (w_push_rd),
      .o_id           (w_id_rd),
      .o_last         (w_arlast)
  );

  // ============================================================================
  // AWFIFO Instance — Buffers Write Addresses from AXFSM
  // ============================================================================
  assign w_awfifo_data_in = {w_awlast_wr, w_id_wr, w_axaddr_wr};

  m_vlsi_fifo #(
      .PARA_DATA_WD(PARA_ADDR_WD + PARA_ID_WD + 1),
      .PARA_DEPTH  (PARA_AW_DEPTH)
  ) u_awfifo (
      .i_clk     (i_clk),
      .i_rst_n   (i_rst_n),
      .i_data    (w_awfifo_data_in),
      .i_push    (w_push_wr),
      .i_pop     (w_awfifo_pop),
      .o_data_out(w_awfifo_data_out),
      .o_empty   (w_awfifo_empty),
      .o_full    (w_awfifo_full)
  );

  // ============================================================================
  // WFIFO Instance — Buffers Write Data from W Channel
  // ============================================================================
  m_vlsi_fifo #(
      .PARA_DATA_WD(PARA_DATA_WD),
      .PARA_DEPTH  (PARA_W_DEPTH)
  ) u_wfifo (
      .i_clk     (i_clk),
      .i_rst_n   (i_rst_n),
      .i_data    (i_wdata),
      .i_push    (i_wvalid && o_wready),
      .i_pop     (w_wfifo_pop),
      .o_data_out(w_wfifo_data_out),
      .o_empty   (w_wfifo_empty),
      .o_full    (w_wfifo_full)
  );

  // ============================================================================
  // ARFIFO Instance — Buffers Read Addresses + ID from AXFSM
  // Data format: {RLAST, ID[PARA_ID_WD-1:0], ADDR[PARA_ADDR_WD-1:0]}
  // ============================================================================
  assign w_arfifo_data_in = {w_arlast, w_id_rd, w_axaddr_rd};

  m_vlsi_fifo #(
      .PARA_DATA_WD(PARA_ADDR_WD + PARA_ID_WD + 1),
      .PARA_DEPTH  (PARA_AR_DEPTH)
  ) u_arfifo (
      .i_clk     (i_clk),
      .i_rst_n   (i_rst_n),
      .i_data    (w_arfifo_data_in),
      .i_push    (w_push_rd),
      .i_pop     (w_arfifo_pop),
      .o_data_out(w_arfifo_data_out),
      .o_empty   (w_arfifo_empty),
      .o_full    (w_arfifo_full)
  );

  // ============================================================================
  // RFIFO Instance — Buffers Read Data + Response + ID from SRAM/ARFIFO
  // Data format: {RID[PARA_ID_WD-1:0], RRESP[1:0], RDATA[PARA_DATA_WD-1:0], RLAST}
  // RID/RLAST come from 1-cycle delayed AR metadata, RDATA from SRAM
  // ============================================================================
  assign w_rfifo_data_in = {
    reg_rd_id_d,  // RID aligned with read data
    2'b00,  // RRESP = OKAY
    w_sram_rdata,  // RDATA from SRAM
    reg_rd_last_d  // RLAST aligned with read data
  };

  m_vlsi_fifo #(
      .PARA_DATA_WD(PARA_DATA_WD + PARA_ID_WD + 2 + 1),
      .PARA_DEPTH  (PARA_R_DEPTH)
  ) u_rfifo (
      .i_clk     (i_clk),
      .i_rst_n   (i_rst_n),
      .i_data    (w_rfifo_data_in),
      .i_push    (w_rfifo_push),
      .i_pop     (w_rfifo_pop),
      .o_data_out(w_rfifo_data_out),
      .o_empty   (w_rfifo_empty),
      .o_full    (w_rfifo_full)
  );

  // ============================================================================
  // BFIFO Instance — Buffers Write Response + ID
  // Data format: {BID[PARA_ID_WD-1:0], BRESP[1:0]}
  // BID comes from AWFIFO metadata, BRESP = OKAY
  // ============================================================================
  assign w_bfifo_data_in = {w_awfifo_data_out[PARA_ADDR_WD+PARA_ID_WD-1:PARA_ADDR_WD], 2'b00};

  m_vlsi_fifo #(
      .PARA_DATA_WD(PARA_ID_WD + 2),
      .PARA_DEPTH  (PARA_B_DEPTH)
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

  // ============================================================================
  // SRAM Interface Assignments (external SRAM instance connects to these)
  // ============================================================================
  assign o_sram_addr  = w_sram_addr;
  assign o_sram_wdata = w_sram_wdata;
  assign o_sram_we    = w_sram_we;
  assign o_sram_oe    = w_sram_oe;
  assign w_sram_rdata = i_sram_rdata;

  // ============================================================================
  // Arbiter Instance — Round-Robin between Write and Read
  // ============================================================================
  assign w_req_write = !w_awfifo_empty && !w_wfifo_empty;
  assign w_req_read  = !w_arfifo_empty && !w_rfifo_full && !reg_rd_pending;

  m_vlsi_arbiter u_arbiter (
      .i_clk         (i_clk),
      .i_rst_n       (i_rst_n),
      .i_req_write   (w_req_write),
      .i_req_read    (w_req_read),
      .o_arb_sel     (w_arb_sel),
      .o_arb_write_en(w_arb_write_en)
  );

  // ============================================================================
  // Address MUX — Select between Write (AWFIFO) and Read (ARFIFO)
  // For read, address is lower bits of ARFIFO data
  // ============================================================================
  assign w_sram_addr = w_arb_write_en ? w_awfifo_data_out[PARA_ADDR_WD-1:0] : w_arfifo_data_out[PARA_ADDR_WD-1:0];

  // ============================================================================
  // SRAM Write Data MUX
  // ============================================================================
  assign w_sram_wdata = w_wfifo_data_out;

  // ============================================================================
  // SRAM Write Enable
  // ============================================================================
  assign w_sram_we = w_arb_write_en;

  // ============================================================================
  // SRAM Output Enable Logic
  // ============================================================================
  assign w_sram_oe = w_rd_issue;

  // ============================================================================
  // FIFO Pop Control
  // ============================================================================

  // AWFIFO pop: when arbiter services a write
  assign w_awfifo_pop = w_arb_write_en;

  // WFIFO pop: when arbiter services a write
  assign w_wfifo_pop = w_arb_write_en;

  // Read issue: one request at a time to align synchronous SRAM latency.
  assign w_rd_issue = !w_arb_write_en && w_arb_sel && !w_arfifo_empty && !w_rfifo_full && !reg_rd_pending;

  // ARFIFO pop: when a read is issued to SRAM
  assign w_arfifo_pop = w_rd_issue;

  // RFIFO push: one cycle after read issue when SRAM data is available.
  assign w_rfifo_push = reg_rd_pending;

  // RFIFO pop: when RREADY and RFIFO has data
  assign w_rfifo_pop = i_rready && !w_rfifo_empty;

  // BFIFO push: when the popped write beat is the final beat of its AW burst.
  assign w_bfifo_push = w_arb_write_en && w_awfifo_data_out[PARA_ADDR_WD+PARA_ID_WD];

  // BFIFO pop: when BREADY and BFIFO has data
  assign w_bfifo_pop = i_bready && !w_bfifo_empty;

  // ============================================================================
  // WREADY — Asserted when WFIFO has space
  // ============================================================================
  assign o_wready = !w_wfifo_full;

  // ============================================================================
  // Read Metadata Pipeline
  // Capture ID/RLAST at read issue and push with returned SRAM data next cycle.
  // ============================================================================
  always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      reg_rd_pending <= 1'b0;
      reg_rd_id_d    <= '0;
      reg_rd_last_d  <= 1'b0;
    end else begin
      reg_rd_pending <= w_rd_issue;
      if (w_rd_issue) begin
        reg_rd_id_d   <= w_arfifo_data_out[PARA_ADDR_WD+PARA_ID_WD-1:PARA_ADDR_WD];
        reg_rd_last_d <= w_arfifo_data_out[PARA_ADDR_WD+PARA_ID_WD];
      end
    end
  end

  // ============================================================================
  // AXI Read Channel Outputs
  // Data format from RFIFO: {RID, RRESP, RDATA}
  // ============================================================================
  assign o_rid    = w_rfifo_data_out[PARA_DATA_WD+PARA_ID_WD+2:PARA_DATA_WD+3];
  assign o_rdata  = w_rfifo_data_out[PARA_DATA_WD:1];
  assign o_rresp  = w_rfifo_data_out[PARA_DATA_WD+2:PARA_DATA_WD+1];
  assign o_rlast  = w_rfifo_data_out[0];
  assign o_rvalid = !w_rfifo_empty;

  // ============================================================================
  // AXI Write Response Channel Outputs
  // Data format from BFIFO: {BID, BRESP}
  // ============================================================================
  assign o_bid    = w_bfifo_data_out[PARA_ID_WD+1:2];
  assign o_bresp  = w_bfifo_data_out[1:0];
  assign o_bvalid = !w_bfifo_empty;

endmodule : m_vlsi_axi4_sram
