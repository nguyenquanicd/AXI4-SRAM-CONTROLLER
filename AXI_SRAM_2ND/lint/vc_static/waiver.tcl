# Lint Waiver for m_vlsi_arbiter_can
# Waive W240 (Input declared but not read) for i_clk and i_rstn
# These ports are kept for interface consistency with multi-master arbiters

waive_lint -add "W240 for WLAST, WLAST is not used in this IP" -tag W240 -filter {Module == m_vlsi_axi4_sram}
