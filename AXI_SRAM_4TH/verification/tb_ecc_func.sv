`timescale 1ns / 1ps
//--------------------------------------
// Test: ECCF-1  priority: high
// Purpose: check the parity-check matrix that the constant functions of m_vlsi_ecc_func.svh build,
//   by calling them at run time. The RTL only calls them at elaboration, so nothing else executes them.
// Requirements: doc/DESIGN.md ECC section (SEC-DED, odd-weight columns, address in the code).
// Configurations: data bits per code word 8, 16, 32, 64; word-address bits 1..16.
// Software flow: N/A (pure functions, no bus).
// Expected values: computed here from the properties of a Hsiao code, not from the functions under test.
// Checks:
//   C1 f_ecc_pop equals the population count of its argument
//   C2 f_ecc_r is the smallest R with 2**(R-1) - R >= D + A
//   C3 every data / address column has an odd weight >= 3 and fits in R bits
//   C4 all columns differ from each other (and therefore from the R unit vectors, weight 1)
//   C5 columns are ordered by increasing weight, then increasing value, and no smaller candidate is skipped
//   C6 f_ecc_valid marks exactly the D data columns and the R unit vectors
//   C7 f_ecc_rowmask / f_ecc_colmask are the rows of the matrix over the data and address columns
// Replay: iverilog -g2012 -I ../rtl tb_ecc_func.sv && vvp a.out
//--------------------------------------
module tb_ecc_func;
  `include "m_vlsi_ecc_func.svh"

  int checks = 0, errors = 0;

  task automatic chk(input bit ok, input string what, input int d, input int a, input int i);
    checks++;
    if (!ok) begin
      errors++;
      if (errors <= 20) $display("ERR %s D=%0d A=%0d index=%0d", what, d, a, i);
    end
  endtask

  function automatic int ones(input int v);
    int n;
    n = 0;
    for (int k = 0; k < 32; k++) n += (v >> k) & 1;
    return n;
  endfunction

  function automatic int min_r(input int n);
    for (int r = 4; r < 16; r++) if ((1 << (r - 1)) - r >= n) return r;
    return -1;
  endfunction

  int gran [4] = '{8, 16, 32, 64};

  initial begin
    // C1
    for (int v = 0; v < 2048; v++) chk(f_ecc_pop(v) == ones(v), "C1 popcount", 0, 0, v);
    for (int k = 0; k < 200; k++) begin
      int v;
      v = $urandom;
      chk(f_ecc_pop(v) == ones(v), "C1 popcount random", 0, 0, k);
    end

    foreach (gran[g]) begin
      for (int a = 1; a <= 16; a++) begin
        int d, n, r, prev_w, prev_v, next_v, seen_cnt;
        bit [1023:0] used;
        logic [2047:0] h;
        logic [1023:0] valid, exp_valid;
        d = gran[g];
        n = d + a;
        // C2
        r = f_ecc_r(n);
        chk(r == min_r(n), "C2 check-bit count", d, a, r);
        h = f_ecc_hall(r, n);
        used = '0;
        prev_w = 3;
        prev_v = 0;
        for (int i = 0; i < n; i++) begin
          int col, w;
          col = h[16*i +: 16];
          w = ones(col);
          chk((w % 2) == 1 && w >= 3 && col < (1 << r), "C3 column weight", d, a, i);
          chk(used[col] === 1'b0, "C4 distinct column", d, a, i);
          used[col] = 1;
          // C5: the next candidate after (prev_w, prev_v)
          next_v = -1;
          for (int cw = prev_w; cw <= r && next_v < 0; cw += 2)
            for (int v = (cw == prev_w) ? prev_v + 1 : 1; v < (1 << r); v++)
              if (ones(v) == cw) begin next_v = v; break; end
          chk(col == next_v, "C5 column order", d, a, i);
          prev_w = w;
          prev_v = col;
        end
        // C6 (the table has 1024 entries: syndromes of up to 10 check bits)
        if (r <= 10) begin
          valid = f_ecc_valid(h, r, d);
          exp_valid = '0;
          for (int i = 0; i < d; i++) exp_valid[h[16*i +: 10]] = 1'b1;
          for (int j = 0; j < r; j++) exp_valid[1 << j] = 1'b1;
          seen_cnt = 0;
          for (int s = 0; s < 1024; s++) seen_cnt += valid[s];
          chk(valid == exp_valid, "C6 valid set", d, a, 0);
          chk(seen_cnt == d + r, "C6 valid size", d, a, seen_cnt);
        end
        // C7
        for (int j = 0; j < r; j++) begin
          logic [127:0] rm, cm;
          rm = f_ecc_rowmask(h, j, d);
          cm = f_ecc_colmask(h, j, d, a);
          for (int i = 0; i < 128; i++) begin
            if (i < d) chk(rm[i] == h[16*i + j], "C7 rowmask bit", d, a, i);
            else       chk(rm[i] == 1'b0, "C7 rowmask upper", d, a, i);
            if (i < a) chk(cm[i] == h[16*(d + i) + j], "C7 colmask bit", d, a, i);
            else       chk(cm[i] == 1'b0, "C7 colmask upper", d, a, i);
          end
        end
      end
    end
    $display("TB %s ecc_func checks=%0d errors=%0d", (errors == 0) ? "PASS" : "FAIL", checks, errors);
    $finish;
  end
endmodule
