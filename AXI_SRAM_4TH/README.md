# AXI_SRAM_4TH — AXI4 to SRAM bridge with RMW, ECC and ASIL-style safety options

Derived from [`AXI_SRAM_3RD`](../AXI_SRAM_3RD/REVIEW.md), the baseline. With the default parameters (`PARA_SRAM_BYTE_WE=1`, `PARA_ECC_EN=0`,
`PARA_SAFETY_LEVEL=0`) the AXI and SRAM behaviour is that of 3RD; the only port change is four
added alarm outputs (`o_safe_flt`, `o_safe_src`, `o_safe_ce`, `o_safe_ue`).

## What it adds

| Feature | Parameter | Notes |
|---|---|---|
| Read-modify-write for SRAM macros without write strobe | `PARA_SRAM_BYTE_WE=0` | 3 cycles per partial beat (registered merge); `PARA_RMW_FAST=1` gives 2 cycles per partial beat (the minimum for a single-port macro), ECC must be off |
| SEC-DED ECC with the word address in the code | `PARA_ECC_EN`, `PARA_ECC_GRAN` (8..64) | Hsiao code, per code word of `GRAN` data bits; uncorrectable error answered with SLVERR; RMW skips write-back over an uncorrectable word |
| Safety mechanisms | `PARA_SAFETY_LEVEL` = 0 (QM), 1 (ASIL-B style), 2 (ASIL-D style) | levels 1/2 need ECC, `GRAN ≤ 32` and `PARA_DATA_WD ≤ 32` (enforced by `initial $error`) |
| Logic depth | — | yosys proxy, budget 18 levels: 14–18 in all measured configurations **except the 2-bank safety ones, 19 in the flat flow** (17 kept-hierarchy); not an STA result |

Mechanisms by level (details: [doc/DESIGN.md](doc/DESIGN.md) section 6): level 1 = ECC, FIFO entry
parity, head-state parity, FIFO pointer parity and flag check, complement copies of the burst UE
accumulator and the `hvalid`/`err` flags (explicit `VLSIT_CELL_INV` cells, the back-end must keep
them), RMW phase check, return-path state check, read-credit invariant, arbitration watchdog. Level 2 adds per-byte parity,
lockstep shadows of the control chain, shadow FIFO pointers and a duplicated ECC encoder/decoder.

## Measured results (final RTL)

All verification information is in one file: [sim/docs/verification_report.md](sim/docs/verification_report.md). The table below is an extract.

> **Correction (2026-12-07):** the earlier figures "level 1: 155/155, level 2: 155/155 and 148/148 detected" were **false** (testbench defects hid failures; five registers had no check). They are replaced below. See [sim/INTEGRITY_HOLD.md](sim/INTEGRITY_HOLD.md). The new figures have not been reviewed by an engineer.

| Item | Result |
|---|---|
| Specification-derived campaign (`run_spec.sh`, Verilator; 24 obligations written from the behaviour specification only) | **24 PASS** with two independently written sets of expected values (SP-13 and SP-17 failed before fix F28; stimulus narrower than the plan in places; no engineer review) |
| Regression (`run_regress4.sh`, Icarus) | 39/39 PASS, plus identical handshake trace without ECC and at levels 0/1/2 |
| Mutation test (`run_mutants4.sh`) | 21/21 mutants killed, 4/4 control runs pass |
| ECC unit tests (`tb_ecc.sv`, `tb_ecc_func.sv`) | 188 600 and 121 192 checks, 0 errors |
| Code coverage (`run_cov4.sh`, Verilator, without fault / force runs) | line 99.0 %, branch 98.2 %, toggle 95.7 %; after F29-F35 (Verilator 5.055, branches counted as lines): line 98.5 %, toggle 95.7 %; after F36: line 98.5 %, toggle 95.9 % |
| Fault injection, single-bit upsets at 47 sites, dangerous ones detected | level 0: 18/1138 (1.6 %); level 1: 3367/3367; level 2: 3347/3347 (three configurations each); after F36, 49 sites, level 2: 3360/3360 |
| Random power-up (6 configurations) | PASS, no false alarm |
| Latency / throughput | write 3, read 5 cycles, partial write 5 (FAST 4); streams ≈ 1 beat/cycle, partial-write stream 0.333 (FAST 0.5); ECC and safety levels add no cycles |

The ASIL labels describe the mechanisms and a measured injection ratio over a hand-picked list of
state sites. They are **not** an ISO 26262 certification: no FMEDA on failure rates, no
detection-latency (FTTI) analysis, no real-library STA, single-point single-bit faults only.

## Layout

| Path | Content |
|---|---|
| `rtl/` | 13 SystemVerilog files, 1 header (`m_vlsi_ecc_func.svh`), `filelist.f` (top: `m_vlsi_axi4_sram`) |
| `verification/` | testbench (`tb_axi_sram4.sv`, modes `rand`/`perf`/`fault`/`safety`/`sfault`/`rstphase`/`spec`), SRAM model, scripts, `results/` |
| `doc/DESIGN.md` | design description: parameters, RMW, ECC, safety, timing, verification, limits |
| `doc/BUG_FIX_REPORT.md` | every defect found and fixed (F1–F36) and what was not fixed |
| `sim/` | verification report ([sim/docs/verification_report.md](sim/docs/verification_report.md)), plan, integrity hold, evidence |

## Quick start

Tools used: Icarus Verilog (`iverilog`, `vvp`), Verilator (coverage, fault campaigns, lint), yosys with the slang plugin.

```sh
cd verification
./run4.sh t1 rand 10 7 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2   # one run
./run_spec.sh                                               # specification-derived campaign -> results/spec/
./run_regress4.sh                                           # full regression -> results/regress.txt
./run_regress4_vl.sh                                        # same runs with Verilator -> results/vl/regress.txt
./run_mutants4.sh                                           # mutation test   -> results/mutants.txt
./run_cov4.sh                                               # coverage + fault campaigns -> results/cov/
```

## Known limits

* 64-bit data is not available at safety levels 1 and 2 (depth budget could not be confirmed); at level 0 it is simulated by the specification campaign only (`-DDWID=64`).
* The sticky alarm `o_safe_flt` has no clear input (reset only).
* 2-bank safety configurations: 19 logic levels in the flat depth proxy (budget 18), to be settled by STA.
* Level 2, 4-state simulation: `o_safe_src[7]` becomes unknown when a word that was never written is read (DESIGN.md section 11).
* A 4 KB crossing and a wrong `WLAST` are not detected (DESIGN.md section 3.2). No reset synchroniser and no DFT ports (3.3, 3.4).
* Not run: commercial simulators, UVM/VIP, gate-level simulation, STA, formal equivalence against 3RD.
