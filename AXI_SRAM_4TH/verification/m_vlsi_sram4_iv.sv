`timescale 1ns/1ps
// Behavioural single-port SRAM macro for AXI_SRAM_4TH (Icarus). Word = {check bits of groups NG-1..0, data}.
//  PARA_MGW = 1        : no write strobe, a write replaces the whole word
//  PARA_MGW = STRB_WD  : one strobe per byte (no ECC)
//  PARA_MGW = NG       : one strobe per ECC code word (data bits of the group + its check bits)
// Reset initialises every word to a valid code word of data 0 (ECC), as an SRAM init sweep would.
// Fault hooks (testbench): flip_bit(word, bit); addr_xor makes a read return the word of another address.
module m_vlsi_sram4 #(
  parameter PARA_DATA_WD = 32, parameter PARA_ADDR_WD = 32, parameter PARA_SRAM_BYTES = 4096,
  parameter PARA_SDW = 32, parameter PARA_MGW = 4, parameter PARA_ECC_EN = 0,
  parameter PARA_GRAN = 32, parameter PARA_NG = 1, parameter PARA_CB = 0, parameter PARA_IDX_WD = 10,
  localparam STRB_WD = PARA_DATA_WD/8, localparam WORDS = PARA_SRAM_BYTES/STRB_WD
) (
  input  logic i_clk, input logic i_rst_n,
  input  logic [PARA_ADDR_WD-1:0] i_addr, input logic [PARA_SDW-1:0] i_wdata,
  input  logic [PARA_MGW-1:0] i_wstrb, output logic [PARA_SDW-1:0] o_rdata,
  input  logic i_we, input logic i_oe
);
`include "m_vlsi_ecc_func.svh"
  localparam N = PARA_GRAN + PARA_IDX_WD;
  localparam LPARA_CBS = (PARA_CB > 0) ? PARA_CB : 1;   // select width stays legal when ECC is off
  localparam [2047:0] H = (PARA_ECC_EN != 0) ? f_ecc_hall(PARA_CB, N) : 2048'd0;

  logic [PARA_SDW-1:0] mem [0:WORDS-1];
  logic [PARA_ADDR_WD-1:0] addr_xor = 0;       // fault: read address error
  integer widx_w, widx_r;
  logic [PARA_SDW-1:0] cur, nxt, rd;
  always @* begin
    widx_w = (i_addr / STRB_WD) % WORDS;
    widx_r = ((i_addr ^ addr_xor) / STRB_WD) % WORDS;
  end

  // check bits of a zero data word at word index w
  function automatic [PARA_SDW-1:0] zero_word(input integer w);
    logic [PARA_SDW-1:0] r; logic [PARA_CB-1:0] c;
    begin
      r = '0;
      if (PARA_ECC_EN != 0) begin
        for (int g = 0; g < PARA_NG; g++) begin
          c = '0;
          for (int i = 0; i < PARA_IDX_WD; i++)
            if ((w >> i) & 1) c = c ^ H[16*(PARA_GRAN + i) +: LPARA_CBS];
          r[PARA_DATA_WD + g*PARA_CB +: LPARA_CBS] = c;
        end
      end
      zero_word = r;
    end
  endfunction

  // strobe group -> mask of the bits it covers
  function automatic [PARA_SDW-1:0] gmask(input integer g);
    logic [PARA_SDW-1:0] m;
    begin
      m = '0;
      if (PARA_MGW == 1) m = '1;
      else if (PARA_ECC_EN != 0) begin
        m[g*PARA_GRAN +: PARA_GRAN] = '1;
        m[PARA_DATA_WD + g*PARA_CB +: LPARA_CBS] = '1;
      end else m[g*8 +: 8] = 8'hFF;
      gmask = m;
    end
  endfunction

  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      for (int i = 0; i < WORDS; i++) mem[i] <= zero_word(i);
      o_rdata <= '0;
    end else begin
      cur = mem[widx_w]; nxt = cur;
      if (i_we) for (int g = 0; g < PARA_MGW; g++) if (i_wstrb[g]) nxt = (nxt & ~gmask(g)) | (i_wdata & gmask(g));
      if (i_we) mem[widx_w] <= nxt;
      rd = mem[widx_r];
      if (i_oe) o_rdata <= (i_we && widx_r == widx_w) ? nxt : rd; else o_rdata <= '0;
    end
  end
endmodule
