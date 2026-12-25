`timescale 1ns/1ps
// Self-checking AXI4 master + scoreboard for m_vlsi_axi4_sram (works on baseline and optimized RTL).
// +MODE=perf   : directed always-ready scenarios, prints cycles / beats-per-cycle / latency
// +MODE=rand   : constrained-random traffic with random valid gaps / ready back-pressure
// +MODE=fault  : ECC fault injection (single/double bit flips, address faults, RMW scrub / skip)
// Compile-time: -DNB=<banks> -DFD=<PARA_FIFO_DEPTH> -DBWE=<macro has strobe> -DRMWF=<fast rmw>
//               -DECC=<ecc on> -DGRAN=<ecc data bits> [-DOPT_PARAMS="..."]
`ifndef ASIL
 `define ASIL 0
`endif
`ifndef BWE
 `define BWE 1
`endif
`ifndef RMWF
 `define RMWF 0
`endif
`ifndef ECC
 `define ECC 0
`endif
`ifndef GRAN
 `define GRAN 32
`endif
`ifndef NB
 `define NB 1
`endif
`ifndef FD
 `define FD 8
`endif
`ifndef DWID
 `define DWID 32
`endif
`ifndef TMO
 `define TMO 64
`endif
// -DARQ0 builds the bridge without the AR transaction queue
`ifdef ARQ0
 `define ARQ 0
`else
 `define ARQ 4
