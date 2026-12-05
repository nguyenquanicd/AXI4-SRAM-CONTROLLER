`timescale 1ns/1ps
// Icarus-compatible behavioural equivalent of sim/vcs/env/m_vlsi_sram_sp.sv (same ports, same semantics):
// sync write with per-byte strobe, sync read, write-first on same-cycle R/W, rdata=0 when !oe, reset clears.
module m_vlsi_sram_sp #(
  parameter PARA_DATA_WD = 32, parameter PARA_ADDR_WD = 32, parameter PARA_SRAM_DEPTH = 1024,
  localparam PARA_STRB_WD = PARA_DATA_WD/8, localparam PARA_WORD_DEPTH = PARA_SRAM_DEPTH/PARA_STRB_WD
) (
  input  logic i_clk, input logic i_rst_n,
  input  logic [PARA_ADDR_WD-1:0] i_addr, input logic [PARA_DATA_WD-1:0] i_wdata,
  input  logic [PARA_STRB_WD-1:0] i_wstrb, output logic [PARA_DATA_WD-1:0] o_rdata,
  input  logic i_we, input  logic i_oe
);
  logic [PARA_DATA_WD-1:0] mem [0:PARA_WORD_DEPTH-1];
  integer addr_idx;
  logic [PARA_DATA_WD-1:0] cur, nxt;
  always @* addr_idx = (i_addr / PARA_STRB_WD) % PARA_WORD_DEPTH;
  always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
      for (int i = 0; i < PARA_WORD_DEPTH; i++) mem[i] <= '0;
      o_rdata <= '0;
    end else begin
      cur = mem[addr_idx]; nxt = cur;
      if (i_we) for (int b = 0; b < PARA_STRB_WD; b++) if (i_wstrb[b]) nxt[b*8 +: 8] = i_wdata[b*8 +: 8];
      if (i_we) mem[addr_idx] <= nxt;
      if (i_oe) o_rdata <= i_we ? nxt : cur; else o_rdata <= '0;
    end
  end
endmodule
