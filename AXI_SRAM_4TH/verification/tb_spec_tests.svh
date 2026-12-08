// Mode "spec": the obligations SP-xx of sim/docs/00_plan/spec_testplan.md that need directed stimulus.
// The test plan and spec_expected.svh were written by a separate agent that read only the behaviour
// specification (sim/docs/00_plan/spec_extract.md). spec_expected.svh is included unchanged. This file was
// written with knowledge of the RTL: it implements the stimulus and applies the plan's pass criteria.
//   +SP=<n> runs one obligation only. Output: one "SPEC SP-nn PASS|FAIL|NOT_EXERCISED|N/A" line each.

// Two sets of expected values, each written by its own agent from the specification only:
// default: from a behaviour extract; SPEC_EXP_B: from sections 2 to 6 of DESIGN.md verbatim.
`ifdef SPEC_EXP_B
`include "spec_expected_b.svh"
`else
`include "spec_expected.svh"
`endif

  localparam int FSZ = $clog2(SW);                        // AXI size of a full-width beat

  // ---------------- alarm monitor ----------------
  logic [7:0] src_acc, src_prev; logic flt_prev; int lag_cnt; bit lag_bad, unsticky;
  always @(negedge clk) if (!rst_n) begin
    src_acc = 0; src_prev = 0; flt_prev = 0; lag_cnt = 0; lag_bad = 0; unsticky = 0;
  end else begin
    if ((src_prev & ~safe_src) != 0 || (flt_prev && !safe_flt)) unsticky = 1;
    if (safe_src != 0 && !safe_flt) begin lag_cnt++; if (lag_cnt > EXP_FLT_MAX_LAG) lag_bad = 1; end
    src_acc |= safe_src; src_prev = safe_src; flt_prev = safe_flt;
  end

  int oe_cyc = 0;
  always @(posedge clk) if (rst_n && (|s_oe)) oe_cyc++;

  // ---------------- reporting ----------------
  int sp_n, sp_bad;
  task automatic sp_begin; sp_n = 0; sp_bad = 0; endtask
  task automatic sp_chk(input bit ok, input string what);
    begin
      checks++; sp_n++;
      if (!ok) begin
        sp_bad++;
        if (sp_bad <= 8) begin errors++; $display("    fail: %s (src=%b flt=%b)", what, safe_src, safe_flt); end
      end
    end
  endtask
  task automatic sp_end(input string id, input string note);
    $display("SPEC %s %s checks=%0d failed=%0d %s", id, (sp_n == 0) ? "NOT_EXERCISED" : (sp_bad != 0) ? "FAIL" : "PASS",
             sp_n, sp_bad, note);
  endtask

  // the plan's alarm criteria for the alarms seen since the last reset
  task automatic chk_alm(input string what, input logic [7:0] must, input logic [7:0] any, input logic [7:0] may);
    begin
      sp_chk((src_acc & must) == must, {what, ": required source bit missing"});
      sp_chk(any == 0 || (src_acc & any) != 0, {what, ": no bit of the ANY mask"});
      sp_chk((src_acc & ~(must | any | may)) == 0, {what, ": source bit outside the allowed set"});
      sp_chk(!lag_bad, {what, ": o_safe_flt later than allowed"});
      sp_chk(!unsticky, {what, ": alarm not sticky"});
    end
  endtask

  `define EXPM(N) begin must = (`ASIL >= 2) ? EXP_``N``_MUST_L2 : EXP_``N``_MUST_L1; \
                        any  = (`ASIL >= 2) ? EXP_``N``_ANY_L2  : EXP_``N``_ANY_L1;  \
                        may  = (`ASIL >= 2) ? EXP_``N``_MAY_L2  : EXP_``N``_MAY_L1; end

  task automatic chk_ue_alarm(input string what, input bit rmw);
    logic [7:0] must, any, may;
    begin
      if (`ASIL == 0) sp_chk(src_acc == EXP_SRC_AT_L0 && !safe_flt, {what, ": level 0 raised an alarm"});
      else begin
        if (rmw) `EXPM(UE_RMW) else `EXPM(UE_READ)
        chk_alm(what, must, any, may);
      end
    end
  endtask

  // ---------------- helpers ----------------
  task automatic quiet_knobs;
    max_gap = 0; gap_pct_aw = 0; gap_pct_w = 0; gap_pct_ar = 0; rdy_pct_b = 100; rdy_pct_r = 100; wstrb_force = -1;
  endtask
  task automatic new_case; begin fault_en = 0; sfault_en = 0; overlap_en = 0; do_reset(); quiet_knobs(); end endtask
  task automatic fill(input int w0, input int n);
    begin clear_tables(); for (int i = 0; i < n; i++) add_write((w0 + i) * SW, 0, FSZ, 1, i[3:0], 1); run_tables("fill", 0); end
  endtask
  task automatic read1(input int w);
    begin clear_tables(); add_read(w * SW, 0, FSZ, 1, 4'h2); run_tables("read1", 0); repeat (2) @(posedge clk); end
  endtask

  // bit p (0..GRAN-1 data, GRAN..GRAN+CB-1 check) of code word g inside an SRAM word
  function automatic int bitpos(input int g, input int p);
    bitpos = (p < GRAN) ? (g * GRAN + p) : (DW + g * CB + (p - GRAN));
  endfunction
  task automatic mem_flip(input int w, input int g, input int p);
    logic [SDW-1:0] t;
    begin t = g_sram[0].u_sram.mem[w]; t[bitpos(g, p)] = ~t[bitpos(g, p)]; g_sram[0].u_sram.mem[w] = t; end
  endtask
  task automatic mem_flip2(input int w, input int g);
    int a, b;
    begin
      a = urand(0, GRAN + CB - 1); b = urand(0, GRAN + CB - 1); while (b == a) b = urand(0, GRAN + CB - 1);
      mem_flip(w, g, a); mem_flip(w, g, b);
    end
  endtask
  function automatic bit data_matches(input int w);
    logic [DW-1:0] e;
    for (int b = 0; b < SW; b++) e[b*8 +: 8] = ref_mem[(w * SW + b) % SRAM_BYTES];
    data_matches = (g_sram[0].u_sram.mem[w][DW-1:0] === e);
  endfunction

  // ---------------- SP-01 (overlapping reads; the random part runs in mode rand) ----------------
  int n_ov_old = 0, n_ov_new = 0;
  always @(posedge clk) if (rst_n && overlap_en && rvalid && rready && r_got < n_rb)
    for (int b = 0; b < SW; b++)
      if (rb_data[r_got][b*8 +: 8] !== ref_mem[(rq_addr[r_got] + b) % SRAM_BYTES]) begin
        if (rdata[b*8 +: 8] === rb_data[r_got][b*8 +: 8]) n_ov_old++; else n_ov_new++;
      end

  task automatic sp01_overlap;
    int e0, order [0:7], j, t;
    begin
      sp_begin();
      for (int k = 0; k < 60; k++) begin
        new_case(); fill(0, 64);
        max_gap = urand(0, 3); gap_pct_aw = urand(0, 50); gap_pct_w = urand(0, 50); gap_pct_ar = urand(0, 50);
        rdy_pct_b = urand(40, 100); rdy_pct_r = urand(40, 100);
        clear_tables();
        for (int i = 0; i < 12; i++) add_read(urand(0, 48) * SW, 15, FSZ, 1, i[3:0]);     // old values recorded here
        for (int i = 0; i < 8; i++) order[i] = i;
        for (int i = 7; i > 0; i--) begin j = urand(0, i); t = order[i]; order[i] = order[j]; order[j] = t; end
        for (int i = 0; i < 8; i++) add_write(order[i] * 8 * SW, 7, FSZ, 1, i[3:0], ($urandom % 2));  // each word once
        overlap_en = 1; e0 = errors; run_tables("overlap", 0); overlap_en = 0;
        sp_chk(errors == e0, "scoreboard in overlapping read/write run");
      end
      sp_chk(n_ov_old > 0 && n_ov_new > 0, "reads did not observe both old and new bytes");
      sp_end("SP-01-overlap", $sformatf("old_bytes=%0d new_bytes=%0d", n_ov_old, n_ov_new));
    end
  endtask

  // ---------------- SP-02 uncorrectable word met by a partial write ----------------
  task automatic sp02;
    logic [SDW-1:0] snap; int ue0, wb, len, e0, d_ue; logic [1:0] d_resp;
    begin
      if (!ECC || NB != 1 || !is_partial(SW'(1))) begin $display("SPEC SP-02 N/A"); return; end
      sp_begin();
      for (int rep = 0; rep < 5; rep++) for (int pos = 0; pos < 4; pos++) begin
        new_case(); fill(16, 12);
        len = (pos == 0) ? 0 : 3;
        wb = 16 + ((pos == 2) ? urand(1, 2) : (pos == 3) ? 3 : 0);
        mem_flip2(wb, 0); snap = g_sram[0].u_sram.mem[wb]; fk[wb] = 2; fg[wb] = 0; fault_en = 1;
        clear_tables(); wstrb_force = 1;
        add_write(16 * SW, len, FSZ, 1, 4'h3, 0);
        add_write(24 * SW, 0, FSZ, 1, 4'h3, 0);            // clean burst, same ID
        add_write(25 * SW, 0, FSZ, 1, 4'h7, 0);            // clean burst, other ID
        wstrb_force = -1; ue0 = ue_cnt; e0 = errors;
        run_tables("sp02", 0); repeat (4) @(posedge clk);
        sp_chk(errors == e0, "scoreboard");
        sp_chk(b_got == 3, "one B per burst");
        sp_chk(b_log[0] == EXP_UE_PARTIAL_BRESP, "BRESP of the failing burst");
        sp_chk(b_log[1] == EXP_NEXT_BURST_BRESP && b_log[2] == EXP_NEXT_BURST_BRESP, "BRESP of the following bursts");
        sp_chk((g_sram[0].u_sram.mem[wb] === snap) == (EXP_UE_PARTIAL_WRITES_WORD == 0), "bad word was written back");
        for (int w = 16; w <= 16 + len; w++) if (w != wb) sp_chk(data_matches(w), "other beat of the burst not stored");
        sp_chk(data_matches(24) && data_matches(25), "following burst not stored");
        sp_chk(ue_cnt - ue0 == EXP_UE_PULSE_CYCLES, "o_safe_ue cycles");
        chk_ue_alarm("partial write over bad word", 1);
      end
      // full-strobe write over a bad word: overwritten, no error
      new_case(); fill(16, 4); mem_flip2(17, 0); fk[17] = 2; fg[17] = 0; fault_en = 1; ue0 = ue_cnt;
      clear_tables(); add_write(17 * SW, 0, FSZ, 1, 4'h1, 1); e0 = errors; run_tables("sp02c", 0);
      sp_chk(errors == e0 && b_log[0] == 2'b00 && data_matches(17), "full write over bad word");
      read1(17);
      sp_chk(r_log[0] == 2'b00 && ue_cnt == ue0, "word still bad after a full write");
      // wstrb = 0 over a bad word: memory unchanged (response and o_safe_ue are not specified)
      new_case(); fill(16, 4); mem_flip2(17, 0); snap = g_sram[0].u_sram.mem[17]; fk[17] = 2; fg[17] = 0; fault_en = 1; ue0 = ue_cnt;
      clear_tables(); wstrb_force = 0; add_write(17 * SW, 0, FSZ, 1, 4'h1, 0); wstrb_force = -1;
      e0 = errors; run_tables("sp02d", 0); repeat (4) @(posedge clk); errors = e0;
      d_resp = b_log[0]; d_ue = ue_cnt - ue0;
      sp_chk(g_sram[0].u_sram.mem[17] === snap, "wstrb=0 changed the bad word");
      fault_en = 0;
      sp_end("SP-02", $sformatf("(wstrb=0 over bad word, record only: BRESP=%b ue_cycles=%0d)", d_resp, d_ue));
    end
  endtask

  // ---------------- SP-04 uncorrectable word on a read ----------------
  task automatic sp04;
    logic [SDW-1:0] s20, s21; int ue0, g, nbad, e0;
    begin
      if (!ECC || NB != 1) begin $display("SPEC SP-04 N/A"); return; end
      sp_begin();
      for (int rep = 0; rep < 4; rep++) for (int c = 0; c < 3; c++) begin
        new_case(); fill(16, 16);
        g = urand(0, NG - 1); nbad = (c == 0) ? 1 : 2;
        mem_flip2(20, g); fk[20] = 2; fg[20] = g;
        if (c != 0) begin mem_flip2(21, g); fk[21] = 2; fg[21] = g; end
        s20 = g_sram[0].u_sram.mem[20]; s21 = g_sram[0].u_sram.mem[21]; fault_en = 1; ue0 = ue_cnt;
        clear_tables();
        if (c == 0) add_read(20 * SW, 0, FSZ, 1, 4'h9); else add_read(16 * SW, 11, FSZ, 1, 4'h9);
        if (c == 2) rdy_pct_r = 20;
        e0 = errors; run_tables("sp04", 0); repeat (4) @(posedge clk);
        sp_chk(errors == e0, "scoreboard (data, RRESP, RID, RLAST)");
        for (int i = 0; i < n_rb; i++)
          sp_chk(r_log[i] == (((c == 0) || i == 4 || i == 5) ? 2'b10 : 2'b00), "RRESP of a beat");
        sp_chk(ue_cnt - ue0 == nbad * EXP_UE_PULSE_CYCLES, "o_safe_ue cycles");
        sp_chk(g_sram[0].u_sram.mem[20] === s20 && g_sram[0].u_sram.mem[21] === s21, "read changed the stored word");
        chk_ue_alarm("read of bad word", 0);
      end
      fault_en = 0;
      sp_end("SP-04", "");
    end
  endtask

  // ---------------- SP-05 every single-bit error is corrected ----------------
  task automatic sp05;
    logic [SDW-1:0] clean; int ce0, ue0, e0;
    begin
      if (!ECC || NB != 1) begin $display("SPEC SP-05 N/A"); return; end
      sp_begin();
      new_case(); fill(20, 1); clean = g_sram[0].u_sram.mem[20]; fault_en = 1;
      for (int g = 0; g < NG; g++) for (int p = 0; p < GRAN + CB; p++) begin
        g_sram[0].u_sram.mem[20] = clean; mem_flip(20, g, p); fk[20] = 1; fg[20] = g;
        ce0 = ce_cnt; ue0 = ue_cnt; e0 = errors; read1(20);
        sp_chk(errors == e0 && r_log[0] == 2'b00, "corrected data / RRESP");
        sp_chk(ce_cnt - ce0 == 1 && ue_cnt == ue0, "ce / ue pulses");
      end
      if (NG >= 2) begin
        g_sram[0].u_sram.mem[20] = clean; mem_flip(20, 0, urand(0, GRAN + CB - 1)); mem_flip(20, 1, urand(0, GRAN + CB - 1));
        fk[20] = 1; fg[20] = 0; ce0 = ce_cnt; ue0 = ue_cnt; e0 = errors; read1(20);
        sp_chk(errors == e0 && r_log[0] == 2'b00 && ce_cnt - ce0 == 1 && ue_cnt == ue0, "one flip in each of two code words");
      end
      sp_chk(src_acc == 8'h00 && safe_flt == (EXP_CE_SETS_FLT != 0), "a corrected error raised an alarm");
      fault_en = 0;
      sp_end("SP-05", "");
    end
  endtask

  // ---------------- SP-06 every double-bit error in a code word is flagged ----------------
  task automatic sp06;
    logic [SDW-1:0] clean; int ue0, w, pairs;
    begin
      if (!ECC || NB != 1) begin $display("SPEC SP-06 N/A"); return; end
      sp_begin(); pairs = 0;
      for (int rep = 0; rep < 2; rep++) for (int a = 0; a < 2; a++) begin
        w = (a == 0) ? 20 : (WORDS - 3);
        new_case(); fill(w, 1); clean = g_sram[0].u_sram.mem[w]; fault_en = 1; fk[w] = 2; fg[w] = 0;
        for (int i = 0; i < GRAN + CB; i++) for (int j = i + 1; j < GRAN + CB; j++) begin
          g_sram[0].u_sram.mem[w] = clean; mem_flip(w, 0, i); mem_flip(w, 0, j);
          ue0 = ue_cnt; read1(w); pairs++;
          sp_chk(r_log[0] == 2'b10 && ue_cnt - ue0 == 1, "double error not flagged");
        end
        fault_en = 0;
      end
      sp_end("SP-06", $sformatf("pairs=%0d", pairs));
    end
  endtask

  // ---------------- SP-07 implicit scrub on a partial write ----------------
  task automatic sp07;
    logic [SDW-1:0] bad; int ce0, ue0, e0;
    begin
      if (!ECC || NB != 1 || !is_partial(SW'(1))) begin $display("SPEC SP-07 N/A"); return; end
      sp_begin();
      for (int p = 0; p < GRAN + CB; p++) begin
        new_case(); fill(20, 1); mem_flip(20, 0, p); fk[20] = 1; fg[20] = 0; fault_en = 1;
        clear_tables(); wstrb_force = 1; add_write(20 * SW, 0, FSZ, 1, 4'h4, 0); wstrb_force = -1;
        ce0 = ce_cnt; ue0 = ue_cnt; e0 = errors; run_tables("sp07w", 0); repeat (4) @(posedge clk);
        sp_chk(errors == e0 && b_log[0] == 2'b00, "response of the partial write");
        sp_chk(ce_cnt - ce0 >= 1 && ue_cnt == ue0, "correction not reported");
        sp_chk(data_matches(20) == (EXP_SBE_PARTIAL_SCRUBS != 0), "stored data not corrected and merged");
        ce0 = ce_cnt; e0 = errors; read1(20);
        sp_chk(errors == e0 && r_log[0] == 2'b00 && ce_cnt == ce0 && ue_cnt == ue0, "stored word still not a valid code word");
      end
      if (MGW > 1 && NG > 1) for (int p = 0; p < GRAN + CB; p++) begin
        new_case(); fill(20, 1); mem_flip(20, NG - 1, p); bad = g_sram[0].u_sram.mem[20]; fault_en = 1;
        clear_tables(); wstrb_force = 1; add_write(20 * SW, 0, FSZ, 1, 4'h4, 0); wstrb_force = -1;
        fk[20] = 1; fg[20] = NG - 1; run_tables("sp07u", 0); repeat (4) @(posedge clk);
        sp_chk(g_sram[0].u_sram.mem[20][(NG-1)*GRAN +: GRAN] === bad[(NG-1)*GRAN +: GRAN] &&
               g_sram[0].u_sram.mem[20][DW + (NG-1)*CB +: ((CB > 0) ? CB : 1)] === bad[DW + (NG-1)*CB +: ((CB > 0) ? CB : 1)],
               "untouched code word was rewritten");
      end
      fault_en = 0;
      sp_end("SP-07", "");
    end
  endtask

  // ---------------- SP-08 address is part of the code word ----------------
  task automatic sp08;
    int a, b, d, w1, ce0, ue0, n3, n3_silent, n3_ce, n3_ue;
    begin
      if (!ECC || NB != 1) begin $display("SPEC SP-08 N/A"); return; end
      sp_begin(); n3 = 0; n3_silent = 0; n3_ce = 0; n3_ue = 0;
      for (int k = 0; k < 10 + 45 + 200; k++) begin
        if (k < 10) d = 1 << k;
        else if (k < 55) begin
          int idx; idx = 0; d = 0;
          for (int i = 0; i < 10; i++) for (int j = i + 1; j < 10; j++) begin if (idx == k - 10) d = (1 << i) | (1 << j); idx++; end
        end else begin d = urand(7, 1023); while ($countones(d) < 3) d = urand(7, 1023); end
        a = urand(0, 255); b = a ^ d; w1 = $countones(d);
        new_case(); fill(a, 1);
        g_sram[0].u_sram.mem[b % WORDS] = g_sram[0].u_sram.mem[a % WORDS];
        fault_en = 1; ce0 = ce_cnt; ue0 = ue_cnt; rec_only = 1; read1(b); rec_only = 0;
        if (w1 == 1) sp_chk(r_log[0] == 2'b10 && ue_cnt > ue0, "single-bit address difference not flagged");
        else if (w1 == 2) sp_chk((r_log[0] == 2'b10 && ue_cnt > ue0) || ce_cnt > ce0, "two-bit address difference silent");
        else begin
          n3++;
          if (r_log[0] == 2'b10) n3_ue++; else if (ce_cnt > ce0) n3_ce++; else n3_silent++;
        end
        fault_en = 0;
      end
      sp_end("SP-08", $sformatf("(3+ bit differences, record only: n=%0d ue=%0d ce=%0d silent=%0d)", n3, n3_ue, n3_ce, n3_silent));
    end
  endtask

  // ---------------- SP-09 strobe handling ----------------
  task automatic sp09;
    logic [SDW-1:0] snap [0:7]; int e0, oe0, len;
    begin
      if (NB != 1) begin $display("SPEC SP-09 N/A"); return; end
      sp_begin();
      for (int s = 0; s < (1 << SW); s++) for (int k = 0; k < 2; k++) begin
        len = (k == 0) ? 0 : 3;
        new_case(); fill(40, 8);
        for (int i = 0; i < 8; i++) snap[i] = g_sram[0].u_sram.mem[40 + i];
        clear_tables(); wstrb_force = s; add_write(40 * SW, len, FSZ, 1, 4'h6, 0); wstrb_force = -1;
        e0 = errors; oe0 = oe_cyc; run_tables("sp09", 0); repeat (4) @(posedge clk);
        sp_chk(errors == e0, "scoreboard");
        sp_chk(b_log[0] == ((s == 0) ? EXP_WSTRB0_BRESP : 2'b00), "BRESP");
        if (!is_partial(SW'(s))) sp_chk(oe_cyc == oe0, "SRAM read for a beat that is not partial");
        for (int i = 0; i < 8; i++) begin
          if (i > len || (s == 0 && EXP_WSTRB0_CHANGES_MEM == 0)) sp_chk(g_sram[0].u_sram.mem[40 + i] === snap[i], "untouched word changed");
          else begin
            sp_chk(data_matches(40 + i), "stored data");
            if (MGW > 1) for (int g = 0; g < MGW; g++) if (((s >> (g * GBM)) & ((1 << GBM) - 1)) == 0)
              for (int b = 0; b < SDW; b++)
                if (ECC ? ((b >= g*GRAN && b < (g+1)*GRAN) || (b >= DW + g*CB && b < DW + (g+1)*CB)) : (b >= g*8 && b < (g+1)*8))
                  if (g_sram[0].u_sram.mem[40 + i][b] !== snap[i][b]) sp_chk(0, "strobe group without a strobe changed");
          end
        end
      end
      sp_end("SP-09", $sformatf("strobe_values=%0d", 1 << SW));
    end
  endtask

  // ---------------- SP-10 RMW against concurrent reads ----------------
  int n_contend = 0, n_rfull = 0;
  always @(posedge clk) if (rst_n) begin
    if (u_dut.w_rmw_start && u_dut.w_req_read) n_contend++;
    if (u_dut.u_rfifo.reg_full) n_rfull++;
  end
  task automatic sp10;
    logic [AW-1:0] a; int e0;
    begin
      if (BWE != 0) begin $display("SPEC SP-10 N/A"); return; end
      sp_begin();
      for (int k = 0; k < 12; k++) begin
        new_case(); rdy_pct_r = (k % 2) ? 12 : 100;
        clear_tables();
        for (int i = 0; i < 12; i++) begin
          wstrb_force = urand(1, (1 << SW) - 2); add_write(2048 + i * 16 * SW % 1024, 15, FSZ, 1, i[3:0], 0); wstrb_force = -1;
        end
        for (int i = 0; i < 24; i++) add_read(urand(0, (2048 - 16 * SW) / SW) * SW, 15, FSZ, 1, i[3:0]);
        e0 = errors; run_tables("sp10", 0);
        sp_chk(errors == e0, "scoreboard, credit invariant and port rules");
        sp_chk(r_got == n_rb && b_got == n_aw, "beat counts");
      end
      sp_chk(n_contend > 0 && n_rfull > 0, "no contention or R FIFO never full");
      sp_end("SP-10", $sformatf("rmw_start_with_read_waiting=%0d rfifo_full_cycles=%0d port_violations=%0d", n_contend, n_rfull, port_viol));
    end
  endtask

  // ---------------- fault classes: ALM procedure of the plan ----------------
  int kinj_cnt = 0; bit k_done; int k_req_c, k_req_t;
  // state when the upset is applied: FIFO fill (0 empty, 1 partly, 2 full) or head valid / idle, and the
  // last-beat flag of the beat generator (for the diagnosis of misses on the beat counter)
  int k_fill [0:3][0:2]; int k_hv [0:1]; bit k_last;
  int k_conf_after;      // cycles with both a read and a write request after the upset (arbiter state is used then)
  always @(posedge clk) if (!rst_n) k_conf_after = 0;
  else if (k_done && u_dut.w_req_read && u_dut.w_req_write) k_conf_after++;
  task automatic k_snapshot;
    int f;
    begin
      f = -1;
      if (k_req_c == C_FIFO_POINTER || k_req_c == C_FIFO_FLAG || k_req_c == C_FIFO_PTR_SHADOW) f = k_req_t / 2;
      if (k_req_c == C_CREDIT || k_req_c == C_CREDIT_SHADOW) f = 1;
      if (f >= 0 && f < 4 && fifo_state(f) >= 0) k_fill[f][fifo_state(f)]++;
      if (k_req_c == C_HEAD_VALID || k_req_c == C_HEAD_VALID_COPY)
        k_hv[(k_req_t == 0) ? u_dut.u_axbeat_wr.reg_hvalid : u_dut.u_axbeat_rd.reg_hvalid]++;
      k_last = (k_req_t < 5) ? u_dut.u_axbeat_wr.reg_last : u_dut.u_axbeat_rd.reg_last;
      k_conf_after = 0;
    end
  endtask
  task automatic k_inject_live;
    begin
      while (!k_live(k_req_c, k_req_t) && (aw_en || w_en || ar_en)) @(negedge clk);
      if (k_live(k_req_c, k_req_t) && (aw_en || w_en || ar_en)) begin k_snapshot(); k_apply(k_req_c, k_req_t); k_done = 1; end
    end
  endtask
  always @(negedge clk) if (kinj_cnt > 0) begin kinj_cnt = kinj_cnt - 1; if (kinj_cnt == 0) k_inject_live(); end

  task automatic alm_traffic(input int seed);
    logic [AW-1:0] a; logic [LW-1:0] len; logic [2:0] sz; logic [1:0] bt; int n, d;
    begin
      d = $urandom(seed);
      max_gap = urand(0, 2); gap_pct_aw = urand(0, 30); gap_pct_w = urand(0, 30); gap_pct_ar = urand(0, 30);
      rdy_pct_b = ($urandom % 3 == 0) ? 10 : urand(60, 100); rdy_pct_r = ($urandom % 3 == 0) ? 10 : urand(60, 100);
      clear_tables();
      if (seed % 3 == 0) begin
        rdy_pct_b = 5; rdy_pct_r = 8; max_gap = 0;
        n = urand(18, 24);
        for (int i = 0; i < n; i++) begin rand_burst(2048, SRAM_BYTES, 0, a, len, sz, bt); len = (bt == 2'b10) ? 1 : (len & 1); add_write(a, len, sz, bt, urand(0,15), ($urandom % 3 == 0)); end
        n = urand(18, 24);
        for (int i = 0; i < n; i++) begin rand_burst(0, 2048, 0, a, len, sz, bt); len = (bt == 2'b10) ? 1 : (len & 3); add_read(a, len, sz, bt, urand(0,15)); end
      end else begin
        n = urand(8, 12);
        for (int i = 0; i < n; i++) begin rand_burst(2048, SRAM_BYTES, 0, a, len, sz, bt); if (len > 15) len = 15; add_write(a, len, sz, bt, urand(0,15), ($urandom % 3 == 0)); end
        n = urand(8, 12);
        for (int i = 0; i < n; i++) begin rand_burst(0, 2048, 0, a, len, sz, bt); if (len > 15) len = 15; add_read(a, len, sz, bt, urand(0,15)); end
      end
    end
  endtask

  int alm_seed = 1000;
  task automatic alm_trial(input int c, input int t, output logic [7:0] src, output bit dangerous, output bit clean_ok);
    int e0, seed, dly;
    begin
      alm_seed++; seed = alm_seed;
      fault_en = 0; sfault_en = 0; do_reset(); alm_traffic(seed); e0 = errors; run_tables("alm clean", 0);
      repeat (4) @(posedge clk);
      clean_ok = (errors == e0) && (src_acc == 0);
      sfault_en = 1; hung = 0; to_lim = 3000; do_reset(); alm_traffic(seed); e0 = errors;
      k_req_c = c; k_req_t = t; k_done = 0; dly = urand(3, 90); kinj_cnt = dly;
      run_tables("alm inject", 0);
      repeat (`TMO + 32) @(posedge clk);
      src = src_acc; dangerous = (errors > e0) || hung;
      errors = e0; kinj_cnt = 0; hung = 0; sfault_en = 0; to_lim = 60000;
    end
  endtask

  task automatic alm_class(input int c, input string name, input logic [7:0] must, input logic [7:0] any, input logic [7:0] may);
    int n, nl, miss, extra, lagn, stick, cleanb, silent, dang, b, w, t_miss, t_n, t_silent, unused;
    logic [7:0] src, xbits; bit dangerous, clean_ok;
    begin
      if (k_targets(c) == 0) begin $display("  CLASS %-16s N/A (state does not exist in this build)", name); return; end
      unused = 0; n = 0; nl = 0; miss = 0; extra = 0; lagn = 0; stick = 0; cleanb = 0; silent = 0; dang = 0; xbits = 0;
      for (int f = 0; f < 4; f++) for (int s = 0; s < 3; s++) k_fill[f][s] = 0;
      k_hv[0] = 0; k_hv[1] = 0;
      for (int t = 0; t < k_targets(c); t++) begin
        b = 0; w = 1; t_miss = 0; t_n = 0; t_silent = 0;
        do begin
          k_bit = b; k_done = 0;
          for (int tries = 0; tries < 6 && !k_done; tries++) alm_trial(c, t, src, dangerous, clean_ok);
          if (!k_done) nl++;
          else begin
            n++; t_n++; w = k_w;
            if (dangerous) dang++;
            if (!clean_ok) cleanb++;
            // Accepted by the user on 2026-12-08: a flip of the shadow arbiter's round-robin bit with no cycle of
            // competing requests before reset never reaches a compared output. Counted and listed, not a miss.
            if (c == C_SHADOW_CTRL && t == 0 && src == 0 && !dangerous && k_conf_after == 0) begin
              unused++;
              $display("    never used %s target %0d bit %0d seed %0d: no competing requests after the upset", name, t, b, alm_seed);
            end else if ((src & must) != must || (any != 0 && (src & any) == 0)) begin
              miss++; t_miss++;
              if (miss <= 12) $display("    miss %s target %0d bit %0d seed %0d: src=%b must=%b any=%b dangerous=%0d last_beat_at_upset=%0d contended_cycles_after=%0d", name, t, b, alm_seed, src, must, any, dangerous, k_last, k_conf_after);
            end
            if ((src & ~(must | any | may)) != 0) begin extra++; xbits |= src & ~(must | any | may); end
            if (lag_bad) lagn++;
            if (unsticky) stick++;
            if (src == 0 && dangerous) begin silent++; t_silent++; end
          end
          b++;
        end while (b < ((c == C_CREDIT || c == C_CREDIT_SHADOW) ? 36 : (c == C_FIFO_POINTER || c == C_FIFO_FLAG) ? 24 :
                         (w > 12) ? w : 12) && b < 64);
        if (t_miss != 0) $display("    %s target %0d: %0d of %0d trials without the required bit (%0d of them dangerous and silent)", name, t, t_miss, t_n, t_silent);
        sp_chk(t_n != 0, {name, ": a target was never exercised"});
      end
      $display("  CLASS %-16s L%0d trials=%0d not_live=%0d dangerous=%0d miss=%0d extra=%0d(%h) flt_lag=%0d not_sticky=%0d clean_run_bad=%0d silent_dangerous=%0d never_used=%0d",
               name, `ASIL, n, nl, dang, miss, extra, xbits, lagn, stick, cleanb, silent, unused);
      // the plan asks for these upsets with the FIFO empty, partly filled and full
      if (c == C_FIFO_POINTER || c == C_FIFO_FLAG || c == C_CREDIT) begin
        for (int f = 0; f < 4; f++) if (c == C_CREDIT ? (f == 1) : (f < k_targets(c) / 2)) begin
          $display("    %s FIFO %0d at the upset: empty=%0d partly=%0d full=%0d", name, f, k_fill[f][0], k_fill[f][1], k_fill[f][2]);
          sp_chk(k_fill[f][0] > 0 && k_fill[f][1] > 0 && k_fill[f][2] > 0, {name, ": a fill state was never hit"});
        end
      end
      if (c == C_HEAD_VALID || c == C_HEAD_VALID_COPY) begin
        $display("    %s head at the upset: idle=%0d valid=%0d", name, k_hv[0], k_hv[1]);
        sp_chk(k_hv[0] > 0 && k_hv[1] > 0, {name, ": head valid or idle never hit"});
      end
      sp_chk(miss == 0, {name, ": required source bit missing"});
      sp_chk(extra == 0, {name, ": source bit outside the allowed set"});
      sp_chk(lagn == 0, {name, ": o_safe_flt later than allowed"});
      sp_chk(stick == 0, {name, ": alarm not sticky"});
      sp_chk(cleanb == 0, {name, ": alarm or error without an upset"});
    end
  endtask

  `define ALMC(N) begin logic [7:0] must, any, may; `EXPM(N) alm_class(C_``N, `"N`", must, any, may); end

  // ---------------- SP-15 / SP-14 directed: the flag already holds an error ----------------
  longint t_src3, t_bhs;
  always @(posedge clk) if (!rst_n) begin t_src3 = -1; t_bhs = -1; end
  else begin
    if (safe_src[3] && t_src3 < 0) t_src3 = cyc;
    if (bvalid && bready && t_bhs < 0) t_bhs = cyc;
  end

  task automatic ue_state_case(input int c, input int t, input string what, input logic [7:0] may);
    int to, e0;
    begin
      new_case(); fill(16, 12);
      mem_flip2(17, 0); fk[17] = 2; fg[17] = 0; fault_en = 1; sfault_en = 1;
      clear_tables(); wstrb_force = 1; add_write(16 * SW, (c == C_RMW_BAD) ? 0 : 7, FSZ, 1, 4'h3, 0);
      if (c == C_RMW_BAD) begin clear_tables(); add_write(17 * SW, 0, FSZ, 1, 4'h3, 0); end
      wstrb_force = -1;
      e0 = errors; b_got = 0; aw_idx = 0; w_idx = 0; ar_idx = 0; r_got = 0;
      @(posedge clk); t_src3 = -1; t_bhs = -1; aw_en = 1; w_en = 1;     // only the response of this burst
      for (to = 0; to < 500; to++) begin
        @(negedge clk);
        if ((c == C_RMW_BAD) ? (u_dut.w_rmw_wr_now === 1'b1) : (u_dut.reg_ue_acc === 1'b1)) break;
      end
      sp_chk(to < 500, {what, ": state never reached"});
      k_bit = 0; k_apply(c, t);
      for (to = 0; to < 500 && b_got < n_aw; to++) @(posedge clk);
      repeat (8) @(posedge clk); aw_en = 0; w_en = 0; errors = e0;
      chk_alm(what, 8'h08, 8'h00, may);
      if (c == C_UE_ACCUM && t_bhs >= 0 && b_log[0] == 2'b00)
        sp_chk(t_src3 >= 0 && t_src3 <= t_bhs + EXP_FLT_MAX_LAG, {what, ": OKAY response before the alarm"});
      sfault_en = 0; fault_en = 0;
    end
  endtask

  task automatic sp11; sp_begin(); `ALMC(FIFO_ENTRY) sp_end("SP-11", ""); endtask
  task automatic sp12; sp_begin(); `ALMC(FIFO_POINTER) `ALMC(FIFO_FLAG) `ALMC(FIFO_PTR_SHADOW) sp_end("SP-12", ""); endtask
  task automatic sp13; sp_begin(); `ALMC(HEAD_STATE) `ALMC(HEAD_VALID) `ALMC(HEAD_VALID_COPY) sp_end("SP-13", ""); endtask
  task automatic sp14;
    logic [7:0] may_bad;
    begin
      sp_begin(); `ALMC(RET_TAG) `ALMC(RET_BANK) `ALMC(MERGE_REG) `ALMC(MERGE_COPY)
      // RMW uncorrectable flag: the plan asks for bit 3 and nothing outside bits 0 and 3 (and 6 at level 2)
      may_bad = (`ASIL >= 2) ? 8'h41 : 8'h01;
      alm_class(C_RMW_BAD, "RMW_BAD_0to1", 8'h08, 8'h00, may_bad);
      if (ECC && RMWF == 0 && NB == 1 && is_partial(SW'(1))) begin
        ue_state_case(C_RMW_BAD, 0, "RMW flag 1 to 0", may_bad);
        ue_state_case(C_RMW_BAD, 1, "RMW flag copy 0 to 1", may_bad);
      end
      sp_end("SP-14", "");
    end
  endtask
  task automatic sp15;
    logic [7:0] may_acc;
    begin
      sp_begin(); `ALMC(UE_ACCUM) `ALMC(UE_ACCUM_COPY) `ALMC(RMW_PHASE) `ALMC(RMW_PHASE_COPY)
      // accumulator already holding an error; the uncorrectable word also sets bit 0
      may_acc = (`ASIL >= 2) ? (EXP_UE_ACCUM_MAY_L2 | 8'h01) : (EXP_UE_ACCUM_MAY_L1 | 8'h01);
      if (ECC && RMWF == 0 && NB == 1 && is_partial(SW'(1))) begin
        ue_state_case(C_UE_ACCUM, 0, "accumulator 1 to 0", may_acc);
        ue_state_case(C_UE_ACCUM_COPY, 0, "accumulator copy while set", may_acc);
      end
      sp_end("SP-15", "");
    end
  endtask
  task automatic sp16; sp_begin(); `ALMC(CREDIT) `ALMC(CREDIT_SHADOW) sp_end("SP-16", ""); endtask
  task automatic main_forces(output int nf, output int nd);
    logic v; int e0;
    begin
      nf = 0; nd = 0;
      for (int sig = 0; sig < 3; sig++) for (int k = 0; k < 8; k++) begin
        alm_seed++; sfault_en = 1; to_lim = 3000; hung = 0; do_reset(); alm_traffic(alm_seed); e0 = errors;
        b_got = 0; r_got = 0; aw_idx = 0; w_idx = 0; ar_idx = 0;
        @(posedge clk); aw_en = 1; w_en = 1; ar_en = 1;
        repeat (urand(6, 60)) @(posedge clk);
        for (int to = 0; to < 200; to++) begin @(negedge clk); if (u_dut.w_req_read || u_dut.w_req_write) break; end
        case (sig)
          0: begin v = ~u_dut.u_arbiter.o_arb_sel; force u_dut.u_arbiter.o_arb_sel = v; @(negedge clk); release u_dut.u_arbiter.o_arb_sel; end
          1: begin v = ~u_dut.u_arbiter.o_arb_write_en; force u_dut.u_arbiter.o_arb_write_en = v; @(negedge clk); release u_dut.u_arbiter.o_arb_write_en; end
          default: begin v = ~u_dut.u_rmw_ctl.o_busy; force u_dut.u_rmw_ctl.o_busy = v; @(negedge clk); release u_dut.u_rmw_ctl.o_busy; end
        endcase
        repeat (12) @(posedge clk);
        nf++; if (src_acc[6]) nd++;
        aw_en = 0; w_en = 0; ar_en = 0; errors = e0; hung = 0; sfault_en = 0; to_lim = 60000;
      end
    end
  endtask

  task automatic sp17;
    int nf, nd;
    begin
      if (`ASIL < 2) begin $display("SPEC SP-17 N/A"); return; end
      sp_begin(); `ALMC(SHADOW_HEAD) `ALMC(SHADOW_CTRL)
      main_forces(nf, nd);
      sp_end("SP-17", $sformatf("(the bank-arbiter shadow has no state; record only: forced main control signals detected on bit 6 in %0d of %0d cases)", nd, nf));
    end
  endtask

  // ---------------- SP-18 duplicated ECC encoder and decoder ----------------
  event ev_fon, ev_foff;
  int f_unit, f_bit;              // unit: 0 encoder, 1 encoder copy, 2 decoder, 3 decoder copy
  generate if (`ASIL >= 2 && ECC != 0) begin : g_force_ecc
    logic [127:0] fv;
    `define FV(sig) begin fv = 128'(sig); fv[f_bit_of] = ~fv[f_bit_of]; end
    int f_bit_of;
    always @(ev_fon) begin
      f_bit_of = (f_unit >= 2 && f_bit >= GRAN) ? 0 : f_bit;
      case (f_unit)
        0: begin `FV(u_dut.u_sram_ctrl.g_enc.g_grp[0].u_enc.o_chk) force u_dut.u_sram_ctrl.g_enc.g_grp[0].u_enc.o_chk = fv[CB-1:0]; end
        1: begin `FV(u_dut.u_sram_ctrl.g_enc.g_dup.g_grp[0].u_enc_s.o_chk) force u_dut.u_sram_ctrl.g_enc.g_dup.g_grp[0].u_enc_s.o_chk = fv[CB-1:0]; end
        2: if (f_bit < GRAN) begin `FV(u_dut.u_sram_ctrl.g_dec.g_grp[0].u_dec.o_data) force u_dut.u_sram_ctrl.g_dec.g_grp[0].u_dec.o_data = fv[GRAN-1:0]; end
           else if (f_bit == GRAN) begin `FV(u_dut.u_sram_ctrl.g_dec.g_grp[0].u_dec.o_sbe) force u_dut.u_sram_ctrl.g_dec.g_grp[0].u_dec.o_sbe = fv[0]; end
           else begin `FV(u_dut.u_sram_ctrl.g_dec.g_grp[0].u_dec.o_ue) force u_dut.u_sram_ctrl.g_dec.g_grp[0].u_dec.o_ue = fv[0]; end
        default:
           if (f_bit < GRAN) begin `FV(u_dut.u_sram_ctrl.g_dec.g_dup.g_grp[0].u_dec_s.o_data) force u_dut.u_sram_ctrl.g_dec.g_dup.g_grp[0].u_dec_s.o_data = fv[GRAN-1:0]; end
           else if (f_bit == GRAN) begin `FV(u_dut.u_sram_ctrl.g_dec.g_dup.g_grp[0].u_dec_s.o_sbe) force u_dut.u_sram_ctrl.g_dec.g_dup.g_grp[0].u_dec_s.o_sbe = fv[0]; end
           else begin `FV(u_dut.u_sram_ctrl.g_dec.g_dup.g_grp[0].u_dec_s.o_ue) force u_dut.u_sram_ctrl.g_dec.g_dup.g_grp[0].u_dec_s.o_ue = fv[0]; end
      endcase
    end
    always @(ev_foff) begin
      release u_dut.u_sram_ctrl.g_enc.g_grp[0].u_enc.o_chk;
      release u_dut.u_sram_ctrl.g_enc.g_dup.g_grp[0].u_enc_s.o_chk;
      release u_dut.u_sram_ctrl.g_dec.g_grp[0].u_dec.o_data;
      release u_dut.u_sram_ctrl.g_dec.g_grp[0].u_dec.o_sbe;
      release u_dut.u_sram_ctrl.g_dec.g_grp[0].u_dec.o_ue;
      release u_dut.u_sram_ctrl.g_dec.g_dup.g_grp[0].u_dec_s.o_data;
      release u_dut.u_sram_ctrl.g_dec.g_dup.g_grp[0].u_dec_s.o_sbe;
      release u_dut.u_sram_ctrl.g_dec.g_dup.g_grp[0].u_dec_s.o_ue;
    end
  end endgenerate

  function automatic bit use_cycle(input int unit, input int kind);   // the unit's output is used in this cycle
    if (unit < 2) use_cycle = (kind == 0) ? ((|s_we) && !u_dut.w_rmw_wr_now) : (u_dut.w_rmw_wr_now === 1'b1);
    else          use_cycle = (kind == 0) ? (u_dut.u_sram_ctrl.reg_rd_pending === 1'b1) : (u_dut.w_ph_rd === 1'b1);
  endfunction

  task automatic sp18;
    int nbits, to, e0, n, idle_alarm; string who;
    logic [7:0] must, any, may;
    begin
      if (`ASIL < 2 || !ECC) begin $display("SPEC SP-18 N/A"); return; end
      sp_begin(); n = 0; idle_alarm = 0;
      for (int unit = 0; unit < 4; unit++) begin
        nbits = (unit < 2) ? CB : GRAN + 2;
        for (int kind = 0; kind < 2; kind++) begin
          if (kind == 1 && (!is_partial(SW'(1)) || RMWF != 0)) continue;
          who = $sformatf("unit %0d use %0d", unit, kind);
          for (int b = 0; b < nbits; b++) begin
            new_case(); fill(0, 8); clear_tables();
            if (unit < 2 && kind == 0) for (int i = 0; i < 4; i++) add_write((16 + 8*i) * SW, 7, FSZ, 1, i[3:0], 1);
            else if (kind == 1) begin wstrb_force = 1; for (int i = 0; i < 4; i++) add_write((16 + 8*i) * SW, 7, FSZ, 1, i[3:0], 0); wstrb_force = -1; end
            else for (int i = 0; i < 4; i++) add_read(0, 7, FSZ, 1, i[3:0]);
            sfault_en = 1; to_lim = 3000; e0 = errors;
            b_got = 0; r_got = 0; aw_idx = 0; w_idx = 0; ar_idx = 0;
            @(posedge clk); aw_en = 1; w_en = 1; ar_en = 1;
            for (to = 0; to < 500; to++) begin @(negedge clk); if (use_cycle(unit, kind)) break; end
            sp_chk(to < 500, {who, ": output never used"});
            f_unit = unit; f_bit = b; -> ev_fon; @(negedge clk); -> ev_foff;
            for (to = 0; to < 800 && (b_got < n_aw || r_got < n_rb); to++) @(posedge clk);
            repeat (8) @(posedge clk); aw_en = 0; w_en = 0; ar_en = 0; errors = e0; sfault_en = 0; to_lim = 60000;
            n++;
            if (unit == 0 || unit == 1) `EXPM(ECC_ENC_COPY) else `EXPM(ECC_DEC_COPY)
            chk_alm($sformatf("%s bit %0d", who, b), must, any, may);
          end
        end
        // one forced cycle while the block is idle: recorded only
        new_case(); repeat (5) @(posedge clk); sfault_en = 1;
        @(negedge clk); f_unit = unit; f_bit = 0; -> ev_fon; @(negedge clk); -> ev_foff;
        repeat (8) @(posedge clk); if (src_acc != 0) idle_alarm++; sfault_en = 0;
      end
      sp_end("SP-18", $sformatf("forced_used_cycles=%0d idle_forces_with_alarm=%0d of 4", n, idle_alarm));
    end
  endtask

  // ---------------- SP-19 arbitration watchdog ----------------
  task automatic grant_off(input int cycles, output int pending);
    begin
      pending = 0;
      @(negedge clk); force u_dut.u_arbiter.o_arb_sel = 1'b0; force u_dut.u_arbiter.o_arb_write_en = 1'b0;
      for (int i = 0; i < cycles; i++) begin
        @(negedge clk); if (u_dut.w_req_read === 1'b1 || u_dut.w_req_write === 1'b1) pending++;
      end
      release u_dut.u_arbiter.o_arb_sel; release u_dut.u_arbiter.o_arb_write_en;
    end
  endtask

  task automatic wd_traffic(input bit reads);
    begin
      new_case(); clear_tables(); sfault_en = 1;
      for (int i = 0; i < 40; i++)
        if (reads) add_read((i % 8) * 16 * SW, 15, FSZ, 1, i[3:0]);
        else add_write(2048 + (i % 8) * 16 * SW, 15, FSZ, 1, i[3:0], 1);
      b_got = 0; r_got = 0; aw_idx = 0; w_idx = 0; ar_idx = 0;
      @(posedge clk); aw_en = 1; w_en = 1; ar_en = 1;
      repeat (12) @(posedge clk);
    end
  endtask

  bit stall_alarm [0:2];
  task automatic sp19;
    int p, e0; logic [7:0] must, any, may; string who;
    begin
      if (`ASIL < 1 || NB != 1) begin $display("SPEC SP-19 N/A"); return; end
      sp_begin(); e0 = errors;
      for (int rw = 0; rw < 2; rw++) begin
        who = rw ? "write pending" : "read pending";
        wd_traffic(rw == 0);
        grant_off(`TMO - EXP_WD_QUIET_MARGIN, p);
        sp_chk(p >= `TMO - EXP_WD_QUIET_MARGIN - 1, {who, ": no request pending during the stall"});
        repeat (3) @(negedge clk);
        sp_chk(src_acc[5] == 0, {who, ": alarm for a stall below the limit"});
        for (int i = 0; i < 4; i++) grant_off(`TMO - EXP_WD_QUIET_MARGIN, p);
        repeat (3) @(negedge clk);
        sp_chk(src_acc[5] == 0, {who, ": alarm for repeated short stalls"});
        grant_off(`TMO + EXP_WD_FIRE_MARGIN, p);
        sp_chk(p >= `TMO + EXP_WD_FIRE_MARGIN - 1, {who, ": no request pending during the long stall"});
        repeat (3) @(negedge clk);
        `EXPM(WATCHDOG)
        chk_alm({who, ": long stall"}, must, any, may);
        aw_en = 0; w_en = 0; ar_en = 0; errors = e0; sfault_en = 0;
      end
      new_case(); repeat (4 * `TMO) @(posedge clk);
      sp_chk(src_acc == 0, "alarm while idle");
      // RREADY, BREADY or WVALID held longer than the limit: recorded only (unspecified)
      for (int ch = 0; ch < 3; ch++) begin
        new_case(); sfault_en = 1; e0 = errors; clear_tables();
        for (int i = 0; i < 24; i++)
          if (ch == 0) add_read((i % 8) * 16 * SW, 15, FSZ, 1, i[3:0]); else add_write(2048 + (i % 8) * 16 * SW, 0, FSZ, 1, i[3:0], 1);
        b_got = 0; r_got = 0; aw_idx = 0; w_idx = 0; ar_idx = 0;
        if (ch == 0) rdy_pct_r = 0; if (ch == 1) rdy_pct_b = 0;
        @(posedge clk); aw_en = 1; ar_en = 1; w_en = (ch != 2);
        repeat (4 * `TMO) @(posedge clk);
        stall_alarm[ch] = src_acc[5];
        aw_en = 0; w_en = 0; ar_en = 0; errors = e0; sfault_en = 0; rdy_pct_r = 100; rdy_pct_b = 100;
      end
      sp_end("SP-19", $sformatf("limit=%0d (record only, watchdog bit after 4x the limit of RREADY low=%0d BREADY low=%0d WVALID low=%0d)",
                                `TMO, stall_alarm[0], stall_alarm[1], stall_alarm[2]));
    end
  endtask

  // ---------------- SP-20 sticky monitor and reset ----------------
  task automatic sp20;
    int p, e0, ue0;
    begin
      if (`ASIL < 1 || NB != 1 || !ECC) begin $display("SPEC SP-20 N/A"); return; end
      sp_begin();
      new_case(); fill(16, 8); mem_flip2(18, 0); fk[18] = 2; fg[18] = 0; fault_en = 1; read1(18);
      sp_chk(src_acc[0] && safe_flt, "first source not set");
      sfault_en = 1; e0 = errors;
      clear_tables(); for (int i = 0; i < 8; i++) add_read(i * 16 * SW, 15, FSZ, 1, i[3:0]);
      b_got = 0; r_got = 0; ar_idx = 0; fault_en = 0;
      @(posedge clk); ar_en = 1; repeat (12) @(posedge clk);
      grant_off(`TMO + EXP_WD_FIRE_MARGIN, p);
      for (int to = 0; to < 2000 && r_got < n_rb; to++) @(posedge clk);
      ar_en = 0; sfault_en = 0; errors = e0; fault_en = 1;
      sp_chk((safe_src & 8'h21) == 8'h21, "second source did not accumulate");
      for (int k = 0; k < 10; k++) begin
        clear_tables(); for (int i = 0; i < 8; i++) add_write((100 + i * 8) * SW, 7, FSZ, 1, i[3:0], 1); run_tables("sp20 clean", 0);
      end
      repeat (1000) @(posedge clk);
      sp_chk((safe_src & 8'h21) == 8'h21 && safe_flt && !unsticky && !lag_bad, "sources not sticky");
      new_case();
      sp_chk(safe_src == EXP_SRC_AFTER_RESET && !safe_flt, "alarm not cleared by reset");
      fill(16, 16); repeat (100) @(posedge clk);
      sp_chk(src_acc == 0 && !safe_flt, "alarm after reset in clean traffic");
      sp_end("SP-20", "");
    end
  endtask

  // ---------------- SP-23 SRAM word format ----------------
  logic [SDW-1:0] full_snap [0:WORDS-1]; event ev_full;
  generate for (genvar g = 0; g < NB; g++) begin : g_full
    always @(ev_full) for (int w = g; w < WORDS; w += NB) full_snap[w] = g_sram[g].u_sram.mem[w];
  end endgenerate
  logic [SDW-1:0] full_before [0:WORDS-1];

  task automatic sp23;
    int cb_exp, w, bad;
    begin
      if (!ECC) begin $display("SPEC SP-23 N/A"); return; end
      sp_begin();
      cb_exp = (GRAN == 8) ? EXP_CB_G8 : (GRAN == 16) ? EXP_CB_G16 : (GRAN == 32) ? EXP_CB_G32 : EXP_CB_G64;
      sp_chk($bits(u_dut.o_sram_wdata) == NB * (DW + NG * cb_exp), "SRAM word width");
      new_case(); fill(0, 64);
      for (int k = 0; k < 40; k++) begin
        -> ev_full; #1; for (int i = 0; i < WORDS; i++) full_before[i] = full_snap[i];
        w = urand(0, WORDS - 1);
        clear_tables(); add_write(w * SW, 0, FSZ, 1, k[3:0], 1); run_tables("sp23", 0);
        -> ev_full; #1; bad = 0;
        for (int i = 0; i < WORDS; i++) if (i != w && full_snap[i] !== full_before[i]) bad++;
        sp_chk(bad == 0, "a write changed another word");
        sp_chk(full_snap[w][DW-1:0] === wb_data[0], "low bits are not the written data");
      end
      sp_end("SP-23", $sformatf("word_bits=%0d", DW + NG * cb_exp));
    end
  endtask

  // ---------------- SP-24 cycle counts ----------------
  longint we_t [0:511], r_t [0:511]; int we_n = 0, r_n = 0;
  always @(posedge clk) begin
    if (rst_n && (|s_we) && we_n < 512) begin we_t[we_n] = cyc; we_n++; end
    if (rst_n && rvalid && rready && r_n < 512) begin r_t[r_n] = cyc; r_n++; end
  end
  task automatic sp24;
    int bad, exp_i;
    begin
      if (ECC != 0 && BWE != 0) begin $display("SPEC SP-24 N/A"); return; end
      sp_begin();
      if (BWE == 0) begin
        new_case(); clear_tables(); wstrb_force = 1; add_write(0, 255, FSZ, 1, 4'h1, 0); wstrb_force = -1;
        we_n = 0; run_tables("sp24w", 0);
        exp_i = (RMWF != 0) ? 2 : 3; bad = 0;
        for (int i = 9; i < 250; i++) if (we_t[i] - we_t[i-1] != exp_i) bad++;
        sp_chk(we_n == 256 && bad == 0, "cycles per partial beat");
      end
      new_case(); clear_tables(); add_read(0, 255, FSZ, 1, 4'h2); r_n = 0; run_tables("sp24r", 0);
      bad = 0; for (int i = 9; i < 256; i++) if (r_t[i] - r_t[i-1] != 1) bad++;
      sp_chk(r_n == 256 && bad == 0, "read beats per cycle");
      sp_end("SP-24", $sformatf("FD=%0d", `FD));
    end
  endtask

  // ---------------- run ----------------
  task automatic spec_all;
    int only;
    begin
      if (!$value$plusargs("SP=%d", only)) only = 0;
      $display("SPEC run DW=%0d NB=%0d FD=%0d BWE=%0d RMWF=%0d ECC=%0d GRAN=%0d ASIL=%0d TMO=%0d ARQ=%0d", DW, NB, `FD, BWE, RMWF, ECC, GRAN, `ASIL, `TMO, `ARQ);
      quiet_knobs();
      if (only == 0 || only == 1) sp01_overlap();
      if (only == 0 || only == 2) sp02();
      if (only == 0 || only == 4) sp04();
      if (only == 0 || only == 5) sp05();
      if (only == 0 || only == 6) sp06();
      if (only == 0 || only == 7) sp07();
      if (only == 0 || only == 8) sp08();
      if (only == 0 || only == 9) sp09();
      if (only == 0 || only == 10) sp10();
      if (`ASIL >= 1) begin
        if (only == 0 || only == 11) sp11();
        if (only == 0 || only == 12) sp12();
        if (only == 0 || only == 13) sp13();
        if (only == 0 || only == 14) sp14();
        if (only == 0 || only == 15) sp15();
        if (only == 0 || only == 16) sp16();
        if (only == 0 || only == 17) sp17();
        if (only == 0 || only == 18) sp18();
        if (only == 0 || only == 19) sp19();
        if (only == 0 || only == 20) sp20();
      end
      if (only == 0 || only == 23) sp23();
      if (only == 0 || only == 24) sp24();
      if (`ASIL == 0) begin
        // SP-21: level 0 with long stalls, after the error injections above
        sp_begin();
        new_case(); clear_tables(); for (int i = 0; i < 16; i++) add_read(i * 16 * SW, 15, FSZ, 1, i[3:0]);
        rdy_pct_r = 0; b_got = 0; r_got = 0; ar_idx = 0;
        @(posedge clk); ar_en = 1; repeat (800) @(posedge clk);
        rdy_pct_r = 100; for (int to = 0; to < 4000 && r_got < n_rb; to++) @(posedge clk);
        ar_en = 0; sp_chk(r_got == n_rb, "traffic after a long stall");
        sp_chk(l0_alarm_cycles == 0, "level 0 alarm output was not 0");
        sp_end("SP-21", "");
      end
      wstrb_force = -1; fault_en = 0; sfault_en = 0;
    end
  endtask