`endif

module tb_axi_sram;
  localparam int DW = `DWID, AW = 32, IW = 4, LW = 8;
  localparam int SW = DW/8;
  localparam int NB = `NB;
  localparam int SRAM_BYTES = 1024 * SW;   // 1024 words: all PARA_SRAM_IDX_WD bits address real words
  localparam int BWE = `BWE, RMWF = `RMWF, ECC = `ECC, GRAN = `GRAN, IDX = 10;
  localparam int NG  = ECC ? DW / GRAN : 1;
  localparam int CB  = !ECC ? 0 : ((GRAN + IDX <= 4) ? 4 : (GRAN + IDX <= 11) ? 5 : (GRAN + IDX <= 26) ? 6 :
                                   (GRAN + IDX <= 57) ? 7 : (GRAN + IDX <= 120) ? 8 : 9);
  localparam int SDW = DW + NG * CB;
  localparam int MGW = (BWE == 0) ? 1 : (ECC ? NG : SW);
  localparam int GBM = SW / MGW;          // bytes per macro strobe group
  localparam int GBE = ECC ? GRAN / 8 : SW; // bytes per ECC code word
  localparam int WORDS = SRAM_BYTES / SW;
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

  logic [NB-1:0][AW-1:0] s_addr; logic [NB-1:0][SDW-1:0] s_wdata; logic [NB-1:0][MGW-1:0] s_wstrb;
  logic [NB-1:0] s_we, s_oe; logic [NB-1:0][SDW-1:0] s_rdata;
  logic safe_ce, safe_ue, safe_flt; logic [7:0] safe_src;

  m_vlsi_axi4_sram #(.PARA_DATA_WD(DW), .PARA_ADDR_WD(AW), .PARA_ID_WD(IW), .PARA_LEN_WD(LW),
                     .PARA_FIFO_DEPTH(`FD), .PARA_NUM_BANKS(NB),
                     .PARA_SRAM_BYTE_WE(BWE), .PARA_RMW_FAST(RMWF), .PARA_ECC_EN(ECC), .PARA_ECC_GRAN(GRAN), .PARA_SRAM_IDX_WD(IDX), .PARA_SAFETY_LEVEL(`ASIL), .PARA_SAFE_TMO(`TMO), .PARA_AR_QUEUE_DEPTH(`ARQ)
                     `ifdef OPT_PARAMS , `OPT_PARAMS `endif ) u_dut (
    .i_clk(clk), .i_rst_n(rst_n),
    .i_awaddr(awaddr), .i_awvalid(awvalid), .o_awready(awready), .i_awburst(awburst), .i_awlen(awlen), .i_awid(awid), .i_awsize(awsize),
    .i_wdata(wdata), .i_wstrb(wstrb), .i_wvalid(wvalid), .o_wready(wready), .i_wlast(wlast),
    .o_bid(bid), .o_bresp(bresp), .o_bvalid(bvalid), .i_bready(bready),
    .i_araddr(araddr), .i_arvalid(arvalid), .o_arready(arready), .i_arburst(arburst), .i_arlen(arlen), .i_arid(arid), .i_arsize(arsize),
    .o_rid(rid), .o_rdata(rdata), .o_rresp(rresp), .o_rvalid(rvalid), .o_rlast(rlast), .i_rready(rready),
    .o_sram_addr(s_addr), .o_sram_wdata(s_wdata), .o_sram_wstrb(s_wstrb), .o_sram_we(s_we), .o_sram_oe(s_oe), .i_sram_rdata(s_rdata),
    .o_safe_ce(safe_ce), .o_safe_ue(safe_ue), .o_safe_flt(safe_flt), .o_safe_src(safe_src));

  generate for (genvar g = 0; g < NB; g++) begin : g_sram
    m_vlsi_sram4 #(.PARA_DATA_WD(DW), .PARA_ADDR_WD(AW), .PARA_SRAM_BYTES(SRAM_BYTES), .PARA_SDW(SDW), .PARA_MGW(MGW),
                   .PARA_ECC_EN(ECC), .PARA_GRAN(GRAN), .PARA_NG(NG), .PARA_CB(CB), .PARA_IDX_WD(IDX)) u_sram (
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

  // fault model (ECC runs): per word one faulty code word and its kind (0 none, 1 single bit, 2 double bit)
  bit fault_en, addr_fault, sfault_en, hung;
  int to_lim = 60000;
  int fk [0:WORDS-1]; int fg [0:WORDS-1];
  bit aw_ue [0:MAXT-1];
  int exp_ce, exp_ue;
  int wstrb_force;                    // -1: random strobes, else fixed strobe value
  int n_rmw_exp;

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

  function automatic bit is_partial(input logic [SW-1:0] st);
    int c; bit p;
    begin
      p = 0;
      if (MGW == 1) p = (st != 0) && (st != '1);
      else for (int g = 0; g < MGW; g++) begin
        c = 0; for (int b = 0; b < GBM; b++) c += st[g*GBM + b];
        if (c != 0 && c != GBM) p = 1;
      end
      is_partial = p;
    end
  endfunction

  // ---- table generation ----
  task automatic add_write(input logic [AW-1:0] a, input logic [LW-1:0] len, input logic [2:0] sz, input logic [1:0] bt,
                           input logic [IW-1:0] id, input bit full_strb);
    int t; logic e; logic [AW-1:0] ba, wa; logic [DW-1:0] d; logic [SW-1:0] s;
    int wi, cnt, kind; bit skip, part, touched;
    begin
      t = n_aw; e = burst_err(a, sz, bt); aw_ue[t] = 0;
      aw_addr[t] = a; aw_len[t] = len; aw_size[t] = sz; aw_burst[t] = bt; aw_id[t] = id; aw_err[t] = e;
      for (int n = 0; n <= len; n++) begin
        d = {$urandom, $urandom}; s = full_strb ? '1 : SW'($urandom);
        if (s == 0 && !full_strb && ($urandom % 8 != 0)) s = 1;
        if (wstrb_force >= 0) s = SW'(wstrb_force);
        wb_data[n_wb] = d; wb_strb[n_wb] = s; wb_last[n_wb] = (n == len);
        if (!e) begin
          ba = beat_addr(a, sz, len, bt, n); wa = ba & ~(AW'(SW) - 1);
          skip = 0; part = is_partial(s);
          if (part) n_rmw_exp++;
          if (fault_en) begin
            wi = (wa / SW) % WORDS; kind = addr_fault ? 2 : fk[wi];
            if (kind != 0) begin
              cnt = 0; for (int b = 0; b < GBE; b++) cnt += s[(addr_fault ? 0 : fg[wi]) * GBE + b];
              touched = (MGW == 1 || addr_fault) ? (s != 0) : (cnt != 0);
              if (part && touched) begin
                if (kind == 1) begin exp_ce++; fk[wi] = 0; end
                else begin exp_ue++; skip = 1; aw_ue[t] = 1; end
              end else if (!part && !addr_fault) begin
                if (MGW == 1) begin if (s != 0) fk[wi] = 0; end
                else if (cnt == GBE) fk[wi] = 0;
              end
            end
          end
          if (!skip) for (int b = 0; b < SW; b++) if (s[b]) ref_mem[(wa + b) % SRAM_BYTES] = d[b*8 +: 8];
          if (!(MGW == 1 && s == 0)) begin wq_addr[n_wq] = wa; n_wq++; end
        end
        n_wb++;
      end
      aw_end[t] = n_wb;
      n_aw++;
    end
  endtask

  task automatic add_read(input logic [AW-1:0] a, input logic [LW-1:0] len, input logic [2:0] sz, input logic [1:0] bt,
                          input logic [IW-1:0] id);
    int t; logic e; logic [AW-1:0] ba, wa; logic [DW-1:0] d; int wi, kind;
    begin
      t = n_ar; e = burst_err(a, sz, bt);
      ar_addr[t] = a; ar_len[t] = len; ar_size[t] = sz; ar_burst[t] = bt; ar_id[t] = id;
      for (int n = 0; n <= len; n++) begin
        if (!e) begin
          ba = beat_addr(a, sz, len, bt, n); wa = ba & ~(AW'(SW) - 1);
          for (int b = 0; b < SW; b++) d[b*8 +: 8] = ref_mem[(wa + b) % SRAM_BYTES];
        end else d = '0;
        rq_addr[n_rq] = e ? '0 : wa; rq_chk[n_rq] = !e; n_rq++;
        kind = 0;
        if (fault_en && !e) begin
          wi = (wa / SW) % WORDS; kind = addr_fault ? 2 : fk[wi];
          if (kind == 1) exp_ce++; else if (kind == 2) exp_ue++;
        end
        rb_data[n_rb] = d; rb_id[n_rb] = id; rb_last[n_rb] = (n == len); rb_resp[n_rb] = (e || kind == 2) ? 2'b10 : 2'b00; rb_bidx[n_rb] = t; rb_beat[n_rb] = n;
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
                                             : (a + (bt == 2'b00 ? 0 : bytes) > hi)) ||
                                (bt == 2'b01 && (a >> 12) != ((a + bytes - 1) >> 12)) ));       // AXI 4 KB rule
      if (tries >= 50) begin len = 0; bt = 2'b01; a = lo & ~(sb - 1); end
      // Upper address bits must be held for the whole burst. With NB > 1 the bank hash XORs the top
      // clog2(NB) address bits, so aliases of one SRAM word would land in different banks: keep those 0.
      if ($urandom % 2) a = a | ({$urandom} & ~32'(SRAM_BYTES - 1) & ~(32'hFFFF_FFFF << (AW - clog2f(NB))));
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

  // ---------------- handshake trace (+TRACE=<file>) ----------------
  // One line per cycle with any AXI handshake or SRAM access. Runs of the same seed on builds that differ only
  // in ECC / safety level must give identical files.
  int trfd = 0; string trname;
  initial if ($value$plusargs("TRACE=%s", trname)) trfd = $fopen(trname, "w");
  always @(posedge clk) if (trfd != 0 && rst_n)
    if ((awvalid && awready) || (wvalid && wready) || (bvalid && bready) || (arvalid && arready) ||
        (rvalid && rready) || (|s_we) || (|s_oe))
      $fdisplay(trfd, "%0d %b%b%b%b%b we=%b oe=%b", cyc, awvalid && awready, wvalid && wready, bvalid && bready,
                arvalid && arready, rvalid && rready, s_we, s_oe);

  // responses of the current tables, for checks that compare them directly
  logic [1:0] b_log [0:MAXT-1]; logic [1:0] r_log [0:MAXB-1];
  bit overlap_en;       // reads overlap writes: every byte may be the old or the new value
  bit rec_only;         // the response is recorded and judged by the caller (behaviour not predicted here)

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
    // B channel
    if (bvalid && bready) begin
      checks++;
      if (b_got >= n_aw) begin errors++; $display("[%0t] ERR extra B", $time); end
      else begin
        if (w_idx < aw_end[b_got]) begin errors++; $display("[%0t] ERR B for burst %0d before its W data was accepted (w_idx=%0d need %0d)", $time, b_got, w_idx, aw_end[b_got]); end
        if (aw_idx < b_got + 1) begin errors++; $display("[%0t] ERR B for burst %0d before AW accepted", $time, b_got); end
        if (bid !== aw_id[b_got]) begin errors++; $display("[%0t] ERR bid %h exp %h (burst %0d)", $time, bid, aw_id[b_got], b_got); end
        if (bresp !== ((aw_err[b_got] || aw_ue[b_got]) ? 2'b10 : 2'b00)) begin errors++; $display("[%0t] ERR bresp %b burst %0d err=%0d ue=%0d", $time, bresp, b_got, aw_err[b_got], aw_ue[b_got]); end
      end
      b_log[b_got % MAXT] = bresp;
      b_got++; t_last = cyc;
    end
    // R channel
    if (rvalid && rready) begin
      checks++;
      if (r_got >= n_rb) begin errors++; $display("[%0t] ERR extra R", $time); end
      else if (!rec_only) begin
        if (ar_idx < rb_bidx[r_got] + 1) begin errors++; $display("[%0t] ERR R beat %0d before AR accepted", $time, r_got); end
        if (rid !== rb_id[r_got]) begin errors++; $display("[%0t] ERR rid %h exp %h beat %0d", $time, rid, rb_id[r_got], r_got); end
        if (rlast !== rb_last[r_got]) begin errors++; $display("[%0t] ERR rlast beat %0d", $time, r_got); end
        if (rresp !== rb_resp[r_got]) begin errors++; $display("[%0t] ERR rresp %b exp %b beat %0d", $time, rresp, rb_resp[r_got], r_got); end
        if (overlap_en) begin
          for (int b = 0; b < SW; b++)
            if (rdata[b*8 +: 8] !== rb_data[r_got][b*8 +: 8] && rdata[b*8 +: 8] !== ref_mem[(rq_addr[r_got] + b) % SRAM_BYTES]) begin
              errors++; $display("[%0t] ERR overlap read byte %0d of beat %0d is neither old nor new", $time, b, r_got); end
        end else if (rb_resp[r_got] == 2'b00 && rdata !== rb_data[r_got]) begin errors++; $display("[%0t] ERR rdata %h exp %h beat %0d | burst %0d addr %h len %0d size %0d type %0d id %h beat-in-burst %0d", $time, rdata, rb_data[r_got], r_got, rb_bidx[r_got], ar_addr[rb_bidx[r_got]], ar_len[rb_bidx[r_got]], ar_size[rb_bidx[r_got]], ar_burst[rb_bidx[r_got]], ar_id[rb_bidx[r_got]], rb_beat[r_got]); end
      end
      r_log[r_got % MAXB] = rresp;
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
  always @(posedge clk) if (rst_n && !fault_en) begin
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
      if (s_oe[k] && !u_dut.w_rmw_start) begin   // the read of an RMW start is not an AXI read beat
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
  // ECC alarms: no alarm may pulse in a run without injected faults; count them in a fault run
  int ce_cnt, ue_cnt, rmw_cnt;
  always @(posedge clk) if (rst_n) begin
    if (safe_ce) ce_cnt++;
    if (safe_ue) ue_cnt++;
    if (u_dut.w_rmw_start) rmw_cnt++;
    if (!fault_en && !sfault_en && (safe_ce || safe_ue)) begin errors++; $display("[%0t] ERR ECC alarm without fault (ce=%b ue=%b)", $time, safe_ce, safe_ue); end
  end
  // the safety flag must stay low in a run without injected faults (ECC uncorrectable events are not faults of
  // the bridge: their source bit 0 is allowed in a fault run)
  bit flt_seen;
  always @(posedge clk) if (rst_n && !fault_en && !sfault_en && safe_flt && !flt_seen) begin
    flt_seen = 1; errors++; $display("[%0t] ERR safety flag without fault (src=%b)", $time, safe_src);
  end
  // observation (4-state simulators only): cycles in which the sticky alarm flag is unknown after reset
  int x_flt_cycles = 0;
  always @(posedge clk) if (rst_n && $isunknown(safe_flt)) x_flt_cycles++;
  // only bit 7 (ECC copy compare of not yet initialised data) may be unknown; any other source bit is an error
  bit x_src_seen = 0;
  always @(posedge clk) if (rst_n && !fault_en && !sfault_en && $isunknown(safe_src[6:0]) && !x_src_seen) begin
    x_src_seen = 1; errors++; $display("[%0t] ERR safety source bit unknown (src=%b)", $time, safe_src);
  end
  // without an injected fault no source bit may be set at all
  bit src_seen = 0;
  always @(posedge clk) if (rst_n && !fault_en && !sfault_en && (|safe_src) === 1'b1 && !src_seen) begin
    src_seen = 1; errors++; $display("[%0t] ERR safety source set without fault (src=%b)", $time, safe_src);
  end
  // level 0 has no mechanism: the alarm outputs stay 0 whatever is injected
  int l0_alarm_cycles = 0;
  always @(posedge clk) if (`ASIL == 0 && rst_n && (safe_src !== 8'h00 || safe_flt !== 1'b0)) begin
    l0_alarm_cycles++; if (l0_alarm_cycles == 1) begin errors++; $display("[%0t] ERR level 0 alarm output not 0", $time); end
  end
  // single-port macro: never read and write of one bank in one cycle; an RMW start blocks every normal read;
  // without a macro strobe the strobe output is constant 1
  int port_viol = 0;
  always @(posedge clk) if (rst_n && !sfault_en) begin
    if ((s_we & s_oe) !== {NB{1'b0}} || (u_dut.w_rmw_start === 1'b1 && u_dut.w_rd_issue === 1'b1) ||
        (BWE == 0 && s_wstrb !== {NB*MGW{1'b1}})) begin
      port_viol++; if (port_viol <= 3) begin errors++; $display("[%0t] ERR SRAM port rule (we=%b oe=%b wstrb=%b)", $time, s_we, s_oe, s_wstrb); end
    end
  end
  // traffic statistics
  int n_bursts_tot = 0; bit [255:0] strb_seen = '0;
  always @(posedge clk) if (rst_n) begin
    if (awvalid && awready) n_bursts_tot++;
    if (arvalid && arready) n_bursts_tot++;
    if (wvalid && wready) strb_seen[wstrb] = 1'b1;
  end
  // stop a badly broken run early (mutation testing)
  always @(posedge clk) if (errors > 200 && !sfault_en) begin $display("TB FAIL aborted  errors=%0d", errors); $finish; end
`ifdef CHECK_CRED
  // Read-credit invariant of AXI_SRAM_3RD (beat accounting, white-box):
  //   free credits + R-FIFO occupancy + beat in the SRAM read pipeline == R-FIFO entries
  // so the R FIFO can never overflow and no entry is ever lost or double counted.
  int RPW;
  initial RPW = u_dut.LPARA_R_PTR_WD;
  int occ_r;
  always @(posedge clk) if (rst_n && !sfault_en) begin
    occ_r = (u_dut.u_rfifo.wr_ptr - u_dut.u_rfifo.rd_ptr) & ((2 << RPW) - 1);
    checks++;
    if (int'(u_dut.u_sram_ctrl.reg_rbeat_cred) + occ_r + int'(u_dut.u_sram_ctrl.reg_rd_pending) !== (1 << RPW)) begin
      errors++; $display("[%0t] ERR read credit invariant: cred=%0d occ=%0d pend=%0d depth=%0d", $time,
                         u_dut.u_sram_ctrl.reg_rbeat_cred, occ_r, u_dut.u_sram_ctrl.reg_rd_pending, 1 << RPW);
    end
  end
`endif
  // ---------------- run control ----------------
  task automatic do_reset;
    begin
      aw_en = 0; w_en = 0; ar_en = 0; t_first_set = 0;
      rst_n = 0; repeat (4) @(posedge clk);
      for (int i = 0; i < SRAM_BYTES; i++) ref_mem[i] = 8'h00;   // SRAM model clears on reset
      for (int i = 0; i < WORDS; i++) begin fk[i] = 0; fg[i] = 0; end
      g_sram[0].u_sram.addr_xor = 0; addr_fault = 0;
      b_got = 0; r_got = 0; p_wq = 0; p_rq = 0;
      @(negedge clk); rst_n = 1; @(posedge clk);
      checks++;
      if (bvalid !== 1'b0 || rvalid !== 1'b0 || (|s_we) !== 1'b0 || (|s_oe) !== 1'b0) begin errors++; $display("[%0t] ERR DUT not idle after reset (bvalid=%b rvalid=%b we=%b oe=%b)", $time, bvalid, rvalid, s_we, s_oe); end
    end
  endtask

  // SRAM data bits must equal the reference memory after a completed run (catches corrupted write data or
  // strobes that no later AXI read observes). Bank of word w inside this 4 KiB map: w % NB.
  logic [DW-1:0] mem_snap [0:WORDS-1];
  event ev_snap;
  generate for (genvar g = 0; g < NB; g++) begin : g_snap
    always @(ev_snap) for (int w = g; w < WORDS; w += NB) mem_snap[w] = g_sram[g].u_sram.mem[w][DW-1:0];
  end endgenerate

  task automatic check_mem(input string name);
    logic [DW-1:0] e; int bad;
    begin
      -> ev_snap; #1;
      bad = 0;
      for (int w = 0; w < WORDS; w++) begin
        for (int b = 0; b < SW; b++) e[b*8 +: 8] = ref_mem[w*SW + b];
        checks++;
        if (mem_snap[w] !== e) begin
          bad++; errors++;
          if (bad <= 3 && !sfault_en) $display("[%0t] ERR SRAM content word %0d: %h expected %h after %s", $time, w, mem_snap[w], e, name);
        end
      end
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
      while ((b_got < n_aw || r_got < n_rb) && to < to_lim) begin @(posedge clk); to++; end
      if (to >= to_lim && sfault_en) begin hung = 1; end
      else if (to >= to_lim) begin errors++; $display("ERR TIMEOUT in %s (b %0d/%0d r %0d/%0d)", name, b_got, n_aw, r_got, n_rb); $display("TB FAIL aborted  timeout"); $finish; end
      aw_en = 0; w_en = 0; ar_en = 0;
      repeat (5) @(posedge clk);
      if (!fault_en && !hung) check_mem(name);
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
      // partial writes (RMW when the macro has no strobe / the strobe is per code word)
      wstrb_force = (SW >= 4) ? 4'b0011 : 1;
      do_reset(); clear_tables(); for (int i = 0; i < 256; i++) add_write((i*4) % SRAM_BYTES, 0, 2, 1, i[3:0], 0);
      run_tables("W  256 x 1-beat partial strobe", 1);
      do_reset(); clear_tables(); for (int i = 0; i < 32; i++) add_write((i*64) % SRAM_BYTES, 15, 2, 1, i[3:0], 0);
      run_tables("W  32 x 16-beat partial strobe", 1);
      do_reset(); clear_tables(); rdy_pct_b = 100;
      for (int i = 0; i < 32; i++) add_write(2048 + i*64, 15, 2, 1, i[3:0], 0);
      for (int i = 0; i < 32; i++) add_read(i*64, 15, 2, 1, i[3:0]);
      run_tables("RW 32 x 16-beat, writes partial", 1);
      wstrb_force = -1;
      $display("  RMW sequences started in the partial-strobe scenarios: %0d (expected beats %0d)", rmw_cnt, n_rmw_exp);
    end
  endtask

  // single partial write latency
  task automatic probe_rmw_latency;
    longint t_aw;
    begin
      do_reset(); clear_tables(); max_gap = 0; rdy_pct_b = 100; rdy_pct_r = 100; wstrb_force = (SW >= 4) ? 4'b0011 : 1;
      add_write(32'h40, 0, 2, 1, 4'h3, 0);
      aw_idx = 0; w_idx = 0; b_got = 0; t_first_set = 0; @(posedge clk);
      aw_en = 1; w_en = 1; t_aw = cyc;
      while (b_got < 1) @(posedge clk);
      aw_en = 0; w_en = 0; $display("  single partial write latency (AWVALID->BVALID): %0d cycles", t_last - t_aw);
      repeat (5) @(posedge clk);
      wstrb_force = -1;
    end
  endtask

  // ECC fault injection: single / double bit flips, address faults, RMW scrub and RMW skip on an uncorrectable word
  task automatic flip_bit(input int w, input int grp, input int nbits);
    int b1, b2, span, p1, p2; logic [SDW-1:0] tmp;
    begin
      // flip inside code word grp: its data bits or its check bits
      span = GRAN + CB;
      b1 = urand(0, span - 1); b2 = urand(0, span - 1); while (b2 == b1) b2 = urand(0, span - 1);
      p1 = (b1 < GRAN) ? (grp * GRAN + b1) : (DW + grp * CB + (b1 - GRAN));
      p2 = (b2 < GRAN) ? (grp * GRAN + b2) : (DW + grp * CB + (b2 - GRAN));
      tmp = g_sram[0].u_sram.mem[w];
      tmp[p1] = ~tmp[p1];
      if (nbits == 2) tmp[p2] = ~tmp[p2];
      g_sram[0].u_sram.mem[w] = tmp;
    end
  endtask

  task automatic fault_all(input int nrounds);
    logic [AW-1:0] a; int w, r, kind, n_ce_seen, n_ue_seen; int ce0, ue0;
    begin
      $display("FAULT NB=%0d ECC=%0d GRAN=%0d BWE=%0d RMWF=%0d rounds=%0d", NB, ECC, GRAN, BWE, RMWF, nrounds);
      if (!ECC || NB != 1) begin $display("  fault mode needs ECC=1 and NB=1: skipped"); end
      else for (int rnd = 0; rnd < nrounds; rnd++) begin
        max_gap = urand(0, 3); gap_pct_aw = urand(0, 40); gap_pct_w = urand(0, 40); gap_pct_ar = urand(0, 40);
        rdy_pct_b = urand(30, 100); rdy_pct_r = urand(30, 100);
        fault_en = 0; do_reset(); clear_tables();
        // 1. fill the whole memory with random data (full word writes)
        for (int i = 0; i < WORDS; i++) add_write(i * SW, 0, 2, 1, i[3:0], 1);
        run_tables("fill", 0);
        // 2. inject faults: 25% single, 12% double, in a random code word of the word
        fault_en = 1; exp_ce = 0; exp_ue = 0; ce0 = ce_cnt; ue0 = ue_cnt;
        for (int i = 0; i < WORDS; i++) begin
          r = $urandom % 100; kind = (r < 25) ? 1 : (r < 37) ? 2 : 0;
          fk[i] = kind; fg[i] = urand(0, NG - 1);
          if (kind != 0) flip_bit(i, fg[i], kind);
        end
        // 3. read everything back
        clear_tables();
        for (int i = 0; i < WORDS; i++) add_read(i * SW, 0, 2, 1, i[3:0]);
        run_tables("fault read 1-beat", 0);
        repeat (4) @(posedge clk);
        checks++;
        if (ce_cnt - ce0 != exp_ce || ue_cnt - ue0 != exp_ue) begin
          errors++; $display("ERR round %0d: ECC pulses ce=%0d (exp %0d) ue=%0d (exp %0d) after reads", rnd, ce_cnt - ce0, exp_ce, ue_cnt - ue0, exp_ue);
        end
        // 4. burst reads over the same words (errors repeat; single errors are not scrubbed by reads)
        exp_ce = 0; exp_ue = 0; ce0 = ce_cnt; ue0 = ue_cnt; clear_tables();
        for (int i = 0; i < 16; i++) add_read(i * 64, 15, 2, 1, i[3:0]);
        run_tables("fault read burst", 0);
        repeat (4) @(posedge clk);
        checks++;
        if (ce_cnt - ce0 != exp_ce || ue_cnt - ue0 != exp_ue) begin
          errors++; $display("ERR round %0d: ECC pulses ce=%0d (exp %0d) ue=%0d (exp %0d) after burst reads", rnd, ce_cnt - ce0, exp_ce, ue_cnt - ue0, exp_ue);
        end
        // 4b. multi-beat partial-strobe write bursts over the faulty words: an uncorrectable word in any beat must
        //     give SLVERR on the single B response of the burst (error accumulator across the beats)
        exp_ce = 0; exp_ue = 0; ce0 = ce_cnt; ue0 = ue_cnt; clear_tables();
        for (int i = 0; i < 48; i++) begin
          int ln; ln = urand(1, 7);
          add_write((($urandom % (WORDS - 8))) * SW, ln, 2, 1, i[3:0], 0);
        end
        run_tables("fault rmw bursts", 0);
        repeat (4) @(posedge clk);
        checks++;
        if (ce_cnt - ce0 != exp_ce || ue_cnt - ue0 != exp_ue) begin
          errors++; $display("ERR round %0d: ECC pulses ce=%0d (exp %0d) ue=%0d (exp %0d) after RMW bursts", rnd, ce_cnt - ce0, exp_ce, ue_cnt - ue0, exp_ue);
        end
        // 5. random single-beat writes with random strobes on the faulty words (RMW scrub / skip / overwrite)
        exp_ce = 0; exp_ue = 0; ce0 = ce_cnt; ue0 = ue_cnt; clear_tables();
        for (int i = 0; i < 300; i++) add_write((($urandom % WORDS)) * SW, 0, 2, 1, i[3:0], 0);
        run_tables("fault rmw writes", 0);
        repeat (4) @(posedge clk);
        checks++;
        if (ce_cnt - ce0 != exp_ce || ue_cnt - ue0 != exp_ue) begin
          errors++; $display("ERR round %0d: ECC pulses ce=%0d (exp %0d) ue=%0d (exp %0d) after RMW writes", rnd, ce_cnt - ce0, exp_ce, ue_cnt - ue0, exp_ue);
        end
        // 6. read back again: scrubbed words are clean, skipped words still report the error
        exp_ce = 0; exp_ue = 0; ce0 = ce_cnt; ue0 = ue_cnt; clear_tables();
        for (int i = 0; i < WORDS; i++) add_read(i * SW, 0, 2, 1, i[3:0]);
        run_tables("fault read after rmw", 0);
        repeat (4) @(posedge clk);
        checks++;
        if (ce_cnt - ce0 != exp_ce || ue_cnt - ue0 != exp_ue) begin
          errors++; $display("ERR round %0d: ECC pulses ce=%0d (exp %0d) ue=%0d (exp %0d) after final reads", rnd, ce_cnt - ce0, exp_ce, ue_cnt - ue0, exp_ue);
        end
        // 7. address fault: the macro returns the word of another address -> every read / RMW is flagged
        fault_en = 0; do_reset(); clear_tables();
        for (int i = 0; i < WORDS; i++) add_write(i * SW, 0, 2, 1, i[3:0], 1);
        run_tables("fill", 0);
        fault_en = 1; addr_fault = 1; g_sram[0].u_sram.addr_xor = AW'(SW) << urand(0, IDX - 1);
        exp_ce = 0; exp_ue = 0; ce0 = ce_cnt; ue0 = ue_cnt; clear_tables();
        for (int i = 0; i < 64; i++) add_read(($urandom % WORDS) * SW, 0, 2, 1, i[3:0]);
        for (int i = 0; i < 16; i++) add_write(2048 + ($urandom % 256) * SW, 0, 2, 1, i[3:0], 0);   // after reads: disjoint half
        run_tables("address fault", 0);
        repeat (4) @(posedge clk);
        checks++;
        if (ce_cnt - ce0 != exp_ce || ue_cnt - ue0 != exp_ue) begin
          errors++; $display("ERR round %0d: address fault ECC pulses ce=%0d (exp %0d) ue=%0d (exp %0d)", rnd, ce_cnt - ce0, exp_ce, ue_cnt - ue0, exp_ue);
        end
        addr_fault = 0; g_sram[0].u_sram.addr_xor = 0;
      end
      fault_en = 0;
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


  // ---------------------------------------------------------------------------------------------
  // Safety fault-injection campaign: one single-bit upset in a flop / FIFO storage bit of the bridge,
  // random site and time. dangerous = the scoreboard saw a wrong response/data/address or the run hung;
  // detected = o_safe_flt (or any source bit) was set. Reported per site.
  // ---------------------------------------------------------------------------------------------
  localparam int NSITE = 49;                // sites 47 and 48 exist at level 2 with ECC only
  string site_name [0:NSITE-1];
  int s_n [0:NSITE-1]; int s_dang [0:NSITE-1]; int s_det_dang [0:NSITE-1]; int s_det_ben [0:NSITE-1]; int s_ben_und [0:NSITE-1];
  logic [127:0] ftmp; int fbit;

  `define FLIPBIT(sig) begin ftmp = 128'(sig); fbit = $urandom % $bits(sig); ftmp[fbit] = ~ftmp[fbit]; sig = ftmp[$bits(sig)-1:0]; end

  int inj_cnt = 0; int inj_site = 0; bit injected, det_any;
  int sf_early = 0;                         // cases with an alarm before their upset was applied
  function automatic bit alarm_up;
    alarm_up = (safe_flt === 1'b1) || (safe_ue === 1'b1) || ((|safe_src) === 1'b1);
  endfunction
  // det_any is written by this process only and the flags are sampled in the middle of the cycle. A detector
  // clocked on the rising edge raced with the task that cleared det_any at that edge, so the sticky flag of
  // one case was counted as the detection of the following cases.
  always @(negedge clk) begin
    if (!injected) det_any = 1'b0;
    else if (alarm_up()) det_any = 1'b1;
  end
  // The upset is applied at a falling edge: every flop and checker then samples the same value at the next
  // rising edge (an injection at the rising edge races with the DUT flops and can be overwritten unseen).
  // the countdown also runs on the falling edge: the task writes inj_cnt on rising edges
  always @(negedge clk) if (inj_cnt > 0) begin inj_cnt = inj_cnt - 1; if (inj_cnt == 0) inject_live(inj_site); end

  // use flags of the ECC copy compares (F34): flops of the level-2 generate branches, reached from a guarded process
  event ev_flip_dec_use, ev_flip_enc_use;
  logic dec_use_v, enc_use_v;
  generate if (`ASIL >= 2 && ECC != 0) begin : g_flip_use
    assign dec_use_v = u_dut.u_sram_ctrl.g_dec.g_dup.reg_dec_use;
    assign enc_use_v = u_dut.u_sram_ctrl.g_enc.g_dup.reg_enc_use;
    always @(ev_flip_dec_use) u_dut.u_sram_ctrl.g_dec.g_dup.reg_dec_use = ~u_dut.u_sram_ctrl.g_dec.g_dup.reg_dec_use;
    always @(ev_flip_enc_use) u_dut.u_sram_ctrl.g_enc.g_dup.reg_enc_use = ~u_dut.u_sram_ctrl.g_enc.g_dup.reg_enc_use;
  end else begin : g_no_flip_use
    assign dec_use_v = 1'b0; assign enc_use_v = 1'b0;
  end endgenerate

  // registers that are only used in particular cycles are hit in such a cycle
  function automatic bit site_live(input int site);
    case (site)
      29, 46:     site_live = (u_dut.w_rmw_wr_now === 1'b1);
      31, 45:     site_live = (u_dut.u_sram_ctrl.reg_rd_pending === 1'b1) || (u_dut.w_ph_rd === 1'b1);
      32, 33, 44: site_live = (u_dut.u_sram_ctrl.reg_rd_pending === 1'b1);
      47:         site_live = (dec_use_v === 1'b1);
      48:         site_live = (enc_use_v === 1'b1);
      default:    site_live = 1'b1;
    endcase
  endfunction

  task automatic inject_live(input int site);
    begin
      @(negedge clk);
      while (!site_live(site) && (aw_en || w_en || ar_en)) @(negedge clk);
      if (site_live(site) && (aw_en || w_en || ar_en)) begin
        if (alarm_up()) sf_early++;
        inject(site);
      end
    end
  endtask

  // reg_rmw_bad is a flop only with ECC (a constant otherwise), so it is flipped from a guarded process
  event ev_flip_bad;
  generate if (ECC != 0 && RMWF == 0) begin : g_flip_bad
    always @(ev_flip_bad) u_dut.u_sram_ctrl.reg_rmw_bad = ~u_dut.u_sram_ctrl.reg_rmw_bad;
  end endgenerate

  task automatic inject(input int site);
    int e;
    begin
      injected = 1;
      case (site)
        0:  begin e = $urandom % `FD; `FLIPBIT(u_dut.u_wfifo.mem[e]) end
        1:  begin e = $urandom % `FD; `FLIPBIT(u_dut.u_rfifo.mem[e]) end
        2:  begin e = $urandom % `FD; `FLIPBIT(u_dut.u_bfifo.mem[e]) end
`ifndef ARQ0
        3:  begin e = $urandom % 4;   `FLIPBIT(u_dut.g_ar_queue.u_arq.mem[e]) end
`endif
        4:  `FLIPBIT(u_dut.u_wfifo.wr_ptr)
        5:  `FLIPBIT(u_dut.u_wfifo.rd_ptr)
        6:  `FLIPBIT(u_dut.u_rfifo.wr_ptr)
        7:  `FLIPBIT(u_dut.u_rfifo.rd_ptr)
        8:  `FLIPBIT(u_dut.u_bfifo.wr_ptr)
`ifndef ARQ0
        9:  `FLIPBIT(u_dut.g_ar_queue.u_arq.rd_ptr)
`endif
        10: `FLIPBIT(u_dut.u_wfifo.reg_empty)
        11: `FLIPBIT(u_dut.u_bfifo.reg_full)
        12: `FLIPBIT(u_dut.u_axbeat_wr.reg_addr)
        13: `FLIPBIT(u_dut.u_axbeat_wr.reg_cnt)
        14: `FLIPBIT(u_dut.u_axbeat_wr.reg_fm)
        15: `FLIPBIT(u_dut.u_axbeat_wr.reg_id)
        16: `FLIPBIT(u_dut.u_axbeat_wr.reg_last)
        17: `FLIPBIT(u_dut.u_axbeat_wr.reg_hvalid)
        18: `FLIPBIT(u_dut.u_axbeat_rd.reg_addr)
        19: `FLIPBIT(u_dut.u_axbeat_rd.reg_cnt)
        20: `FLIPBIT(u_dut.u_axbeat_rd.reg_fm)
        21: `FLIPBIT(u_dut.u_axbeat_rd.reg_id)
        22: `FLIPBIT(u_dut.u_axbeat_rd.reg_last)
        23: `FLIPBIT(u_dut.u_axbeat_rd.reg_hvalid)
        24: `FLIPBIT(u_dut.u_arbiter.arb_toggle)
        25: `FLIPBIT(u_dut.u_rmw_ctl.o_ph_rd)
        26: `FLIPBIT(u_dut.u_rmw_ctl.o_ph_wr)
        27: `FLIPBIT(u_dut.u_sram_ctrl.reg_rbeat_cred)
        28: `FLIPBIT(u_dut.u_sram_ctrl.reg_rd_pending)
        29: `FLIPBIT(u_dut.u_sram_ctrl.reg_m)
        30: `FLIPBIT(u_dut.reg_ue_acc)
        31: `FLIPBIT(u_dut.u_sram_ctrl.reg_ret_achk)
        32: `FLIPBIT(u_dut.u_sram_ctrl.reg_ret_id)
        33: `FLIPBIT(u_dut.u_sram_ctrl.reg_ret_last)
        34: `FLIPBIT(u_dut.u_rfifo.reg_empty)
        35: `FLIPBIT(u_dut.u_wfifo.reg_full)
        36: `FLIPBIT(u_dut.u_bfifo.rd_ptr)
        37: `FLIPBIT(u_dut.u_bfifo.reg_empty)
`ifndef ARQ0
        38: `FLIPBIT(u_dut.g_ar_queue.u_arq.wr_ptr)
`endif
`ifndef ARQ0
        39: `FLIPBIT(u_dut.g_ar_queue.u_arq.reg_empty)
`endif
`ifndef ARQ0
        40: `FLIPBIT(u_dut.g_ar_queue.u_arq.reg_full)
`endif
        41: `FLIPBIT(u_dut.u_rfifo.reg_full)
        42: `FLIPBIT(u_dut.u_axbeat_wr.reg_err)
        43: `FLIPBIT(u_dut.u_axbeat_rd.reg_err)
        44: `FLIPBIT(u_dut.u_sram_ctrl.reg_ret_err)
        45: `FLIPBIT(u_dut.u_sram_ctrl.reg_ret_bank)
        46: -> ev_flip_bad;
        47: -> ev_flip_dec_use;
        48: -> ev_flip_enc_use;
        default: ;
      endcase
    end
  endtask

  task automatic init_site_names;
    begin
      site_name[0]="wfifo.mem"; site_name[1]="rfifo.mem"; site_name[2]="bfifo.mem"; site_name[3]="arq.mem";
      site_name[4]="wfifo.wr_ptr"; site_name[5]="wfifo.rd_ptr"; site_name[6]="rfifo.wr_ptr"; site_name[7]="rfifo.rd_ptr";
      site_name[8]="bfifo.wr_ptr"; site_name[9]="arq.rd_ptr"; site_name[10]="wfifo.empty"; site_name[11]="bfifo.full";
      site_name[12]="axw.addr"; site_name[13]="axw.cnt"; site_name[14]="axw.fm"; site_name[15]="axw.id"; site_name[16]="axw.last"; site_name[17]="axw.hvalid";
      site_name[18]="axr.addr"; site_name[19]="axr.cnt"; site_name[20]="axr.fm"; site_name[21]="axr.id"; site_name[22]="axr.last"; site_name[23]="axr.hvalid";
      site_name[24]="arb.toggle"; site_name[25]="rmw.ph_rd"; site_name[26]="rmw.ph_wr"; site_name[27]="credit"; site_name[28]="rd_pending";
      site_name[29]="rmw.reg_m"; site_name[30]="ue_acc"; site_name[31]="ret_achk"; site_name[32]="ret_id"; site_name[33]="ret_last";
      site_name[34]="rfifo.empty"; site_name[35]="wfifo.full";
      site_name[36]="bfifo.rd_ptr"; site_name[37]="bfifo.empty"; site_name[38]="arq.wr_ptr"; site_name[39]="arq.empty";
      site_name[40]="arq.full"; site_name[41]="rfifo.full"; site_name[42]="axw.err"; site_name[43]="axr.err";
      site_name[44]="ret_err"; site_name[45]="ret_bank"; site_name[46]="rmw_bad";
      site_name[47]="dec_use"; site_name[48]="enc_use";
      for (int i = 0; i < NSITE; i++) begin s_n[i] = 0; s_dang[i] = 0; s_det_dang[i] = 0; s_det_ben[i] = 0; s_ben_und[i] = 0; end
    end
  endtask

  int sf_silent = 0;
  int sf_use_und = 0;                       // upsets of the use flags (sites 47, 48) without an alarm
  task automatic sfault_all(input int ncases);
    logic [AW-1:0] a; logic [LW-1:0] len; logic [2:0] sz; logic [1:0] bt; int n; int site, dly, e0;
    int tot, dang, ddet, silent, lo, hi;
    begin
      // +SFLO=a +SFHI=b restrict the upsets to sites a..b (mutation test of one checker); default: all sites
      if (!$value$plusargs("SFLO=%d", lo)) lo = 0;
      if (!$value$plusargs("SFHI=%d", hi)) hi = NSITE - 1;
      $display("SFAULT NB=%0d ECC=%0d GRAN=%0d BWE=%0d RMWF=%0d ASIL=%0d cases=%0d", NB, ECC, GRAN, BWE, RMWF, `ASIL, ncases);
      init_site_names(); sfault_en = 1; to_lim = 3000; tot = 0; dang = 0; ddet = 0; silent = 0;
      for (int c = 0; c < ncases; c++) begin
        site = lo + c % (hi - lo + 1);
        if ((`ARQ == 0) && (site == 3 || site == 9 || (site >= 38 && site <= 40))) continue;
        if ((`ASIL < 2 || ECC == 0) && site >= 47) continue;
        max_gap = urand(0, 2); gap_pct_aw = urand(0, 30); gap_pct_w = urand(0, 30); gap_pct_ar = urand(0, 30);
        rdy_pct_b = urand(60, 100); rdy_pct_r = urand(60, 100);
        hung = 0; injected = 0; do_reset(); clear_tables(); e0 = errors;
        // preload: writes everywhere
        n = urand(6, 12);
        for (int i = 0; i < n; i++) begin rand_burst(0, SRAM_BYTES, 0, a, len, sz, bt); if (len > 15) len = 15; add_write(a, len, sz, bt, urand(0,15), ($urandom % 3 != 0)); end
        run_tables("pre", 0);
        if (hung) begin errors = e0; hung = 0; do_reset(); end
        // run under test: writes (upper half) with reads (lower half), partial strobes included
        clear_tables(); hung = 0; e0 = errors;
        n = urand(8, 14);
        for (int i = 0; i < n; i++) begin rand_burst(2048, SRAM_BYTES, 0, a, len, sz, bt); if (len > 15) len = 15; add_write(a, len, sz, bt, urand(0,15), ($urandom % 3 != 0)); end
        n = urand(8, 14);
        for (int i = 0; i < n; i++) begin rand_burst(0, 2048, 0, a, len, sz, bt); if (len > 15) len = 15; add_read(a, len, sz, bt, urand(0,15)); end
        dly = urand(3, 90);
        inj_site = site; inj_cnt = dly;
        run_tables("sfault", 0);
        repeat (6) @(posedge clk);
        if (!injected) begin errors = e0; inj_cnt = 0; continue; end     // no live cycle in this run: not counted
        tot++; s_n[site]++;
        begin
          bit dangerous, detected;
          dangerous = (errors > e0) || hung;
          detected  = det_any;
          if (dangerous) begin dang++; s_dang[site]++; if (detected) begin ddet++; s_det_dang[site]++; end else begin silent++; $display("  SILENT case %0d site %s", c, site_name[site]); end end
          else if (detected) s_det_ben[site]++; else s_ben_und[site]++;
        end
        errors = e0;      // the injected errors are the result of this experiment, not testbench failures
        inj_cnt = 0;
      end
      $display("  %-14s %5s %6s %8s %8s %8s", "site", "inj", "danger", "det.dang", "det.ben", "masked");
      for (int i = 0; i < NSITE; i++) if (s_n[i] != 0)
        $display("  %-14s %5d %6d %8d %8d %8d", site_name[i], s_n[i], s_dang[i], s_det_dang[i], s_det_ben[i], s_ben_und[i]);
      $display("  TOTAL injections=%0d dangerous=%0d detected_dangerous=%0d silent=%0d  detection coverage of dangerous = %0.1f %%", tot, dang, ddet, silent, dang ? 100.0*ddet/dang : 100.0);
      $display("  cases with an alarm before the injection: %0d", sf_early);
      sfault_en = 0; to_lim = 60000;
      sf_silent = silent; sf_use_und = s_ben_und[47] + s_ben_und[48];
      if (sf_use_und != 0) $display("  UNREPORTED upsets of the use flags: %0d", sf_use_und);
    end
  endtask

  // ---------------------------------------------------------------------------------------------
  // Directed tests of the two mechanisms that no flop upset reaches: the arbitration watchdog and the
  // ECC encoder / decoder copy compare. Both need a force (force record: signal, reason and duration in
  // sim/docs/verification_report.md).
  // ---------------------------------------------------------------------------------------------
  task automatic expect_t(input string id, input bit ok);
    begin checks++; if (!ok) begin errors++; $display("[%0t] ERR check %s failed (src=%b flt=%b)", $time, id, safe_src, safe_flt); end
          else $display("  check %-28s ok (src=%b)", id, safe_src); end
  endtask

  event ev_wdog, ev_wdog_done, ev_dupe, ev_dupe_done, ev_dupd, ev_dupd_done, ev_lat, ev_lat_done;

  task automatic start_traffic(input bit reads);
    logic [AW-1:0] a; logic [LW-1:0] len; logic [2:0] sz; logic [1:0] bt;
    begin
      do_reset(); clear_tables(); max_gap = 0; gap_pct_aw = 0; gap_pct_w = 0; gap_pct_ar = 0; rdy_pct_b = 100; rdy_pct_r = 100;
      for (int i = 0; i < 24; i++) begin rand_burst(2048, SRAM_BYTES, 0, a, len, sz, bt); add_write(a, len, sz, bt, urand(0,15), 1); end
      if (reads) for (int i = 0; i < 24; i++) begin rand_burst(0, 2048, 0, a, len, sz, bt); add_read(a, len, sz, bt, urand(0,15)); end
      b_got = 0; r_got = 0; aw_idx = 0; w_idx = 0; ar_idx = 0; t_first_set = 0; aw_gap = 0; w_gap = 0; ar_gap = 0;
      @(posedge clk); aw_en = 1; w_en = 1; ar_en = 1;
      repeat (12) @(posedge clk);
    end
  endtask

  generate if (`ASIL >= 1) begin : g_wdog_t
    always @(ev_wdog) begin
      start_traffic(1);
      // "no source reads 1": bits 6/7 can be X at power-up in 4-state simulation (reported by the OBS line)
      expect_t("WD-1 quiet before", safe_src[6:0] === 7'h00 && safe_src[7] !== 1'b1 && safe_flt !== 1'b1);
      // shorter than the limit PARA_SAFE_TMO: no alarm
      @(negedge clk); force u_dut.g_mon.u_safe_mon.i_progress = 1'b0;
      repeat (`TMO / 2) @(negedge clk); release u_dut.g_mon.u_safe_mon.i_progress;
      repeat (4) @(negedge clk);
      expect_t("WD-2 short stall no alarm", safe_src[5] === 1'b0);
      start_traffic(1);
      // longer than the limit while requests are pending
      @(negedge clk); force u_dut.g_mon.u_safe_mon.i_progress = 1'b0;
      force u_dut.g_mon.u_safe_mon.i_req = 1'b1;
      repeat (`TMO - 4) @(negedge clk);
      expect_t("WD-3 not before the limit", safe_src[5] === 1'b0);
      repeat (12) @(negedge clk);
      release u_dut.g_mon.u_safe_mon.i_progress; release u_dut.g_mon.u_safe_mon.i_req;
      expect_t("WD-4 source bit 5 set", safe_src[5] === 1'b1);
      expect_t("WD-5 summary flag set", safe_flt === 1'b1);
      repeat (20) @(negedge clk);
      expect_t("WD-6 sticky after release", safe_src[5] === 1'b1 && safe_flt === 1'b1);
      do_reset();
      expect_t("WD-7 cleared by reset", safe_src === 8'h00 && safe_flt === 1'b0);
      -> ev_wdog_done;
    end
  end endgenerate

  generate if (`ASIL >= 2 && ECC != 0) begin : g_dup_t
    always @(ev_dupe) begin
      start_traffic(0);
      expect_t("DUPE-1 quiet before", safe_src === 8'h00);
      @(negedge clk); force u_dut.u_sram_ctrl.g_enc.g_dup.g_grp[0].u_enc_s.o_chk = '0;
      repeat (40) @(negedge clk);
      release u_dut.u_sram_ctrl.g_enc.g_dup.g_grp[0].u_enc_s.o_chk;
      repeat (4) @(negedge clk);
      expect_t("DUPE-2 source bit 7 set", safe_src[7] === 1'b1);
      expect_t("DUPE-3 summary flag set", safe_flt === 1'b1);
      expect_t("DUPE-4 no other source", safe_src[6:0] === 7'h00);
      do_reset();
      expect_t("DUPE-5 cleared by reset", safe_src === 8'h00 && safe_flt === 1'b0);
      -> ev_dupe_done;
    end
    always @(ev_dupd) begin
      start_traffic(1);
      expect_t("DUPD-1 quiet before", safe_src === 8'h00);
      @(negedge clk); force u_dut.u_sram_ctrl.g_dec.g_dup.g_grp[0].u_dec_s.i_chk = '0;
      repeat (40) @(negedge clk);
      release u_dut.u_sram_ctrl.g_dec.g_dup.g_grp[0].u_dec_s.i_chk;
      repeat (4) @(negedge clk);
      expect_t("DUPD-2 source bit 7 set", safe_src[7] === 1'b1);
      expect_t("DUPD-3 summary flag set", safe_flt === 1'b1);
      expect_t("DUPD-4 no other source", safe_src[6:0] === 7'h00);
      do_reset();
      expect_t("DUPD-5 cleared by reset", safe_src === 8'h00 && safe_flt === 1'b0);
      -> ev_dupd_done;
    end
    // F36: a use flag of F34 that is stuck would switch its copy compare off; the complementary copy reports the
    // stuck flag (both values) and a stuck copy, through source bit 7 only.
    always @(ev_lat) begin
      start_traffic(0);
      expect_t("USEE0-1 quiet before", safe_src === 8'h00);
      @(negedge clk); force u_dut.u_sram_ctrl.g_enc.g_dup.reg_enc_use = 1'b0;
      repeat (40) @(negedge clk);
      release u_dut.u_sram_ctrl.g_enc.g_dup.reg_enc_use;
      expect_t("USEE0-2 flag stuck at 0", safe_src === 8'h80 && safe_flt === 1'b1);
      do_reset();
      expect_t("USEE0-3 cleared by reset", safe_src === 8'h00 && safe_flt === 1'b0);
      do_reset(); repeat (20) @(posedge clk);              // no traffic: the flag must be 0
      expect_t("USEE1-1 quiet before", safe_src === 8'h00);
      @(negedge clk); force u_dut.u_sram_ctrl.g_enc.g_dup.reg_enc_use = 1'b1;
      repeat (40) @(negedge clk);
      release u_dut.u_sram_ctrl.g_enc.g_dup.reg_enc_use;
      expect_t("USEE1-2 flag stuck at 1", safe_src === 8'h80 && safe_flt === 1'b1);
      do_reset();
      expect_t("USEE1-3 cleared by reset", safe_src === 8'h00 && safe_flt === 1'b0);
      start_traffic(0);
      expect_t("USEEN-1 quiet before", safe_src === 8'h00);
      @(negedge clk); force u_dut.u_sram_ctrl.g_enc.g_dup.reg_enc_use_n = 1'b1;
      repeat (40) @(negedge clk);
      release u_dut.u_sram_ctrl.g_enc.g_dup.reg_enc_use_n;
      expect_t("USEEN-2 copy stuck at 1", safe_src === 8'h80 && safe_flt === 1'b1);
      do_reset();
      expect_t("USEEN-3 cleared by reset", safe_src === 8'h00 && safe_flt === 1'b0);
      start_traffic(1);
      expect_t("USED0-1 quiet before", safe_src === 8'h00);
      @(negedge clk); force u_dut.u_sram_ctrl.g_dec.g_dup.reg_dec_use = 1'b0;
      repeat (40) @(negedge clk);
      release u_dut.u_sram_ctrl.g_dec.g_dup.reg_dec_use;
      expect_t("USED0-2 flag stuck at 0", safe_src === 8'h80 && safe_flt === 1'b1);
      do_reset();
      expect_t("USED0-3 cleared by reset", safe_src === 8'h00 && safe_flt === 1'b0);
      do_reset(); repeat (20) @(posedge clk);              // no traffic: the flag must be 0
      expect_t("USED1-1 quiet before", safe_src === 8'h00);
      @(negedge clk); force u_dut.u_sram_ctrl.g_dec.g_dup.reg_dec_use = 1'b1;
      repeat (40) @(negedge clk);
      release u_dut.u_sram_ctrl.g_dec.g_dup.reg_dec_use;
      expect_t("USED1-2 flag stuck at 1", safe_src === 8'h80 && safe_flt === 1'b1);
      do_reset();
      expect_t("USED1-3 cleared by reset", safe_src === 8'h00 && safe_flt === 1'b0);
      start_traffic(1);
      expect_t("USEDN-1 quiet before", safe_src === 8'h00);
      @(negedge clk); force u_dut.u_sram_ctrl.g_dec.g_dup.reg_dec_use_n = 1'b1;
      repeat (40) @(negedge clk);
      release u_dut.u_sram_ctrl.g_dec.g_dup.reg_dec_use_n;
      expect_t("USEDN-2 copy stuck at 1", safe_src === 8'h80 && safe_flt === 1'b1);
      do_reset();
      expect_t("USEDN-3 cleared by reset", safe_src === 8'h00 && safe_flt === 1'b0);
      -> ev_lat_done;
    end
  end endgenerate

  task automatic safety_directed;
    begin
      sfault_en = 1;       // alarms are expected here
      if (`ASIL >= 1) begin -> ev_wdog; @(ev_wdog_done); end
      if (`ASIL >= 2 && ECC != 0) begin -> ev_dupe; @(ev_dupe_done); -> ev_dupd; @(ev_dupd_done); -> ev_lat; @(ev_lat_done); end
      sfault_en = 0; aw_en = 0; w_en = 0; ar_en = 0;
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

  // ---------------------------------------------------------------------------------------------
  // Reset in each phase of a read-modify-write and with non-empty response FIFOs, then new traffic.
  // Expected: no AXI response, SRAM access or alarm during or right after reset, and the following traffic
  // passes the scoreboard. Needs a macro without write strobe (BWE=0) so that partial writes use RMW.
  // ---------------------------------------------------------------------------------------------
  function automatic bit rst_point(input int p);
    case (p)
      0:       rst_point = (u_dut.w_rmw_start === 1'b1);
      1:       rst_point = (u_dut.w_ph_rd === 1'b1);
      2:       rst_point = (u_dut.w_ph_wr === 1'b1);
      default: rst_point = (u_dut.u_rfifo.reg_empty === 1'b0) && (u_dut.u_bfifo.reg_empty === 1'b0);
    endcase
  endfunction

  task automatic reset_phase_all(input int nrounds);
    logic [AW-1:0] a; logic [LW-1:0] len; logic [2:0] sz; logic [1:0] bt; int to, skip;
    int hit [0:3];
    begin
      for (int p = 0; p < 4; p++) hit[p] = 0;
      for (int rnd = 0; rnd < nrounds; rnd++) for (int p = 0; p < 4; p++) begin
        if (p == 2 && RMWF != 0) continue;                      // the fast merge has no registered write phase
        max_gap = 0; gap_pct_aw = 0; gap_pct_w = 0; gap_pct_ar = 0;
        rdy_pct_b = (p == 3) ? 0 : 100; rdy_pct_r = (p == 3) ? 0 : 100;
        do_reset(); clear_tables();
        for (int i = 0; i < 12; i++) begin rand_burst(2048, SRAM_BYTES, 0, a, len, sz, bt); add_write(a, len, sz, bt, urand(0,15), 0); end
        for (int i = 0; i < 12; i++) begin rand_burst(0, 2048, 0, a, len, sz, bt); add_read(a, len, sz, bt, urand(0,15)); end
        b_got = 0; r_got = 0; aw_idx = 0; w_idx = 0; ar_idx = 0; t_first_set = 0; aw_gap = 0; w_gap = 0; ar_gap = 0;
        @(posedge clk); aw_en = 1; w_en = 1; ar_en = 1;
        skip = (p == 3) ? 0 : urand(0, 5);                      // which occurrence of the phase is hit
        for (to = 0; to < 2000; to++) begin
          @(negedge clk);
          if (rst_point(p)) begin if (skip == 0) break; skip--; end
        end
        if (to < 2000) hit[p]++;
        aw_en = 0; w_en = 0; ar_en = 0; rst_n = 0;
        repeat (3) @(negedge clk);
        checks++;
        if (bvalid !== 1'b0 || rvalid !== 1'b0 || (|s_we) !== 1'b0 || (|s_oe) !== 1'b0 || safe_flt === 1'b1) begin
          errors++; $display("[%0t] ERR not idle in reset (point %0d bvalid=%b rvalid=%b we=%b oe=%b flt=%b)", $time, p, bvalid, rvalid, s_we, s_oe, safe_flt);
        end
        rdy_pct_b = 100; rdy_pct_r = 100;
        do_reset(); clear_tables();
        for (int i = 0; i < 8; i++) begin rand_burst(0, SRAM_BYTES, 0, a, len, sz, bt); add_write(a, len, sz, bt, urand(0,15), 0); end
        run_tables("writes after reset", 0);
        clear_tables();
        for (int i = 0; i < 8; i++) add_read(i * 512, 127, 2, 1, i[3:0]);
        run_tables("reads after reset", 0);
      end
      $display("  reset points reached: rmw_start=%0d ph_rd=%0d ph_wr=%0d fifos_nonempty=%0d", hit[0], hit[1], hit[2], hit[3]);
      checks++;
      if (hit[0] == 0 || hit[1] == 0 || (RMWF == 0 && hit[2] == 0) || hit[3] == 0) begin errors++; $display("ERR a reset point was never reached"); end
    end
  endtask

`ifdef SPEC
`include "tb_spec_inject.svh"
`include "tb_spec_tests.svh"
`endif

  string mode; int rounds;
  initial begin
    errors = 0; checks = 0; cyc = 0; aw_en = 0; w_en = 0; ar_en = 0; n_aw = 0; n_wb = 0; n_ar = 0; n_rb = 0;
    awvalid = 0; wvalid = 0; arvalid = 0; awaddr = 0; araddr = 0; wdata = 0; wstrb = 0; wlast = 0; awlen = 0; arlen = 0;
    awsize = 0; arsize = 0; awburst = 0; arburst = 0; awid = 0; arid = 0; bready = 0; rready = 0;
    max_gap = 0; gap_pct_aw = 0; gap_pct_w = 0; gap_pct_ar = 0; rdy_pct_b = 100; rdy_pct_r = 100;
    fault_en = 0; addr_fault = 0; sfault_en = 0; flt_seen = 0; overlap_en = 0; rec_only = 0; wstrb_force = -1; exp_ce = 0; exp_ue = 0; ce_cnt = 0; ue_cnt = 0; rmw_cnt = 0; n_rmw_exp = 0;
    if (!$value$plusargs("MODE=%s", mode)) mode = "rand";
    if (!$value$plusargs("ROUNDS=%d", rounds)) rounds = 30;
    if ($value$plusargs("SEED=%d", seed_v)) begin int dummy; dummy = $urandom(seed_v); end
    repeat (3) @(posedge clk);
    if (mode == "perf") begin perf_all(); probe_rmw_latency(); end
    else if (mode == "fault") fault_all(rounds);
    else if (mode == "sfault") sfault_all(rounds);
    else if (mode == "safety") safety_directed();
    else if (mode == "rstphase") reset_phase_all(rounds);
`ifdef SPEC
    else if (mode == "spec") spec_all();
`endif
    else rand_all(rounds);
    // pass rule of the campaign: no dangerous upset without an alarm at a safety level (level 0 only measures),
    // and no alarm before an upset was applied (any level)
    if (mode == "sfault") errors = ((`ASIL >= 1) ? sf_silent : 0) + sf_early + sf_use_und;
    $display("STAT bursts=%0d strobe_patterns=%0d port_violations=%0d", n_bursts_tot, $countones(strb_seen), port_viol);
    if (x_flt_cycles != 0) $display("OBS o_safe_flt unknown (X) in %0d cycles", x_flt_cycles);
    $display("TB %s  mode=%s NB=%0d FD=%0d BWE=%0d RMWF=%0d ECC=%0d GRAN=%0d  checks=%0d errors=%0d rmw=%0d ce=%0d ue=%0d", (errors == 0) ? "PASS" : "FAIL", mode, NB, `FD, BWE, RMWF, ECC, GRAN, checks, errors, rmw_cnt, ce_cnt, ue_cnt);
    $finish;
  end

  `ifdef SPEC
  initial begin #4000000000; $display("TB FAIL global timeout"); $finish; end
`else
  initial begin #200000000; $display("TB FAIL global timeout"); $finish; end
`endif
endmodule
