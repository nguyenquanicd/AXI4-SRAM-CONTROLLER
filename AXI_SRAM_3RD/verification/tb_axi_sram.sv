`timescale 1ns/1ps
// Self-checking AXI4 master + scoreboard for m_vlsi_axi4_sram (works on baseline and optimized RTL).
// +MODE=perf   : directed always-ready scenarios, prints cycles / beats-per-cycle / latency
// +MODE=rand   : constrained-random traffic with random valid gaps / ready back-pressure
// Compile-time: -DNB=<banks> -DFD=<PARA_FIFO_DEPTH> [-DOPT_PARAMS="..."]
`ifndef NB
 `define NB 1
`endif
`ifndef FD
 `define FD 8
`endif

module tb_axi_sram;
  localparam int DW = 32, AW = 32, IW = 4, LW = 8;
  localparam int SW = DW/8;
  localparam int NB = `NB;
  localparam int SRAM_BYTES = 4096;
  localparam int MAXT  = 2048;     // max bursts per table
  localparam int MAXB  = 20000;    // max beats per table

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;

  // ---------------- DUT signals ----------------
  logic [AW-1:0] awaddr;  logic awvalid, awready; logic [1:0] awburst; logic [LW-1:0] awlen; logic [IW-1:0] awid; logic [2:0] awsize;
  logic [DW-1:0] wdata;   logic [SW-1:0] wstrb;   logic wvalid, wready, wlast;
  logic [IW-1:0] bid;     logic [1:0] bresp;      logic bvalid, bready;
  logic [AW-1:0] araddr;  logic arvalid, arready; logic [1:0] arburst; logic [LW-1:0] arlen; logic [IW-1:0] arid; logic [2:0] arsize;
  logic [IW-1:0] rid;     logic [DW-1:0] rdata;   logic [1:0] rresp; logic rvalid, rlast, rready;

  logic [NB-1:0][AW-1:0] s_addr; logic [NB-1:0][DW-1:0] s_wdata; logic [NB-1:0][SW-1:0] s_wstrb;
  logic [NB-1:0] s_we, s_oe; logic [NB-1:0][DW-1:0] s_rdata;

  m_vlsi_axi4_sram #(.PARA_DATA_WD(DW), .PARA_ADDR_WD(AW), .PARA_ID_WD(IW), .PARA_LEN_WD(LW),
                     .PARA_FIFO_DEPTH(`FD), .PARA_NUM_BANKS(NB) `ifdef OPT_PARAMS , `OPT_PARAMS `endif ) u_dut (
    .i_clk(clk), .i_rst_n(rst_n),
    .i_awaddr(awaddr), .i_awvalid(awvalid), .o_awready(awready), .i_awburst(awburst), .i_awlen(awlen), .i_awid(awid), .i_awsize(awsize),
    .i_wdata(wdata), .i_wstrb(wstrb), .i_wvalid(wvalid), .o_wready(wready), .i_wlast(wlast),
    .o_bid(bid), .o_bresp(bresp), .o_bvalid(bvalid), .i_bready(bready),
    .i_araddr(araddr), .i_arvalid(arvalid), .o_arready(arready), .i_arburst(arburst), .i_arlen(arlen), .i_arid(arid), .i_arsize(arsize),
    .o_rid(rid), .o_rdata(rdata), .o_rresp(rresp), .o_rvalid(rvalid), .o_rlast(rlast), .i_rready(rready),
    .o_sram_addr(s_addr), .o_sram_wdata(s_wdata), .o_sram_wstrb(s_wstrb), .o_sram_we(s_we), .o_sram_oe(s_oe), .i_sram_rdata(s_rdata));

  generate for (genvar g = 0; g < NB; g++) begin : g_sram
    m_vlsi_sram_sp #(.PARA_DATA_WD(DW), .PARA_ADDR_WD(AW), .PARA_SRAM_DEPTH(SRAM_BYTES)) u_sram (
      .i_clk(clk), .i_rst_n(rst_n), .i_addr(s_addr[g]), .i_wdata(s_wdata[g]), .i_wstrb(s_wstrb[g]),
      .o_rdata(s_rdata[g]), .i_we(s_we[g]), .i_oe(s_oe[g]));
  end endgenerate

  // ---------------- reference memory + tables ----------------
  logic [7:0] ref_mem [0:SRAM_BYTES-1];

  // write bursts
  logic [AW-1:0] aw_addr [0:MAXT-1]; logic [LW-1:0] aw_len [0:MAXT-1]; logic [2:0] aw_size [0:MAXT-1];
  logic [1:0] aw_burst [0:MAXT-1];   logic [IW-1:0] aw_id [0:MAXT-1];  logic aw_err [0:MAXT-1];
  int n_aw, n_wb;
  int aw_end [0:MAXT-1];            // cumulative W beats through burst t
  int rb_bidx [0:MAXB-1];           // burst index of each expected R beat
  int rb_beat [0:MAXB-1];           // beat number inside its burst
  // expected SRAM word address of every write / read beat (full address width, checks the address adder
  // and its upper bits; the behavioural SRAM only looks at the low bits)
  logic [AW-1:0] wq_addr [0:MAXB-1]; logic [AW-1:0] rq_addr [0:MAXB-1]; logic rq_chk [0:MAXB-1];
  int n_wq, n_rq, p_wq, p_rq;
  logic [DW-1:0] wb_data [0:MAXB-1]; logic [SW-1:0] wb_strb [0:MAXB-1]; logic wb_last [0:MAXB-1];
  // read bursts
  logic [AW-1:0] ar_addr [0:MAXT-1]; logic [LW-1:0] ar_len [0:MAXT-1]; logic [2:0] ar_size [0:MAXT-1];
  logic [1:0] ar_burst [0:MAXT-1];   logic [IW-1:0] ar_id [0:MAXT-1];
  int n_ar, n_rb;
  logic [DW-1:0] rb_data [0:MAXB-1]; logic [IW-1:0] rb_id [0:MAXB-1]; logic rb_last [0:MAXB-1]; logic [1:0] rb_resp [0:MAXB-1];

  // knobs
  int gap_pct_aw, gap_pct_w, gap_pct_ar, rdy_pct_b, rdy_pct_r, max_gap;
  int errors, checks;
  int seed_v;

  function automatic int clog2f(input int v); int r; begin r = 0; while ((1 << r) < v) r++; clog2f = r; end endfunction

  // SLVERR: AxSIZE wider than the bus, reserved AxBURST 2'b11, WRAP start not aligned to AxSIZE.
  // INCR and FIXED may start unaligned (AXI4).
  function automatic logic burst_err(input logic [AW-1:0] a, input logic [2:0] sz, input logic [1:0] bt);
    burst_err = (sz > clog2f(SW)) || (bt == 2'b11) || (bt == 2'b10 && (a & ((AW'(1) << sz) - 1)) != 0);
  endfunction

  // AXI beat address (non-error bursts)
  function automatic logic [AW-1:0] beat_addr(input logic [AW-1:0] a, input logic [2:0] sz, input logic [LW-1:0] len,
                                              input logic [1:0] bt, input int n);
    logic [AW-1:0] sb, win, lo, off; logic [AW-1:0] r;
    begin
      sb = AW'(1) << sz;
      if (bt == 2'b00) r = a;
      else if (bt == 2'b01) r = a + sb * n;
      else begin
        win = sb * (len + 1); lo = a & ~(win - 1); off = (a - lo + sb * n) % win; r = lo + off;
      end
      beat_addr = r;
    end
  endfunction

  function automatic int urand(input int lo, input int hi); // inclusive
    urand = lo + ($urandom % (hi - lo + 1));
  endfunction

  // ---- table generation ----
  task automatic add_write(input logic [AW-1:0] a, input logic [LW-1:0] len, input logic [2:0] sz, input logic [1:0] bt,
                           input logic [IW-1:0] id, input bit full_strb);
    int t; logic e; logic [AW-1:0] ba, wa; logic [DW-1:0] d; logic [SW-1:0] s;
    begin
      t = n_aw; e = burst_err(a, sz, bt);
      aw_addr[t] = a; aw_len[t] = len; aw_size[t] = sz; aw_burst[t] = bt; aw_id[t] = id; aw_err[t] = e;
      for (int n = 0; n <= len; n++) begin
        d = {$urandom, $urandom}; s = full_strb ? '1 : SW'($urandom);
        if (s == 0 && !full_strb) s = 1;
        wb_data[n_wb] = d; wb_strb[n_wb] = s; wb_last[n_wb] = (n == len);
        if (!e) begin
          ba = beat_addr(a, sz, len, bt, n); wa = ba & ~(AW'(SW) - 1);
          for (int b = 0; b < SW; b++) if (s[b]) ref_mem[(wa + b) % SRAM_BYTES] = d[b*8 +: 8];
          wq_addr[n_wq] = wa; n_wq++;
        end
        n_wb++;
      end
      aw_end[t] = n_wb;
      n_aw++;
    end
  endtask

  task automatic add_read(input logic [AW-1:0] a, input logic [LW-1:0] len, input logic [2:0] sz, input logic [1:0] bt,
                          input logic [IW-1:0] id);
    int t; logic e; logic [AW-1:0] ba, wa; logic [DW-1:0] d;
    begin
      t = n_ar; e = burst_err(a, sz, bt);
      ar_addr[t] = a; ar_len[t] = len; ar_size[t] = sz; ar_burst[t] = bt; ar_id[t] = id;
      for (int n = 0; n <= len; n++) begin
        if (!e) begin
          ba = beat_addr(a, sz, len, bt, n); wa = ba & ~(AW'(SW) - 1);
          for (int b = 0; b < SW; b++) d[b*8 +: 8] = ref_mem[(wa + b) % SRAM_BYTES];
        end else d = '0;
        rq_addr[n_rq] = e ? '0 : wa; rq_chk[n_rq] = !e; n_rq++;
        rb_data[n_rb] = d; rb_id[n_rb] = id; rb_last[n_rb] = (n == len); rb_resp[n_rb] = e ? 2'b10 : 2'b00; rb_bidx[n_rb] = t; rb_beat[n_rb] = n;
        n_rb++;
      end
      n_ar++;
    end
  endtask

  task automatic clear_tables; begin n_aw = 0; n_wb = 0; n_ar = 0; n_rb = 0; n_wq = 0; n_rq = 0; p_wq = 0; p_rq = 0; end endtask

  // random burst inside [lo, hi) bytes; occasionally unaligned, oversize or with the reserved type when allow_err
  task automatic rand_burst(input int lo, input int hi, input bit allow_err, output logic [AW-1:0] a, output logic [LW-1:0] len,
                            output logic [2:0] sz, output logic [1:0] bt);
    int bytes, maxlen, tries; int szb; logic [AW-1:0] sb;
    begin
      bt = ($urandom % 10 < 5) ? 2'b01 : (($urandom % 10 < 5) ? 2'b10 : 2'b00);
      sz = urand(0, clog2f(SW));
      if (allow_err && ($urandom % 12 == 0)) sz = urand(0, 3);   // may exceed bus width -> SLVERR
      sb = AW'(1) << sz;
      if (bt == 2'b10) len = ($urandom % 4 == 0) ? 1 : (($urandom % 3 == 0) ? 3 : (($urandom % 2 == 0) ? 7 : 15));
      else if ($urandom % 6 == 0) len = urand(16, 255);
      else len = urand(0, 15);
      if (bt == 2'b00 && len > 15) len = 15;        // AXI4: FIXED max 16 beats
      if (allow_err && ($urandom % 16 == 0)) bt = 2'b11;         // reserved -> SLVERR
      bytes = (len + 1) * sb;
      // address: aligned to size normally, occasionally unaligned (WRAP -> SLVERR) when allowed
      tries = 0;
      do begin
        a = lo + ($urandom % (hi - lo));
        if (!(allow_err && ($urandom % 10 == 0))) a = a & ~(sb - 1);
        tries++;
      end while (tries < 50 && ((bt == 2'b10 ? ((a & ~((len+1)*sb - 1)) + (len+1)*sb > hi || (a & ~((len+1)*sb - 1)) < lo)
                                             : (a + (bt == 2'b00 ? 0 : bytes) > hi)) ));
      if (tries >= 50) begin len = 0; bt = 2'b01; a = lo & ~(sb - 1); end
      // Upper address bits must be held for the whole burst. With NB > 1 the bank hash XORs the top
      // clog2(NB) address bits, so aliases of one SRAM word would land in different banks: keep those 0.
      if ($urandom % 2) a = a | ({$urandom} & 32'hFFFF_F000 & ~(32'hFFFF_FFFF << (AW - clog2f(NB))));
    end
  endtask

  // ---------------- drivers ----------------
  int aw_idx, w_idx, ar_idx, b_got, r_got, w_cur;
  bit aw_en, w_en, ar_en;
  int aw_gap, w_gap, ar_gap;
  bit b_rdy_q, r_rdy_q;
  longint cyc;
  longint t_first, t_last;
  bit t_first_set;
  int exp_b_idx;

  function automatic int next_gap(input int pct);
    next_gap = (max_gap > 0 && ($urandom % 100 < pct)) ? urand(1, max_gap) : 0;
  endfunction

  task automatic load_aw(input int i);
    begin awaddr <= aw_addr[i]; awlen <= aw_len[i]; awsize <= aw_size[i]; awburst <= aw_burst[i]; awid <= aw_id[i]; awvalid <= 1'b1;
      if (!t_first_set) begin t_first = cyc; t_first_set = 1; end end
  endtask
  task automatic load_ar(input int i);
    begin araddr <= ar_addr[i]; arlen <= ar_len[i]; arsize <= ar_size[i]; arburst <= ar_burst[i]; arid <= ar_id[i]; arvalid <= 1'b1;
      if (!t_first_set) begin t_first = cyc; t_first_set = 1; end end
  endtask
  task automatic load_w(input int i);
    begin wdata <= wb_data[i]; wstrb <= wb_strb[i]; wlast <= wb_last[i]; wvalid <= 1'b1;
      if (!t_first_set) begin t_first = cyc; t_first_set = 1; end end
  endtask

  always @(posedge clk) begin
    cyc <= cyc + 1;
    if (!rst_n) begin
      awvalid <= 0; wvalid <= 0; arvalid <= 0; aw_idx = 0; w_idx = 0; ar_idx = 0; aw_gap = 0; w_gap = 0; ar_gap = 0;
    end else begin
      // AW
      if (awvalid && awready) begin
        aw_idx = aw_idx + 1; aw_gap = next_gap(gap_pct_aw);
        if (aw_idx < n_aw && aw_gap == 0 && aw_en) load_aw(aw_idx); else awvalid <= 0;
      end else if (!awvalid) begin
        if (aw_gap > 0) aw_gap = aw_gap - 1;
        else if (aw_idx < n_aw && aw_en) load_aw(aw_idx);
      end
      // W
      if (wvalid && wready) begin
        w_idx = w_idx + 1; w_gap = next_gap(gap_pct_w);
        if (w_idx < n_wb && w_gap == 0 && w_en) load_w(w_idx); else wvalid <= 0;
      end else if (!wvalid) begin
        if (w_gap > 0) w_gap = w_gap - 1;
        else if (w_idx < n_wb && w_en) load_w(w_idx);
      end
      // AR
      if (arvalid && arready) begin
        ar_idx = ar_idx + 1; ar_gap = next_gap(gap_pct_ar);
        if (ar_idx < n_ar && ar_gap == 0 && ar_en) load_ar(ar_idx); else arvalid <= 0;
      end else if (!arvalid) begin
        if (ar_gap > 0) ar_gap = ar_gap - 1;
        else if (ar_idx < n_ar && ar_en) load_ar(ar_idx);
      end
    end
  end

  // ready generators (registered, so the DUT sees a stable value in the cycle)
  always @(posedge clk) begin
    if (!rst_n) begin bready <= 0; rready <= 0; end
    else begin
      bready <= (rdy_pct_b >= 100) ? 1'b1 : ($urandom % 100 < rdy_pct_b);
      rready <= (rdy_pct_r >= 100) ? 1'b1 : ($urandom % 100 < rdy_pct_r);
    end
  end

  // ---------------- B / R monitors + protocol checks ----------------
  logic [IW-1:0] bid_q; logic [1:0] bresp_q; logic bvalid_q, bready_q;
  logic [IW-1:0] rid_q; logic [DW-1:0] rdata_q; logic [1:0] rresp_q; logic rlast_q, rvalid_q, rready_q;
  int bn;

  always @(posedge clk) if (!rst_n) begin
    bvalid_q <= 1'b0; rvalid_q <= 1'b0; bready_q <= 1'b0; rready_q <= 1'b0;
  end else begin
    // stability of valid payloads while stalled
    if (bvalid_q && !bready_q) begin
      checks++; if (!bvalid || bid !== bid_q || bresp !== bresp_q) begin errors++; $display("[%0t] ERR B payload/valid changed while stalled", $time); end
    end
    if (rvalid_q && !rready_q) begin
      checks++; if (!rvalid || rid !== rid_q || rdata !== rdata_q || rresp !== rresp_q || rlast !== rlast_q) begin errors++; $display("[%0t] ERR R payload/valid changed while stalled", $time); end
    end
    bvalid_q <= bvalid; bready_q <= bready; bid_q <= bid; bresp_q <= bresp;
    rvalid_q <= rvalid; rready_q <= rready; rid_q <= rid; rdata_q <= rdata; rresp_q <= rresp; rlast_q <= rlast;
    // X checks on handshake controls
    if (^{awready, wready, arready, bvalid, rvalid} === 1'bx) begin errors++; $display("[%0t] ERR X on handshake control", $time); end
    if (^{bid, bresp, rid, rdata, rresp, rlast} === 1'bx) begin errors++; $display("[%0t] ERR X on B/R payload (valid b=%0d r=%0d)", $time, bvalid, rvalid); end
`ifdef CHECK_RDATA_IDLE
    // 2-state simulators: stands in for the X check above, the RTL drives RDATA to 0 while RVALID is low
    if (!rvalid && rdata != 0) begin errors++; $display("[%0t] ERR RDATA not 0 while RVALID is low", $time); end
`endif
    // B channel
    if (bvalid && bready) begin
      checks++;
      if (b_got >= n_aw) begin errors++; $display("[%0t] ERR extra B", $time); end
      else begin
        if (w_idx < aw_end[b_got]) begin errors++; $display("[%0t] ERR B for burst %0d before its W data was accepted (w_idx=%0d need %0d)", $time, b_got, w_idx, aw_end[b_got]); end
        if (aw_idx < b_got + 1) begin errors++; $display("[%0t] ERR B for burst %0d before AW accepted", $time, b_got); end
        if (bid !== aw_id[b_got]) begin errors++; $display("[%0t] ERR bid %h exp %h (burst %0d)", $time, bid, aw_id[b_got], b_got); end
        if (bresp !== (aw_err[b_got] ? 2'b10 : 2'b00)) begin errors++; $display("[%0t] ERR bresp %b burst %0d err=%0d", $time, bresp, b_got, aw_err[b_got]); end
      end
      b_got++; t_last = cyc;
    end
    // R channel
    if (rvalid && rready) begin
      checks++;
      if (r_got >= n_rb) begin errors++; $display("[%0t] ERR extra R", $time); end
      else begin
        if (ar_idx < rb_bidx[r_got] + 1) begin errors++; $display("[%0t] ERR R beat %0d before AR accepted", $time, r_got); end
        if (rid !== rb_id[r_got]) begin errors++; $display("[%0t] ERR rid %h exp %h beat %0d", $time, rid, rb_id[r_got], r_got); end
        if (rlast !== rb_last[r_got]) begin errors++; $display("[%0t] ERR rlast beat %0d", $time, r_got); end
        if (rresp !== rb_resp[r_got]) begin errors++; $display("[%0t] ERR rresp %b exp %b beat %0d", $time, rresp, rb_resp[r_got], r_got); end
        if (rb_resp[r_got] == 2'b00 && rdata !== rb_data[r_got]) begin errors++; $display("[%0t] ERR rdata %h exp %h beat %0d | burst %0d addr %h len %0d size %0d type %0d id %h beat-in-burst %0d", $time, rdata, rb_data[r_got], r_got, rb_bidx[r_got], ar_addr[rb_bidx[r_got]], ar_len[rb_bidx[r_got]], ar_size[rb_bidx[r_got]], ar_burst[rb_bidx[r_got]], ar_id[rb_bidx[r_got]], rb_beat[r_got]); end
      end
      r_got++; t_last = cyc;
    end
  end

`ifdef DBGWORD
  always @(posedge clk) for (int k = 0; k < NB; k++)
    if ((s_we[k] || s_oe[k]) && ((s_addr[k] / 4) % (SRAM_BYTES/4)) == `DBGWORD)
      $display("[%0t] SRAM b%0d we=%b oe=%b addr=%h wdata=%h wstrb=%b rst_n=%b", $time, k, s_we[k], s_oe[k], s_addr[k], s_wdata[k], s_wstrb[k], rst_n);
  always @(negedge rst_n) $display("[%0t] --- reset asserted", $time);
`endif
  // SRAM address monitor: beat order is fixed per direction, so compare the n-th issued write / read
  // with the n-th expected address (full width).
  always @(posedge clk) if (rst_n) begin
    for (int k = 0; k < NB; k++) begin
      if (s_we[k]) begin
        checks++;
        if (p_wq >= n_wq) begin errors++; $display("[%0t] ERR extra SRAM write", $time); end
        else begin
          if ((s_addr[k] & ~(AW'(SW) - 1)) !== wq_addr[p_wq]) begin
            errors++; $display("[%0t] ERR SRAM write addr %h expected %h (beat %0d)", $time, s_addr[k], wq_addr[p_wq], p_wq);
          end
          p_wq++;
        end
      end
      if (s_oe[k]) begin
        checks++;
        if (p_rq >= n_rq) begin errors++; $display("[%0t] ERR extra SRAM read", $time); end
        else begin
          if (rq_chk[p_rq] && (s_addr[k] & ~(AW'(SW) - 1)) !== rq_addr[p_rq]) begin
            errors++; $display("[%0t] ERR SRAM read addr %h expected %h (beat %0d)", $time, s_addr[k], rq_addr[p_rq], p_rq);
          end
          p_rq++;
        end
      end
    end
  end
  // transaction-level outstanding counters (AR accepted - RLAST delivered, AW accepted - B delivered)
  int ar_out, aw_out, ar_out_max, aw_out_max;
  always @(posedge clk) begin
    if (!rst_n) begin ar_out = 0; aw_out = 0; end
    else begin
      ar_out = ar_out + ((arvalid && arready) ? 1 : 0) - ((rvalid && rready && rlast) ? 1 : 0);
      aw_out = aw_out + ((awvalid && awready) ? 1 : 0) - ((bvalid && bready) ? 1 : 0);
      if (ar_out > ar_out_max) ar_out_max = ar_out;
      if (aw_out > aw_out_max) aw_out_max = aw_out;
    end
  end
  // stop a badly broken run early (mutation testing)
  always @(posedge clk) if (errors > 200) begin $display("TB FAIL aborted  errors=%0d", errors); $finish; end
`ifdef CHECK_CRED
  // Read-credit invariant of AXI_SRAM_3RD (beat accounting, white-box):
  //   free credits + R-FIFO occupancy + beat in the SRAM read pipeline == R-FIFO entries
  // so the R FIFO can never overflow and no entry is ever lost or double counted.
  int RPW;
  initial RPW = u_dut.LPARA_R_PTR_WD;
  int occ_r;
  always @(posedge clk) if (rst_n) begin
    occ_r = (u_dut.u_rfifo.wr_ptr - u_dut.u_rfifo.rd_ptr) & ((2 << RPW) - 1);
    checks++;
    if (int'(u_dut.u_sram_fanout.reg_rbeat_cred) + occ_r + int'(u_dut.u_sram_fanout.o_reg_rd_pending) !== (1 << RPW)) begin
      errors++; $display("[%0t] ERR read credit invariant: cred=%0d occ=%0d pend=%0d depth=%0d", $time,
                         u_dut.u_sram_fanout.reg_rbeat_cred, occ_r, u_dut.u_sram_fanout.o_reg_rd_pending, 1 << RPW);
    end
  end
`endif
  // ---------------- run control ----------------
  task automatic do_reset;
    begin
      aw_en = 0; w_en = 0; ar_en = 0; t_first_set = 0;
      rst_n = 0; repeat (4) @(posedge clk);
      for (int i = 0; i < SRAM_BYTES; i++) ref_mem[i] = 8'h00;   // SRAM model clears on reset
      b_got = 0; r_got = 0; p_wq = 0; p_rq = 0;
      @(negedge clk); rst_n = 1; @(posedge clk);
      checks++;
      if (bvalid !== 1'b0 || rvalid !== 1'b0 || (|s_we) !== 1'b0 || (|s_oe) !== 1'b0) begin errors++; $display("[%0t] ERR DUT not idle after reset (bvalid=%b rvalid=%b we=%b oe=%b)", $time, bvalid, rvalid, s_we, s_oe); end
    end
  endtask

  // run current tables; returns when all responses are in (or timeout)
  task automatic run_tables(input string name, input bit verbose);
    longint t0; int to;
    begin
      b_got = 0; r_got = 0; aw_idx = 0; w_idx = 0; ar_idx = 0; t_first_set = 0; aw_gap = 0; w_gap = 0; ar_gap = 0;
      @(posedge clk); t0 = cyc; ar_out_max = 0; aw_out_max = 0;
      aw_en = 1; w_en = 1; ar_en = 1;
      to = 0;
      while ((b_got < n_aw || r_got < n_rb) && to < 60000) begin @(posedge clk); to++; end
      if (to >= 60000) begin errors++; $display("ERR TIMEOUT in %s (b %0d/%0d r %0d/%0d)", name, b_got, n_aw, r_got, n_rb); $display("TB FAIL aborted  timeout"); $finish; end
      aw_en = 0; w_en = 0; ar_en = 0;
      repeat (5) @(posedge clk);
      if (verbose) $display("  %-34s : %6d cycles  (W beats %5d, R beats %5d)  W %0.3f  R %0.3f  tot %0.3f beats/cyc  max-outstanding AR %0d AW %0d",
                    name, t_last - t_first + 1, n_wb, n_rb,
                    real'(n_wb) / real'(t_last - t_first + 1), real'(n_rb) / real'(t_last - t_first + 1),
                    real'(n_wb + n_rb) / real'(t_last - t_first + 1), ar_out_max, aw_out_max);
    end
  endtask

  // latency probes
  task automatic probe_latency;
    longint t_aw, t_w, t_b, t_ar, t_r;
    begin
      // write: AW and W presented together, single beat
      do_reset(); clear_tables(); max_gap = 0; rdy_pct_b = 100; rdy_pct_r = 100;
      add_write(32'h40, 0, 2, 1, 4'h3, 1);
      aw_idx = 0; w_idx = 0; b_got = 0; t_first_set = 0; @(posedge clk);
      aw_en = 1; w_en = 1; t_aw = cyc;
      while (b_got < 1) @(posedge clk);
      aw_en = 0; w_en = 0; $display("  single write latency (AWVALID->BVALID)     : %0d cycles", t_last - t_aw);
      repeat (5) @(posedge clk);
      // read
      clear_tables(); add_read(32'h40, 0, 2, 1, 4'h5);
      ar_idx = 0; r_got = 0; t_first_set = 0; @(posedge clk);
      ar_en = 1; t_ar = cyc;
      while (r_got < 1) @(posedge clk);
      ar_en = 0; $display("  single read  latency (ARVALID->RVALID)     : %0d cycles", t_last - t_ar);
      repeat (5) @(posedge clk);
    end
  endtask

  // ---------------- scenarios ----------------
  task automatic perf_all;
    logic [AW-1:0] a;
    begin
      max_gap = 0; gap_pct_aw = 0; gap_pct_w = 0; gap_pct_ar = 0; rdy_pct_b = 100; rdy_pct_r = 100;
      $display("PERF  NB=%0d FIFO_DEPTH=%0d", NB, `FD);
      probe_latency();
      // S1 single-beat writes
      do_reset(); clear_tables(); for (int i = 0; i < 256; i++) add_write((i*4) % SRAM_BYTES, 0, 2, 1, i[3:0], 1);
      run_tables("W  256 x 1-beat INCR", 1);
      // S2 16-beat writes
      do_reset(); clear_tables(); for (int i = 0; i < 64; i++) add_write((i*64) % SRAM_BYTES, 15, 2, 1, i[3:0], 1);
      run_tables("W  64 x 16-beat INCR", 1);
      // S3 256-beat writes
      do_reset(); clear_tables(); for (int i = 0; i < 4; i++) add_write(0, 255, 2, 1, i[3:0], 1);
      run_tables("W  4 x 256-beat INCR", 1);
      // S4 single-beat reads
      do_reset(); clear_tables(); for (int i = 0; i < 256; i++) add_read((i*4) % SRAM_BYTES, 0, 2, 1, i[3:0]);
      run_tables("R  256 x 1-beat INCR", 1);
      // S5 16-beat reads
      do_reset(); clear_tables(); for (int i = 0; i < 64; i++) add_read((i*64) % SRAM_BYTES, 15, 2, 1, i[3:0]);
      run_tables("R  64 x 16-beat INCR", 1);
      // S6 256-beat reads
      do_reset(); clear_tables(); for (int i = 0; i < 4; i++) add_read(0, 255, 2, 1, i[3:0]);
      run_tables("R  4 x 256-beat INCR", 1);
      // S7 mixed R+W (disjoint halves, lock-step)
      do_reset(); clear_tables();
      for (int i = 0; i < 32; i++) add_write(2048 + i*64, 15, 2, 1, i[3:0], 1);
      for (int i = 0; i < 32; i++) add_read(i*64, 15, 2, 1, i[3:0]);
      run_tables("RW 32 x 16-beat each, disjoint", 1);
      // S8 mixed single beat R+W
      do_reset(); clear_tables();
      for (int i = 0; i < 128; i++) add_write(2048 + i*4, 0, 2, 1, i[3:0], 1);
      for (int i = 0; i < 128; i++) add_read(i*4, 0, 2, 1, i[3:0]);
      run_tables("RW 128 x 1-beat each, disjoint", 1);
      // S9 mixed with odd word offset between streams (bank-friendly)
      do_reset(); clear_tables();
      for (int i = 0; i < 31; i++) add_write(2048 + 4 + i*64, 15, 2, 1, i[3:0], 1);
      for (int i = 0; i < 32; i++) add_read(i*64, 15, 2, 1, i[3:0]);
      run_tables("RW 32 x 16-beat, +1 word offset", 1);
      // S10 writes with W data arriving late / reads with slow rready (50%)
      do_reset(); clear_tables(); rdy_pct_r = 50; rdy_pct_b = 50;
      for (int i = 0; i < 64; i++) add_read((i*64) % SRAM_BYTES, 15, 2, 1, i[3:0]);
      run_tables("R  64 x 16-beat, RREADY 50%", 1);
      do_reset(); clear_tables(); rdy_pct_r = 10; rdy_pct_b = 100;
      for (int i = 0; i < 64; i++) add_read((i*4) % SRAM_BYTES, 0, 2, 1, i[3:0]);
      run_tables("R  64 x 1-beat, RREADY 10%", 1);
      do_reset(); clear_tables(); rdy_pct_r = 10; rdy_pct_b = 100;
      for (int i = 0; i < 32; i++) add_read((i*64) % SRAM_BYTES, 15, 2, 1, i[3:0]);
      run_tables("R  32 x 16-beat, RREADY 10%", 1);
      do_reset(); clear_tables(); rdy_pct_r = 10; rdy_pct_b = 100;
      for (int i = 0; i < 4; i++) add_read(0, 255, 2, 1, i[3:0]);
      run_tables("R  4 x 256-beat, RREADY 10%", 1);
      do_reset(); clear_tables(); rdy_pct_r = 100; rdy_pct_b = 50;
      for (int i = 0; i < 256; i++) add_write((i*4) % SRAM_BYTES, 0, 2, 1, i[3:0], 1);
      run_tables("W  256 x 1-beat, BREADY 50%", 1);
      rdy_pct_r = 100; rdy_pct_b = 100;
    end
  endtask

  // traffic in flight, abrupt reset, then check the DUT works again
  task automatic interrupted_run;
    logic [AW-1:0] a; logic [LW-1:0] len; logic [2:0] sz; logic [1:0] bt; int n;
    begin
      do_reset(); clear_tables();
      n = urand(6, 16);
      // disjoint regions: AXI gives no ordering between the R and W channels
      for (int i = 0; i < n; i++) begin rand_burst(2048, SRAM_BYTES, 0, a, len, sz, bt); add_write(a, len, sz, bt, urand(0,15), 1); end
      for (int i = 0; i < n; i++) begin rand_burst(0, 2048, 0, a, len, sz, bt); add_read(a, len, sz, bt, urand(0,15)); end
      b_got = 0; r_got = 0; aw_idx = 0; w_idx = 0; ar_idx = 0; t_first_set = 0; aw_gap = 0; w_gap = 0; ar_gap = 0;
      @(posedge clk); aw_en = 1; w_en = 1; ar_en = 1;
      repeat (urand(5, 80)) @(posedge clk);
      do_reset();                                  // reset with transactions in flight
      clear_tables();
      for (int i = 0; i < 6; i++) begin rand_burst(0, SRAM_BYTES, 0, a, len, sz, bt); add_write(a, len, sz, bt, urand(0,15), 1); end
      run_tables("post-reset writes", 0);
      clear_tables();
      for (int i = 0; i < 6; i++) begin rand_burst(0, SRAM_BYTES, 0, a, len, sz, bt); add_read(a, len, sz, bt, urand(0,15)); end
      run_tables("post-reset reads", 0);
    end
  endtask

  task automatic rand_all(input int nrounds);
    logic [AW-1:0] a; logic [LW-1:0] len; logic [2:0] sz; logic [1:0] bt; int n;
    begin
      $display("RAND  NB=%0d FIFO_DEPTH=%0d rounds=%0d", NB, `FD, nrounds);
      for (int rnd = 0; rnd < nrounds; rnd++) begin
        // random knobs per round
        max_gap = ($urandom % 3 == 0) ? 0 : urand(1, 6);
        gap_pct_aw = urand(0, 70); gap_pct_w = urand(0, 70); gap_pct_ar = urand(0, 70);
        rdy_pct_b = ($urandom % 3 == 0) ? 100 : urand(10, 90); rdy_pct_r = ($urandom % 3 == 0) ? 100 : urand(10, 90);
        if (rnd % 3 == 0) interrupted_run();
        do_reset(); clear_tables();
        // phase 1: writes anywhere
        n = urand(10, 40);
        for (int i = 0; i < n; i++) begin rand_burst(0, SRAM_BYTES, 1, a, len, sz, bt); add_write(a, len, sz, bt, urand(0,15), ($urandom % 3 != 0)); end
        run_tables("phase1 writes", 0);
        // phase 2: writes (upper half) concurrent with reads (lower half)
        clear_tables(); b_got = 0; r_got = 0;
        n = urand(10, 30);
        for (int i = 0; i < n; i++) begin rand_burst(2048, SRAM_BYTES, 1, a, len, sz, bt); add_write(a, len, sz, bt, urand(0,15), ($urandom % 3 != 0)); end
        n = urand(10, 30);
        for (int i = 0; i < n; i++) begin rand_burst(0, 2048, 1, a, len, sz, bt); add_read(a, len, sz, bt, urand(0,15)); end
        run_tables("phase2 rw", 0);
        // phase 3: read back everything
        clear_tables();
        n = urand(10, 40);
        for (int i = 0; i < n; i++) begin rand_burst(0, SRAM_BYTES, 1, a, len, sz, bt); add_read(a, len, sz, bt, urand(0,15)); end
        for (int i = 0; i < 16; i++) add_read(i * 256, 63, 2, 1, i[3:0]);        // sweep (256 B each)
        run_tables("phase3 readback", 0);
      end
    end
  endtask

  string mode; int rounds;
  initial begin
    errors = 0; checks = 0; cyc = 0; aw_en = 0; w_en = 0; ar_en = 0; n_aw = 0; n_wb = 0; n_ar = 0; n_rb = 0;
    awvalid = 0; wvalid = 0; arvalid = 0; awaddr = 0; araddr = 0; wdata = 0; wstrb = 0; wlast = 0; awlen = 0; arlen = 0;
    awsize = 0; arsize = 0; awburst = 0; arburst = 0; awid = 0; arid = 0; bready = 0; rready = 0;
    max_gap = 0; gap_pct_aw = 0; gap_pct_w = 0; gap_pct_ar = 0; rdy_pct_b = 100; rdy_pct_r = 100;
    if (!$value$plusargs("MODE=%s", mode)) mode = "rand";
    if (!$value$plusargs("ROUNDS=%d", rounds)) rounds = 30;
    if ($value$plusargs("SEED=%d", seed_v)) begin int dummy; dummy = $urandom(seed_v); end
    repeat (3) @(posedge clk);
    if (mode == "perf") perf_all(); else rand_all(rounds);
    $display("TB %s  mode=%s NB=%0d FD=%0d  checks=%0d errors=%0d", (errors == 0) ? "PASS" : "FAIL", mode, NB, `FD, checks, errors);
    $finish;
  end

  initial begin #200000000; $display("TB FAIL global timeout"); $finish; end
endmodule
