`timescale 1ns/1ps
// Unit test of m_vlsi_ecc_achk / m_vlsi_ecc_enc / m_vlsi_ecc_dec (address-in-ECC Hsiao SEC-DED):
//   - clean words and addresses: no flag, data unchanged
//   - every single-bit error of the data and check bits: corrected, o_sbe = 1, o_ue = 0
//   - every double-bit error of data+check bits: o_ue = 1, o_sbe = 0 (guaranteed by the odd-weight columns)
//   - every single-bit address error: o_ue = 1 and o_aerr = 1 (a wrong word was read)
//   - random triple errors: census only (not guaranteed), reported
module tb_ecc;
  int errors = 0, checks = 0;
  localparam int NC = 6;
  localparam int DD [NC] = '{8, 16, 32, 64, 8, 32};
  localparam int AA [NC] = '{10, 10, 10, 10, 6, 12};

  function automatic int rbits(input int n);      // same selection as LPARA_CB of the top level
    if (n <= 4) return 4; else if (n <= 11) return 5; else if (n <= 26) return 6;
    else if (n <= 57) return 7; else if (n <= 120) return 8; else return 9;
  endfunction

  generate for (genvar c = 0; c < NC; c++) begin : g_case
    localparam int D = DD[c], A = AA[c], R = rbits(D + A);
    logic [D-1:0] data, rdata, cdata; logic [R-1:0] chk, rchk, wach, rach; logic [A-1:0] waddr, raddr;
    logic sbe, ue, aerr;
    m_vlsi_ecc_achk #(.PARA_DATA_WD(D), .PARA_ADDR_WD(A), .PARA_CHK_WD(R)) u_wa (.i_addr(waddr), .o_achk(wach));
    m_vlsi_ecc_achk #(.PARA_DATA_WD(D), .PARA_ADDR_WD(A), .PARA_CHK_WD(R)) u_ra (.i_addr(raddr), .o_achk(rach));
    m_vlsi_ecc_enc  #(.PARA_DATA_WD(D), .PARA_ADDR_WD(A), .PARA_CHK_WD(R)) u_enc (.i_data(data), .i_achk(wach), .o_chk(chk));
    m_vlsi_ecc_dec  #(.PARA_DATA_WD(D), .PARA_ADDR_WD(A), .PARA_CHK_WD(R)) u_dec (.i_data(rdata), .i_chk(rchk), .i_achk(rach),
                                                                                .o_data(cdata), .o_sbe(sbe), .o_ue(ue), .o_aerr(aerr));
    int tri_ue, tri_mis, tri_n;
    initial begin
      logic [D+R-1:0] w;
      #1;
      for (int t = 0; t < 40; t++) begin
        data = {$urandom, $urandom}; waddr = $urandom; raddr = waddr; #1;
        w = {chk, data};
        // clean
        rdata = w[D-1:0]; rchk = w[D+:R]; #1; checks++;
        if (sbe || ue || aerr || cdata !== data) begin errors++; $display("ECC D=%0d clean word flagged", D); end
        // single-bit errors in data and check bits
        for (int i = 0; i < D + R; i++) begin
          logic [D+R-1:0] x; x = w ^ (1 << i); rdata = x[D-1:0]; rchk = x[D+:R]; #1; checks++;
          if (!sbe || ue || cdata !== data) begin errors++; $display("ECC D=%0d single bit %0d: sbe=%b ue=%b data_ok=%b", D, i, sbe, ue, cdata === data); end
        end
        // double-bit errors
        for (int i = 0; i < D + R; i++) for (int j = i + 1; j < D + R; j++) begin
          logic [D+R-1:0] x; x = w ^ (1 << i) ^ (1 << j); rdata = x[D-1:0]; rchk = x[D+:R]; #1; checks++;
          if (sbe || !ue) begin errors++; $display("ECC D=%0d double bits %0d,%0d: sbe=%b ue=%b", D, i, j, sbe, ue); end
        end
        // single-bit address errors
        rdata = w[D-1:0]; rchk = w[D+:R];
        for (int i = 0; i < A; i++) begin
          raddr = waddr ^ (1 << i); #1; checks++;
          if (sbe || !ue || !aerr) begin errors++; $display("ECC D=%0d address bit %0d: sbe=%b ue=%b aerr=%b", D, i, sbe, ue, aerr); end
        end
        raddr = waddr;
      end
      // triple-error census (information only)
      tri_ue = 0; tri_mis = 0; tri_n = 0;
      for (int t = 0; t < 4000; t++) begin
        int a, b, e;
        data = {$urandom, $urandom}; waddr = $urandom; raddr = waddr; #1; w = {chk, data};
        a = $urandom % (D + R); b = $urandom % (D + R); e = $urandom % (D + R);
        if (a != b && a != e && b != e) begin
          logic [D+R-1:0] x; x = w ^ (1 << a) ^ (1 << b) ^ (1 << e); rdata = x[D-1:0]; rchk = x[D+:R]; #1;
          tri_n++; if (ue) tri_ue++; else if (cdata !== data) tri_mis++;
        end
      end
      $display("ECC D=%0d A=%0d R=%0d : triple errors n=%0d flagged=%0.1f%% silent-miscorrect=%0d", D, A, R, tri_n, 100.0*tri_ue/tri_n, tri_mis);
    end
  end endgenerate

  initial begin #2000000000; $display("ECC TB: end of test, checks=%0d errors=%0d", checks, errors); $display("TB %s ecc", (errors == 0) ? "PASS" : "FAIL"); $finish; end
endmodule
