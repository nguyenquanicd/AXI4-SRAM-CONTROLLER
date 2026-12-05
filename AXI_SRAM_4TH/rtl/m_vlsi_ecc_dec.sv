`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_ecc_dec
//Function: Hsiao SEC-DED decoder / corrector with address-in-ECC.
//  o_data : data with a single-bit data error corrected
//  o_sbe  : a single-bit error was found and corrected (data bit or check bit)
//  o_ue   : uncorrectable (double or multi-bit error, or an address error)
//  o_aerr : subset of o_ue, the syndrome is that of a wrong word address
// Pure combinational: syndrome XOR trees, column compare, one XOR per data bit.
//--------------------------------------

module m_vlsi_ecc_dec #(
    parameter PARA_DATA_WD = 32,
    parameter PARA_ADDR_WD = 10,
    parameter PARA_CHK_WD  = 7
) (
    input  logic [PARA_DATA_WD-1:0] i_data,
    input  logic [PARA_CHK_WD-1:0]  i_chk,
    input  logic [PARA_CHK_WD-1:0]  i_achk,    // address contribution (m_vlsi_ecc_achk)
    output logic [PARA_DATA_WD-1:0] o_data,
    output logic                    o_sbe,
    output logic                    o_ue,
    output logic                    o_aerr
);

`include "m_vlsi_ecc_func.svh"

  localparam LPARA_N = PARA_DATA_WD + PARA_ADDR_WD;
  localparam logic [2047:0] LPARA_H = f_ecc_hall(PARA_CHK_WD, LPARA_N);
  localparam logic [1023:0] LPARA_VALID = f_ecc_valid(LPARA_H, PARA_CHK_WD, PARA_DATA_WD);

  generate
    if (f_ecc_r(LPARA_N) != PARA_CHK_WD) begin : g_bad_chk
      initial $error("m_vlsi_ecc_dec: PARA_CHK_WD must be %0d", f_ecc_r(LPARA_N));
    end
  endgenerate

  logic [PARA_CHK_WD-1:0] w_syn;
  logic [PARA_DATA_WD-1:0] w_hit_d;
  logic [PARA_ADDR_WD-1:0] w_hit_a;
  logic                   w_sbe;

  // Syndrome = stored check bits xor check bits recomputed from the read data
  // Each syndrome bit is one reduction XOR over a constant mask: synthesis builds a balanced tree (a serial
  // chain of ^ is not rebalanced by the logic optimiser).
  always_comb begin : p_com_syn
    for (int j = 0; j < PARA_CHK_WD; j++) begin
      w_syn[j] = i_chk[j] ^ i_achk[j] ^ (^(i_data & PARA_DATA_WD'(f_ecc_rowmask(LPARA_H, j, PARA_DATA_WD))));
    end
  end

  always_comb begin : p_com_hit
    w_hit_d = '0;
    w_hit_a = '0;
    for (int i = 0; i < PARA_DATA_WD; i++) begin
      w_hit_d[i] = (w_syn == PARA_CHK_WD'(LPARA_H[16*i +: 16]));
    end
    for (int i = 0; i < PARA_ADDR_WD; i++) begin
      w_hit_a[i] = (w_syn == PARA_CHK_WD'(LPARA_H[16*(PARA_DATA_WD + i) +: 16]));
    end
  end

  // class of the syndrome: constant truth table indexed by the syndrome (a mux tree with constant leaves,
  // one level per syndrome bit)
  // uncorrectable = non-zero syndrome that is not a single-bit class: also a constant table (parallel to w_sbe)
  localparam logic [1023:0] LPARA_UETAB = ~LPARA_VALID & ~1024'd1;
  assign w_sbe = LPARA_VALID[10'(w_syn)];


  assign o_data = i_data ^ w_hit_d;
  assign o_sbe  = w_sbe;
  assign o_aerr = |w_hit_a;
  assign o_ue   = LPARA_UETAB[10'(w_syn)];

endmodule : m_vlsi_ecc_dec
