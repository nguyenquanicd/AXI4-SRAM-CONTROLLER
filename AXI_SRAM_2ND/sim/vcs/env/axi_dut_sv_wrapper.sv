`ifndef GUARD_AXI_DUT_SV_WRAPPER_SV
`define GUARD_AXI_DUT_SV_WRAPPER_SV

module axi_dut_sv_wrapper (
    svt_axi_if axi_if
);
  localparam int PARA_DATA_WD = 32;
  localparam int PARA_ADDR_WD = 32;
  localparam int PARA_ID_WD = 4;
  localparam int PARA_LEN_WD = 8;
  localparam int PARA_FIFO_DEPTH = 8;
  localparam int PARA_SRAM_DEPTH = 1024;
  localparam int PARA_STRB_WD = PARA_DATA_WD / 8;
  // 1 = original single-bank behavior. Override at compile time
  // (-pvalue+axi_dut_sv_wrapper.PARA_NUM_BANKS=4) to exercise bank hashing —
  // the generate block below instantiates one m_vlsi_sram_sp per bank.
  localparam int PARA_NUM_BANKS = 1;

  logic [PARA_ADDR_WD-1:0] i_awaddr;
  logic                    i_awvalid;
  logic                    o_awready;
  logic [             1:0] i_awburst;
  logic [ PARA_LEN_WD-1:0] i_awlen;
  logic [  PARA_ID_WD-1:0] i_awid;
  logic [             2:0] i_awsize;

  logic [PARA_DATA_WD-1:0] i_wdata;
  logic [PARA_STRB_WD-1:0] i_wstrb;
  logic                    i_wvalid;
  logic                    o_wready;
  logic                    i_wlast;

  logic [  PARA_ID_WD-1:0] o_bid;
  logic [             1:0] o_bresp;
  logic                    o_bvalid;
  logic                    i_bready;

  logic [PARA_ADDR_WD-1:0] i_araddr;
  logic                    i_arvalid;
  logic                    o_arready;
  logic [             1:0] i_arburst;
  logic [ PARA_LEN_WD-1:0] i_arlen;
  logic [  PARA_ID_WD-1:0] i_arid;
  logic [             2:0] i_arsize;

  logic [  PARA_ID_WD-1:0] o_rid;
  logic [PARA_DATA_WD-1:0] o_rdata;
  logic [             1:0] o_rresp;
  logic                    o_rvalid;
  logic                    o_rlast;
  logic                    i_rready;

  // SRAM interface signals (one set per bank; PARA_NUM_BANKS=1 by default)
  logic [PARA_NUM_BANKS-1:0][PARA_ADDR_WD-1:0] sram_addr;
  logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0] sram_wdata;
  logic [PARA_NUM_BANKS-1:0][PARA_STRB_WD-1:0] sram_wstrb;
  logic [PARA_NUM_BANKS-1:0]                   sram_we;
  logic [PARA_NUM_BANKS-1:0]                   sram_oe;
  logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0] sram_rdata;

  assign i_awaddr = axi_if.master_if[0].awaddr[PARA_ADDR_WD-1:0];
  assign i_awvalid = axi_if.master_if[0].awvalid;
  assign i_awburst = axi_if.master_if[0].awburst;
  assign i_awlen = axi_if.master_if[0].awlen;
  assign i_awid = axi_if.master_if[0].awid[PARA_ID_WD-1:0];
  assign i_awsize = axi_if.master_if[0].awsize;

  assign i_wdata = axi_if.master_if[0].wdata[PARA_DATA_WD-1:0];
  assign i_wstrb = axi_if.master_if[0].wstrb[PARA_STRB_WD-1:0];
  assign i_wvalid = axi_if.master_if[0].wvalid;
  assign i_wlast = axi_if.master_if[0].wlast;
  assign i_bready = axi_if.master_if[0].bready;

  assign i_araddr = axi_if.master_if[0].araddr[PARA_ADDR_WD-1:0];
  assign i_arvalid = axi_if.master_if[0].arvalid;
  assign i_arburst = axi_if.master_if[0].arburst;
  assign i_arlen = axi_if.master_if[0].arlen;
  assign i_arid = axi_if.master_if[0].arid[PARA_ID_WD-1:0];
  assign i_arsize = axi_if.master_if[0].arsize;
  assign i_rready = axi_if.master_if[0].rready;

  assign axi_if.master_if[0].awready = o_awready;
  assign axi_if.master_if[0].wready = o_wready;
  assign axi_if.master_if[0].arready = o_arready;
  assign axi_if.master_if[0].bvalid = o_bvalid;
  assign axi_if.master_if[0].bresp = o_bresp;
  assign axi_if.master_if[0].rvalid = o_rvalid;
  assign axi_if.master_if[0].rresp = o_rresp;
  assign axi_if.master_if[0].rlast = o_rlast;

  assign axi_if.master_if[0].bid = {{($bits(axi_if.master_if[0].bid) - PARA_ID_WD) {1'b0}}, o_bid};
  assign axi_if.master_if[0].rid = {{($bits(axi_if.master_if[0].rid) - PARA_ID_WD) {1'b0}}, o_rid};
  assign axi_if.master_if[0].rdata = {
    {($bits(axi_if.master_if[0].rdata) - PARA_DATA_WD) {1'b0}}, o_rdata
  };

  // ============================================================================
  // DUT: AXI4 to SRAM Bridge (without internal SRAM)
  // ============================================================================
  m_vlsi_axi4_sram #(
      .PARA_DATA_WD   (PARA_DATA_WD),
      .PARA_ADDR_WD   (PARA_ADDR_WD),
      .PARA_ID_WD     (PARA_ID_WD),
      .PARA_LEN_WD    (PARA_LEN_WD),
      .PARA_FIFO_DEPTH(PARA_FIFO_DEPTH),
      .PARA_NUM_BANKS (PARA_NUM_BANKS)
  ) u_dut (
      .i_clk       (axi_if.common_aclk),
      .i_rst_n     (axi_if.master_if[0].aresetn),
      .i_awaddr    (i_awaddr),
      .i_awvalid   (i_awvalid),
      .o_awready   (o_awready),
      .i_awburst   (i_awburst),
      .i_awlen     (i_awlen),
      .i_awid      (i_awid),
      .i_awsize    (i_awsize),
      .i_wdata     (i_wdata),
      .i_wstrb     (i_wstrb),
      .i_wvalid    (i_wvalid),
      .o_wready    (o_wready),
      .i_wlast     (i_wlast),
      .o_bid       (o_bid),
      .o_bresp     (o_bresp),
      .o_bvalid    (o_bvalid),
      .i_bready    (i_bready),
      .i_araddr    (i_araddr),
      .i_arvalid   (i_arvalid),
      .o_arready   (o_arready),
      .i_arburst   (i_arburst),
      .i_arlen     (i_arlen),
      .i_arid      (i_arid),
      .i_arsize    (i_arsize),
      .o_rid       (o_rid),
      .o_rdata     (o_rdata),
      .o_rresp     (o_rresp),
      .o_rvalid    (o_rvalid),
      .o_rlast     (o_rlast),
      .i_rready    (i_rready),
      // SRAM interface
      .o_sram_addr (sram_addr),
      .o_sram_wdata(sram_wdata),
      .o_sram_wstrb(sram_wstrb),
      .o_sram_we   (sram_we),
      .o_sram_oe   (sram_oe),
      .i_sram_rdata(sram_rdata)
  );

  // ============================================================================
  // SRAM Instance(s) (in testbench for flexibility) — one per bank.
  // ============================================================================
  generate
    for (genvar gi = 0; gi < PARA_NUM_BANKS; gi++) begin : g_sram_bank
      m_vlsi_sram_sp #(
          .PARA_DATA_WD   (PARA_DATA_WD),
          .PARA_ADDR_WD   (PARA_ADDR_WD),
          .PARA_SRAM_DEPTH(PARA_SRAM_DEPTH)
      ) u_sram (
          .i_clk  (axi_if.common_aclk),
          .i_rst_n(axi_if.master_if[0].aresetn),
          .i_addr (sram_addr[gi]),
          .i_wdata(sram_wdata[gi]),
          .i_wstrb(sram_wstrb[gi]),
          .o_rdata(sram_rdata[gi]),
          .i_we   (sram_we[gi]),
          .i_oe   (sram_oe[gi])
      );
    end
  endgenerate

endmodule

`endif
