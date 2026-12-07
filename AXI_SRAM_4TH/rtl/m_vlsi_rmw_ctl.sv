`timescale 1ns / 1ps
//--------------------------------------
//Project: AXI4 SRAM Controller
//Module: m_vlsi_rmw_ctl
//Function: Phase control of one read-modify-write (RMW) of a partial write beat.
//
// A partial write beat (a write strobe that the SRAM macro cannot apply by itself,
// see PARA_SRAM_BYTE_WE / PARA_ECC_GRAN in m_vlsi_axi4_sram) is done in 2 or 3 steps.
// The AW head beat and the W FIFO head entry stay in place during the whole
// sequence, so no address or data holding register is needed:
//   c0  rmw_start : the SRAM word is read (head address)
//   c1  ph_rd     : the old word returns; PARA_RMW_FAST = 1 writes the merged word
//                   in this cycle (merge through, ECC off only, 2-cycle RMW);
//   c2  ph_wr     : PARA_RMW_FAST = 0 writes the merged word that was registered
//                   at the end of c1 (3-cycle RMW, short timing paths, needed for ECC).
// The write phase has priority over every other access to the same bank, and the
// write channel does not start a new beat while busy.
// Both phase flags are control state (reset, one-hot); the sequence is the only
// user, so no illegal state exists except ph_rd & ph_wr (checked by m_vlsi_safe_mon).
// A single upset of one flag does not make that illegal state (it starts a false write or drops one), so
// with PARA_SAFE (safety level >= 1) both flags have complementary copies behind explicit INV cells.
//--------------------------------------

module m_vlsi_rmw_ctl #(
    parameter PARA_RMW_FAST = 0,
    // 1: complementary copies of the phase flags (safety level >= 1)
    parameter PARA_SAFE     = 0
) (
    input  logic i_clk,
    input  logic i_rst_n,
    input  logic i_rmw_start,
    output logic o_ph_rd,
    output logic o_ph_wr,
    output logic o_wr_now,
    output logic o_busy,
    output logic o_perr     // illegal phase state, or (PARA_SAFE) a phase flag differs from its copy
);

  always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_phase
    if (!i_rst_n) begin
      o_ph_rd <= 1'b0;
      o_ph_wr <= 1'b0;
    end else begin
      o_ph_rd <= i_rmw_start;
      o_ph_wr <= (PARA_RMW_FAST == 0) & o_ph_rd;
    end
  end

  assign o_wr_now = (PARA_RMW_FAST != 0) ? o_ph_rd : o_ph_wr;
  assign o_busy   = o_ph_rd | o_ph_wr;
  generate
    if (PARA_SAFE != 0) begin : g_safe
      logic w_ph_wr_nx;
      logic w_ph_rd_nx_n;
      logic w_ph_wr_nx_n;
      logic reg_ph_rdn;
      logic reg_ph_wrn;
      assign w_ph_wr_nx = (PARA_RMW_FAST == 0) & o_ph_rd;
      (* keep_hierarchy = "yes", dont_touch = "true" *)
      VLSIT_CELL_INV u_inv_rd (.I(i_rmw_start), .ZN(w_ph_rd_nx_n));
      (* keep_hierarchy = "yes", dont_touch = "true" *)
      VLSIT_CELL_INV u_inv_wr (.I(w_ph_wr_nx), .ZN(w_ph_wr_nx_n));
      always_ff @(posedge i_clk or negedge i_rst_n) begin : p_ff_phase_n
        if (!i_rst_n) begin
          reg_ph_rdn <= 1'b1;
          reg_ph_wrn <= 1'b1;
        end else begin
          reg_ph_rdn <= w_ph_rd_nx_n;
          reg_ph_wrn <= w_ph_wr_nx_n;
        end
      end
      assign o_perr = (o_ph_rd & o_ph_wr) | ~(o_ph_rd ^ reg_ph_rdn) | ~(o_ph_wr ^ reg_ph_wrn);
    end else begin : g_nosafe
      assign o_perr = o_ph_rd & o_ph_wr;
    end
  endgenerate

endmodule : m_vlsi_rmw_ctl
