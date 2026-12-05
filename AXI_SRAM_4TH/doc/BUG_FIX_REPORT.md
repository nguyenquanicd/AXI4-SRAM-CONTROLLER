# AXI_SRAM_4TH — bug fix report

Scope: every defect found and corrected while building `AXI_SRAM_4TH` from `AXI_SRAM_3RD`
(RMW, ECC, ASIL-B/D mechanisms), including defects of the testbench and of the measurement
flow. IDs F1–F18 are the same as section 10 of [DESIGN.md](DESIGN.md). `AXI_SRAM_3RD` itself was
not changed (its own findings are in `../../AXI_SRAM_3RD/REVIEW.md`).

All evidence comes from `verification/results/` (final run, after the last RTL edit):
regression `regress.txt` (22/22 PASS), mutants `mutants.txt` (14/14 killed), fault injection
`sfault_final_asil*.log`, ECC unit test `tb_ecc.log` (188 600 checks, 0 errors), performance
`perf_*.log`. Depth figures are a yosys/abc proxy, not STA (DESIGN.md section 7).

## 1. Functional defects of the RMW / ECC logic

| ID | Symptom | Root cause | Fix (file) | How it was found | Verified by |
|---|---|---|---|---|---|
| F1 | A bad ECC code word next to the written one disappeared after a partial write | The RMW write-back strobe also rewrote untouched code words, re-encoding (and hiding) their error | Strobe only for groups that have a strobe bit: `w_touch_g`, `w_stb[g]` (`m_vlsi_sram_ctrl.sv`) | fault test | `*_f` regression runs, mutant `m06` |
| F2 | A partial write over an uncorrectable word produced valid-looking data | The merged word was written back even when the old word was uncorrectable | Skip the write-back (`reg_rmw_bad` → `w_wr_skip`) and answer SLVERR through the registered flag (`m_vlsi_sram_ctrl.sv`) | fault test | `*_f` runs, mutants `m04`, `m06`, `m09` |
| F3 | R-FIFO credit and single-port conflicts around RMW | The RMW read was counted as a read issue and could collide with a normal read | `rmw_start` separate from `rd_issue`; `bank_arb` blocks reads in the `rmw_start` cycle and in the forced write cycle (`m_vlsi_bank_arb.sv`) | credit monitor of the testbench | every run with `-DCHECK_CRED` |
| F11 | Elaboration error in merge-through (FAST) mode with Icarus | `reg_m` written by `always_ff` in one generate branch and by `assign` in the other | `always_comb reg_m = '0` in the FAST branch (`m_vlsi_sram_ctrl.sv`); Icarus prints a harmless "no sensitivities" warning | regression | `b0f`, `perf_b0f` |

## 2. Safety-mechanism gaps found by fault injection (`sfault`)

| ID | Symptom | Root cause | Fix | Result |
|---|---|---|---|---|
| F6 | UE accumulator (decides BRESP): 4/4 injections dangerous and silent at all levels | Unprotected flop | Complement copy with registered mismatch, source bit 3 (`m_vlsi_axi4_sram.sv`, `g_ue_chk`) | silent 0 at level ≥ 1; mutant `m04` |
| F7 | Level 1: pointer/flag upsets silent (detection 77 % of dangerous) | FIFO control had no check at level 1 | `PARA_CTL`: pointer parity + flag-versus-pointer check (`m_vlsi_fifo.sv`); AW/AR head parity per 4 low address bits (`m_vlsi_axbeat.sv`) | 99.4 % |
| F13 | Level 1: one of 155 dangerous injections silent (`hvalid` of the read beat generator) | `hvalid` unprotected | Complement `hvalid` copy with registered mismatch (`m_vlsi_axbeat.sv`, both generators) | 155/155; mutant `m13` |
| F15 | Risk: the complement copies can be removed by synthesis | A copy written `~x` is folded into the flop or merged with the main flop | Every complement (`ue_acc`, `hvalid`, `err`, R-FIFO late bit) is an explicit `VLSIT_CELL_INV` (`keep_hierarchy`, `dont_touch`); the back-end must keep it | requirement of the project owner; kept-hierarchy `ltp` includes the cell |

