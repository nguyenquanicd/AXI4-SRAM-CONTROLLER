`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_ecc_enc
//Function: Hsiao SEC-DED check-bit generator. The word address is folded into
//          the check bits ("address in ECC") and is not stored.
//          Pure combinational: one XOR tree per check bit.
//--------------------------------------

module m_vlsi_ecc_enc #(
    parameter PARA_DATA_WD = 32,
    parameter PARA_ADDR_WD = 10,
    // Must equal f_ecc_r(PARA_DATA_WD + PARA_ADDR_WD); the parent computes it
    parameter PARA_CHK_WD  = 7
) (
    input  logic [PARA_DATA_WD-1:0] i_data,
    input  logic [PARA_CHK_WD-1:0]  i_achk,    // address contribution (m_vlsi_ecc_achk)
    output logic [PARA_CHK_WD-1:0]  o_chk
);

`include "m_vlsi_ecc_func.svh"

  localparam LPARA_N = PARA_DATA_WD + PARA_ADDR_WD;
  localparam logic [2047:0] LPARA_H = f_ecc_hall(PARA_CHK_WD, LPARA_N);

  generate
    if (f_ecc_r(LPARA_N) != PARA_CHK_WD) begin : g_bad_chk
      initial $error("m_vlsi_ecc_enc: PARA_CHK_WD must be %0d", f_ecc_r(LPARA_N));
    end
  endgenerate

  // one reduction XOR over a constant mask per check bit (balanced tree)
  always_comb begin : p_com_chk
    for (int j = 0; j < PARA_CHK_WD; j++) begin
      o_chk[j] = i_achk[j] ^ (^(i_data & PARA_DATA_WD'(f_ecc_rowmask(LPARA_H, j, PARA_DATA_WD))));
    end
  end

endmodule : m_vlsi_ecc_enc
