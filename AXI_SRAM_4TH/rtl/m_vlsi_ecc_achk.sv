`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_ecc_achk
//Function: Contribution of the word address to the check bits of m_vlsi_ecc_enc /
//          m_vlsi_ecc_dec ("address in ECC"). It is the same for every code word of a
//          SRAM word, so it is computed once; the read side registers it at issue time,
//          which keeps the address XOR tree out of the read-return decode path.
//--------------------------------------

module m_vlsi_ecc_achk #(
    // data bits of one code word (selects the columns of the address bits in H)
    parameter PARA_DATA_WD = 32,
    parameter PARA_ADDR_WD = 10,
    parameter PARA_CHK_WD  = 7
) (
    input  logic [PARA_ADDR_WD-1:0] i_addr,
    output logic [PARA_CHK_WD-1:0]  o_achk
);

`include "m_vlsi_ecc_func.svh"

  localparam LPARA_N = PARA_DATA_WD + PARA_ADDR_WD;
  localparam logic [2047:0] LPARA_H = f_ecc_hall(PARA_CHK_WD, LPARA_N);

  // one reduction XOR over a constant mask per check bit (balanced tree)
  always_comb begin : p_com_achk
    for (int j = 0; j < PARA_CHK_WD; j++) begin
      o_achk[j] = ^(i_addr & PARA_ADDR_WD'(f_ecc_colmask(LPARA_H, j, PARA_DATA_WD, PARA_ADDR_WD)));
    end
  end

endmodule : m_vlsi_ecc_achk