Final campaign: 288 injections per level over 36 RTL state sites (8 per site). Dangerous
injections detected: level 0 3/155 (1.9 %), level 1 155/155, level 2 155/155 and 148/148
(`GRAN=8`). Single-point, single-bit upsets only: no SPFM/LFM/PMHF value, no detection-latency
(FTTI) analysis.

## 3. Timing defects (18-level budget)

| ID | Symptom | Fix |
|---|---|---|
| F5 | Several paths 19–24 levels (adder in `axbeat`, FIFO flag compare, ECC read path, parity behind the late `err`) | Flip-mask incrementer with prefix; registered `last` and FIFO flags; `achk` registered at issue; decoder classes as constant tables; parity per 4 address bits; late bits outside the parity (DESIGN.md section 7) |
| F8 | Duplicated-decoder compare was decoder + XOR + wide OR (> 18 levels, invisible in the flat flow); `GRAN=64` decode 19–20 levels | Registered difference bits before the OR; `PARA_SAFETY_LEVEL > 0` requires `PARA_ECC_GRAN ≤ 32` (`g_bad_safe_gran`) |
| F14 | Arbitration chain → watchdog → `o_safe_flt` was 19 levels | Watchdog inputs registered; `o_safe_flt` from the sticky source register (it rises one cycle later than the source bit) |
| F16 | ASIL-B/D rose to 19 levels with the INV cell in front of the copy flop | R-entry parity per 16 bits at level 1; syndrome and check-bit trees as balanced reduction XORs (`m_vlsi_ecc_dec/enc/achk.sv`, `f_ecc_rowmask`, `f_ecc_colmask`) |
| F18 | 64-bit data at ASIL-B/D: decode + UE OR + INV copy measured 18–20 levels in the kept-hierarchy proxy, not confirmable | **Scope restriction, not a structural fix**: `PARA_SAFETY_LEVEL > 0` requires `PARA_DATA_WD ≤ 32` (`g_bad_safe_wd`, error at time 0). 64-bit data stays available at level 0. |

Final depth: flat flow 14–18 for all 13 measured configurations; kept-hierarchy flow (shadow
copies and INV cells kept) 16–17 for the ASIL configurations. The proxy is noisy (±2–3 levels:
a change that only added width casts moved some entries by 1–2), so these are not STA results.

## 4. Testbench, tooling and measurement defects

| ID | Defect | Fix |
|---|---|---|
| F4 | `f_ecc_r` was a loop too slow to elaborate in Verilator | Closed form (`m_vlsi_ecc_func.svh`) |
| F9 | Fault mode had no multi-beat RMW bursts: mutant `m04` survived | Step 4b in `tb_axi_sram4.sv`; `m04` killed |
| F10 | `tb_ecc*.sv` used the old decoder port | New `tb_ecc.sv` for `achk`/`enc`/`dec` |
| F12 | Credit and ECC-alarm checks fire by design under `sfault` | Disabled while `sfault_en`; timeout/abort non-fatal there |
| F17 | Mutants `m08` and `m13` reported `MUTATION NOT APPLIED` after the RTL text changed | Patterns updated; a mutant that cannot be applied is shown as not applied and is not counted as killed |
| — | Duplicate generate name `g_bad_gran` made every ECC compile fail | Renamed `g_bad_safe_gran` |
| — | Runs started before the last RTL edit kept writing to `regress.txt` (mixed old/new results) | Every run repeated after the last RTL edit with no old job active; results dated after the RTL |

## 5. Not fixed, and why

| Item | Status |
|---|---|
| Real library STA with `dont_touch` shadows | Not done: needs a cell library and timing targets |
| Detection latency / fault-tolerant time interval | Not analysed |
| Sticky flag `o_safe_flt` has no clear input | Design choice (reset only); an input would change the port list relative to 3RD |
| 64-bit data at ASIL-B/D | Rejected by guard (F18). Reopening needs a structural change (for example the UE flag per code word, ORed after the R FIFO) and a 64-bit system testbench; the current testbench is 32-bit only |
| Watchdog and credit checks have no periodic self-test | No latent-fault coverage |
| `AXI_SRAM_3RD/verification/run_regress.sh` | Re-run unchanged on 2026-12-05: 18 `rand` runs and the `perf` run PASS (`verification/results/3rd_regress.txt`); no change needed |

The ASIL labels describe mechanisms and a measured injection result of this RTL. They are not
an ISO 26262 certification.
