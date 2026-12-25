# AXI4 SRAM Controller

Four versions of an AXI4 to SRAM bridge IP. Each folder is self-contained.

| Version | Folder | What it is |
|---|---|---|
| 1st | [`AXI_SRAM_1ST`](AXI_SRAM_1ST/README.md) | Original controller: AXI4 burst (INCR/WRAP/FIXED), FIFO-buffered channels, no byte strobe |
| 2nd | [`AXI_SRAM_2ND`](AXI_SRAM_2ND/README.md) | Upgrade: narrow transfers, `WSTRB`, SLVERR on illegal bursts, optional multi-bank |
| 3rd | [`AXI_SRAM_3RD`](AXI_SRAM_3RD/REVIEW.md) | Review of the 2nd and a port-compatible rewrite: about 43 % less area, about 1 beat/cycle throughput, verified by the scripts in `verification/` |
| 4th | [`AXI_SRAM_4TH`](AXI_SRAM_4TH/README.md) | 3rd plus read-modify-write for strobe-less SRAM macros, SEC-DED ECC with address, and ASIL-B/D style safety options; spec in [`doc/DESIGN.md`](AXI_SRAM_4TH/doc/DESIGN.md), fixes in [`doc/BUG_FIX_REPORT.md`](AXI_SRAM_4TH/doc/BUG_FIX_REPORT.md) |

Status of the 3rd and 4th versions: simulated with Verilator and Icarus Verilog, measured with yosys
(estimates, not signoff). The 4th version's ASIL labels describe mechanisms and a measured
fault-injection result, not an ISO 26262 certification. Its first published fault-injection figures
were false and were replaced on 2026-12-07 (see `AXI_SRAM_4TH/sim/INTEGRITY_HOLD.md`).
