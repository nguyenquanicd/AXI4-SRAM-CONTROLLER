# AXI_SRAM_4TH — AXI4 to SRAM bridge with RMW, ECC and ASIL-style safety options

Derived from [`AXI_SRAM_3RD`](../AXI_SRAM_3RD/REVIEW.md), which stays untouched as the verified
baseline. With the default parameters (`PARA_SRAM_BYTE_WE=1`, `PARA_ECC_EN=0`,
`PARA_SAFETY_LEVEL=0`) the AXI and SRAM behaviour is that of 3RD; the only port change is four
added alarm outputs (`o_safe_flt`, `o_safe_src`, `o_safe_ce`, `o_safe_ue`).

## What it adds

| Feature | Parameter | Notes |
|---|---|---|
| Read-modify-write for SRAM macros without write strobe | `PARA_SRAM_BYTE_WE=0` | 3 cycles per partial beat (registered merge); `PARA_RMW_FAST=1` gives 2 cycles per partial beat (the minimum for a single-port macro), ECC must be off |
| SEC-DED ECC with the word address in the code | `PARA_ECC_EN`, `PARA_ECC_GRAN` (8..64) | Hsiao code, per code word of `GRAN` data bits; uncorrectable error answered with SLVERR; RMW skips write-back over an uncorrectable word |
| Safety mechanisms | `PARA_SAFETY_LEVEL` = 0 (QM), 1 (ASIL-B style), 2 (ASIL-D style) | levels 1/2 need ECC, `GRAN ≤ 32` and `PARA_DATA_WD ≤ 32` (enforced by `initial $error`) |
| Logic depth | — | no path above 18 levels in the yosys proxy (flat flow 14–18; kept-hierarchy 16–17 for the ASIL configurations); not an STA result |

Mechanisms by level (details: [doc/DESIGN.md](doc/DESIGN.md) section 6): level 1 = ECC, FIFO entry
parity, head-state parity, FIFO pointer parity and flag check, complement copies of the burst UE
accumulator and the `hvalid`/`err` flags (explicit `VLSIT_CELL_INV` cells, the back-end must keep
them), RMW phase check, read-credit invariant, arbitration watchdog. Level 2 adds per-byte parity,
lockstep shadows of the control chain, shadow FIFO pointers and a duplicated ECC encoder/decoder.

## Measured results (final RTL)

| Item | Result |
|---|---|
| Regression (`run_regress4.sh`, 22 configurations) | 22/22 PASS |
| Mutation test (`run_mutants4.sh`) | 14/14 mutants killed |
| ECC unit test (`tb_ecc.sv`) | 188 600 checks, 0 errors |
| Fault injection, 288 single-bit upsets per level, dangerous ones detected | level 0: 3/155 (1.9 %); level 1: 155/155; level 2: 155/155 and 148/148 (`GRAN=8`) |
| Latency / throughput | write 3, read 5 cycles, partial write 5 (FAST 4); streams ≈ 1 beat/cycle, partial-write stream 0.333 (FAST 0.5); ECC and safety levels add no cycles |

The ASIL labels describe the mechanisms and a measured injection ratio. They are **not** an
ISO 26262 certification: no FMEDA on failure rates, no detection-latency (FTTI) analysis, no
real-library STA, single-point single-bit faults only.

## Layout

| Path | Content |
|---|---|
| `rtl/` | 13 SystemVerilog files, 1 header (`m_vlsi_ecc_func.svh`), `filelist.f` (top: `m_vlsi_axi4_sram`) |
| `verification/` | testbench (`tb_axi_sram4.sv`, modes `rand`/`perf`/`fault`/`sfault`), SRAM model, scripts, `results/` |
| `doc/DESIGN.md` | design description: parameters, RMW, ECC, safety, timing, verification, limits |
| `doc/BUG_FIX_REPORT.md` | every defect found and fixed (F1–F18) and what was not fixed |

## Quick start

Tools used: Icarus Verilog (`iverilog`, `vvp`), Verilator (lint), yosys with the slang plugin.

```sh
cd verification
./run4.sh t1 rand 10 7 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2   # one run
./run_regress4.sh                                           # full regression -> results/regress.txt
./run_mutants4.sh                                           # mutation test   -> results/mutants.txt
```

## Known limits

* 64-bit data is not available at safety levels 1 and 2 (depth budget could not be confirmed); at level 0 it is synthesised but was not simulated at system level (the testbench is 32-bit).
* The sticky alarm `o_safe_flt` has no clear input (reset only).
* Not run: commercial simulators, UVM/VIP, gate-level simulation, STA, formal equivalence against 3RD.
