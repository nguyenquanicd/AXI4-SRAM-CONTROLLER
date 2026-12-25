# AXI_SRAM_4TH — bug fix report

Scope: every defect found and corrected while building `AXI_SRAM_4TH` from `AXI_SRAM_3RD`
(RMW, ECC, ASIL-B/D mechanisms), including defects of the testbench and of the measurement
flow. IDs F1–F36 are the same as section 10 of [DESIGN.md](DESIGN.md). `AXI_SRAM_3RD` itself was
not changed (its own findings are in `../../AXI_SRAM_3RD/REVIEW.md`).

> **Correction (2026-12-07).** The first issue of this report (merged in PR #1) stated 155/155 and
> 148/148 detection at safety levels 1 and 2. **That was false.** The testbench injected at the
> sampling edge, never compared the stored data and could carry a detection over from one case to the
> next; the RTL had unprotected registers and a level-2 false alarm. Section 6 lists these defects.

Evidence: `verification/results/regress.txt` (39/39 PASS), `mutants.txt` (21/21 killed, 4 controls
pass), `results/spec/` and `results/spec_b/` (specification-derived campaign with two sets of expected values: 24 of 24 obligations pass with F28), `results/cov/` (coverage and fault campaigns), `tb_ecc.log`, `perf_*.log`. The
`sfault_final_*.log` files are the original, invalid evidence, kept as history. Depth figures are a
yosys/abc proxy, not STA (DESIGN.md section 7).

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
| F6 | UE accumulator (decides BRESP): 4/4 injections dangerous and silent at all levels | Unprotected flop | Complement copy with registered mismatch, source bit 3 (`m_vlsi_axi4_sram.sv`, `g_ue_chk`) | mutant `m04` (current campaign: section 6) |
| F7 | Level 1: pointer/flag upsets silent (detection 77 % of dangerous) | FIFO control had no check at level 1 | `PARA_CTL`: pointer parity + flag-versus-pointer check (`m_vlsi_fifo.sv`); AW/AR head parity per 4 low address bits (`m_vlsi_axbeat.sv`) | figure of the invalid campaign; see section 6 |
| F13 | Level 1: one of 155 dangerous injections silent (`hvalid` of the read beat generator) | `hvalid` unprotected | Complement `hvalid` copy with registered mismatch (`m_vlsi_axbeat.sv`, both generators) | mutant `m13` |
| F15 | Risk: the complement copies can be removed by synthesis | A copy written `~x` is folded into the flop or merged with the main flop | Every complement (`ue_acc`, `hvalid`, `err`, R-FIFO late bit) is an explicit `VLSIT_CELL_INV` (`keep_hierarchy`, `dont_touch`); the back-end must keep it | requirement of the project owner; kept-hierarchy `ltp` includes the cell |

The detection figures first quoted for F6, F7 and F13 came from the invalid testbench. Current
campaign results are in section 6.

## 3. Timing defects (18-level budget)

| ID | Symptom | Fix |
|---|---|---|
| F5 | Several paths 19–24 levels (adder in `axbeat`, FIFO flag compare, ECC read path, parity behind the late `err`) | Flip-mask incrementer with prefix; registered `last` and FIFO flags; `achk` registered at issue; decoder classes as constant tables; parity per 4 address bits; late bits outside the parity (DESIGN.md section 7) |
| F8 | Duplicated-decoder compare was decoder + XOR + wide OR (> 18 levels, invisible in the flat flow); `GRAN=64` decode 19–20 levels | Registered difference bits before the OR; `PARA_SAFETY_LEVEL > 0` requires `PARA_ECC_GRAN ≤ 32` (`g_bad_safe_gran`) |
| F14 | Arbitration chain → watchdog → `o_safe_flt` was 19 levels | Watchdog inputs registered; `o_safe_flt` from the sticky source register (it rises one cycle later than the source bit) |
| F16 | ASIL-B/D rose to 19 levels with the INV cell in front of the copy flop | R-entry parity per 16 bits at level 1; syndrome and check-bit trees as balanced reduction XORs (`m_vlsi_ecc_dec/enc/achk.sv`, `f_ecc_rowmask`, `f_ecc_colmask`) |
| F18 | 64-bit data at ASIL-B/D: decode + UE OR + INV copy measured 18–20 levels in the kept-hierarchy proxy, not confirmable | **Scope restriction, not a structural fix**: `PARA_SAFETY_LEVEL > 0` requires `PARA_DATA_WD ≤ 32` (`g_bad_safe_wd`, error at time 0). 64-bit data stays available at level 0. |

Current depth (DESIGN.md section 7): 14–18 levels in all measured configurations except the 2-bank
safety ones, which measure 19 in the flat flow and 17 in the kept-hierarchy flow (**open**). The
proxy is noisy (±2 levels), so these are not STA results.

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
| 2-bank safety configurations at 19 levels (flat proxy) | Open: needs STA; not tuned to the proxy |
| `o_safe_src[7]` unknown in 4-state simulation (level 2) | Fixed for cycles without an access (F34); reading a word that was never written still gives X |
| `AXI_SRAM_3RD/verification/run_regress.sh` | Re-run unchanged on 2026-12-05: 16 `rand` runs and the `perf` run PASS (`verification/results/3rd_regress.txt`); no change needed |

## 6. Defects found after PR #1 was merged (2026-12-07)

| ID | Symptom | Root cause | Fix | Verified by |
|---|---|---|---|---|
| F19 | Wrong RID / RLAST / RRESP or wrong SRAM data with **no alarm** at levels 1 and 2 | `reg_ret_id`, `reg_ret_last`, `reg_ret_err`, `reg_m`, `reg_rmw_bad` had no check | Tag and bank parity, complement copies (`m_vlsi_sram_ctrl.sv`), source bit 3 | campaigns; mutants `m15`–`m18` |
| F20 | Silent upsets of `ph_rd` / `ph_wr` at level 1 | Only an "both set" check | Complement copies (`m_vlsi_rmw_ctl.sv`) | campaigns; mutant `m19` |
| F21 | Fault results depended on the simulator | Injection at the rising edge raced with the DUT | Inject at the falling edge in a cycle in which the register is in use | check on the old RTL |
| F22 | Corrupted stored data counted as harmless | SRAM write data never compared | Memory compare after each run | same |
| F23 | Undetected cases counted as detected | Detection flag set and cleared on the same edge | One process owns the flag; alarm before injection fails the run | mutants `m16`, `m17` (survived before) |
| F24 | Watchdog and ECC copy compare never raised | No stimulus can reach them | Directed tests with `force` (`safety` mode) | `safety_*` runs |
| F25 | Verilator rejected the SRAM model with ECC off | Zero-width part-select | Width kept ≥ 1 | build |
| F26 | **False safety fault after reset** at level 2 (random power-up) | Lockstep compared the resetless payload of an invalid head | Compare payload and bank selects only while the head is valid (`m_vlsi_axi4_sram.sv`) | `pu_*` runs; mutant `m20` |
| F27 | `o_safe_src[1]`, `o_safe_src[6]` and `o_safe_flt` unknown (X) with `PARA_AR_QUEUE_DEPTH=0` at levels 1 and 2 (in `main` until PR #2) | The error nets of the AR queue checker (`w_perr_f[3]`, `w_lerr_f[3]`) had no driver when the queue is not built | Tie both to 0 in `g_ar_direct` (`m_vlsi_axi4_sram.sv`) | `arq0_*`, `sfi_arq0` runs; `s2_arq0` of the specification campaign; mutant `m21` |
| F28 | An upset of the remaining-beat counter on the last beat was not reported by lockstep at level 2 (in `main` until PR #3); shadow copy: no alarm at all. No wrong result observed | The head comparators did not include the counter | Output `o_hcnt` of `m_vlsi_axbeat` added to the compare (`m_vlsi_axi4_sram.sv`) | specification-derived campaign, SP-13 and SP-17 (both fail on the RTL without the fix) |

Campaign on the corrected RTL: level 1 3367 of 3367 and level 2 3347 of 3347 dangerous upsets
detected (47 sites, three configurations each); level 0 18 of 1138. The same testbench on the PR #1
RTL reports 160 (level 1) and 147 (level 2) silent upsets. Single-point, single-bit upsets only; no
SPFM/LFM/PMHF value, no detection-latency (FTTI) analysis. The repository owner reviewed the verification on 2026-12-26.

## 7. Defects of the implementation review (2026-12-24)

| ID | Review | Packages | Before the fix | After the fix (same test, Verilator) |
|---|---|---|---|---|
| F29 | F-001 | 4TH | FAST read latency under a partial-write stream: 495 cycles (256 beats), 2031 (1024) | 5 and 5 |
| F30 | F-002 | 4TH | 8-bit data: `WSTRB = 0` overwrites the byte; random test 567 / 583 / 614 byte errors (3 seeds) | byte kept; 0 / 0 / 0 |
| F31 | F-004 | 4TH | `GRAN = 128` builds; a wrong-address word returns OKAY | elaboration error; `GRAN = 64` still builds |
| F32 | F-005 | 2ND, 3RD, 4TH | 3 banks: 2 of 8 words lost with OKAY | elaboration error; 2 and 4 banks (4TH) lose none |
| F33 | F-006 | 2ND, 3RD, 4TH | unaligned INCR: SLVERR, no write; type `2'b11`: OKAY, write | OKAY, write; SLVERR, no write |
| F34 | F-007 | 4TH | compares active in every cycle | masked by use flags; 4-state simulation: unknown right after reset before, 0 after |
| F35 | F-013 | 4TH | `SELRANGE` lint warning at 16-bit data | no warning |

`AXI_SRAM_1ST` had three more defects, found while checking the review: 256-beat bursts dropped, WRAP
without wrap, B responses lost when `BREADY` is held low (12 writes, 8 responses). All three are fixed.
Lint (`verilator -Wall`, 12 configurations over the four packages): no new warning.

Documented, not changed in the RTL (DESIGN.md 3.1 to 3.4, 4, 5): F-008 port list, F-009 reset, F-010 DFT,
F-011 `WLAST`, F-012 4 KB crossing, F-014 unit of the error handling, F-015 `o_safe_flt` delay, F-016 SRAM
outputs before the first access. Open: F-003 (no STA, CDC, RDC, SDC or synthesis evidence) and F-017
(unused-signal and unconnected-output lint warnings of disabled options).

Verification of the fixed RTL (Verilator 5.055, 2026-12-24):

| Item | Result |
|---|---|
| Regression (`run_regress4_vl.sh`) | 39 of 39 runs PASS; same handshake trace without ECC and at levels 0, 1, 2 |
| New testbench on the RTL before the fixes (`qm_def`, `b0f`) | both runs fail, as they must |
| Fault injection, three configurations per level | level 1: 3379 of 3379, level 2: 3352 of 3352 dangerous upsets detected; level 0: 19 of 1141 |
| Random power-up | 6 of 6 configurations PASS, no false alarm |
| Specification-derived campaign | 26 of 26 configurations PASS (46 runs); 243 item checks PASS, 0 FAIL, 92 not applicable to their configuration. Built with `-Wno-USEBEFOREDECL`, because Verilator 5.055 rejects `k_bit` in `tb_spec_inject.svh` |
| SP-22, illegal safety configurations (`run_sp22_vl.sh`) | 8 of 8 cases as expected |
| Mutation test (`run_mutants4_vl.sh`, random power-up) | 21 of 21 mutants killed, 7 of 7 controls pass |
| 4-state simulation of F34 (yosys `sim`; uninitialised SRAM, macro output unknown without a read; GRAN 32, GRAN 8 with strobes, GRAN 16 with 2 banks) | before: `o_safe_src[7]` and `o_safe_flt` unknown right after reset, without any access; after: 0 in all three. With only one of the two use flags removed the unknown value is back |
| Code coverage | 41 of 41 runs PASS (the list of `run_cov4.sh` without the `pu_*` runs). Without fault / force runs: line including branch 191 of 194 (98.5 %), toggle 8581 of 8962 (95.7 %); all runs: 100 % and 97.9 %. The three missing points are the watchdog time-out in `m_vlsi_safe_mon.sv`, as before the fixes; no point on a line changed by the fixes is missing. Verilator 5.055 counts branches as lines, 5.053 reported them apart. Functional coverage: not measured |
| Logic depth, yosys proxy, flat, same script before → after | default 15 → 15; FAST 18 → 18; level 2 19 → 20; level 1, 2 banks 21 → 20; level 2, 2 banks 20 → 20 (noise ±2, not STA; the figures of DESIGN.md section 7 were not re-measured) |

Not run: the VCS tests of 2ND, STA, CDC and RDC. The guards of SP-22 are `initial $error`: they report in simulation only, not in
lint or elaboration. The figures of the table above are from before F36.

### F36: the use flags of F34 could fail unseen (2026-12-25)

F34 added `reg_dec_use` and `reg_enc_use` without a check of their own. A flag stuck at 0 switched its ECC copy compare off
without an alarm, so a later fault of the ECC copy was not reported either (latent fault; no wrong result by itself).
Each flag now has a complementary copy behind an explicit `VLSIT_CELL_INV`; a difference sets `o_safe_src[7]`
(`m_vlsi_sram_ctrl.sv`, level 2 only). The flags are injection sites 47 and 48 of `sfault`; an unreported upset of them fails the run.

| Check (Verilator 5.055 unless stated) | Before F36 | After F36 |
|---|---|---|
| Upsets of the two flags alone | 600 of 600 not reported (one configuration) | 1798 of 1798 reported (three configurations) |
| Flag stuck at 0 or 1, both flags (`safety` mode) | no alarm; the first version of the encoder stuck-at-1 test could not show the fault on any RTL | alarm on source bit 7 only, cleared by reset |
| Copy flop stuck at 1 | no such flop | alarm on source bit 7 only |
| Dangerous upsets detected, 49 sites, three level 2 configurations | 3360 of 3360 | 3360 of 3360 |
| Logic depth, yosys proxy, level 2: 1 bank, 2 banks | 20, 20 | 19, 20 |
| 4-state simulation (yosys `sim`), three configurations | unknown only after reading a word that was never written | same |
| Lint, `verilator -Wall`, level 2 (three configurations) | – | no new warning |
| Regression (`run_regress4_vl.sh`) | – | 39 of 39 runs PASS; same handshake trace without ECC and at levels 0, 1, 2 |
| Mutation test (`run_mutants4_vl.sh`, `m22`, `m23` and `c8` are new) | – | 23 of 23 mutants killed, 8 of 8 controls pass (run in two parts) |
| Fault injection at levels 0 and 1, dangerous upsets detected | level 0: 19 of 1141; level 1: 3379 of 3379 | same |
| SP-22, illegal safety configurations (`run_sp22_vl.sh`) | 8 of 8 as expected | 8 of 8 as expected |
| Random power-up | 6 of 6 configurations PASS | 6 of 6 configurations PASS, no false alarm |
| Specification-derived campaign (built with `-Wno-USEBEFOREDECL`) | 26 of 26 configurations, 243 item checks PASS, 0 FAIL, 92 not applicable | same |
| Code coverage without fault / force runs (41 of 41 runs PASS) | line 191 of 194 (98.5 %), toggle 8581 of 8962 (95.7 %) | line 191 of 194 (98.5 %), toggle 8605 of 8974 (95.9 %) |
| Code coverage, all runs | 100 %, 97.9 % | 100 %, 97.9 % |

The three missing lines are again the watchdog time-out in `m_vlsi_safe_mon.sv`, which only the `safety` runs reach. In the runs without
faults the compare net `w_dup_err` now toggles, but the sticky bit `o_safe_src[7]` is never set. The repository owner reviewed the verification on 2026-12-26.

The ASIL labels describe mechanisms and a measured injection result of this RTL. They are not
an ISO 26262 certification.
