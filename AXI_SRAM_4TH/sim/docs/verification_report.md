# Verification report: AXI_SRAM_4TH

AXI4-to-SRAM bridge with optional read-modify-write (RMW), SEC-DED ECC with address, and ASIL-B / ASIL-D style safety mechanisms.

**AI-generated (Claude). No gate is signed. This is not an ISO 26262 certification.** Date 2026-12-08.

**Update 2026-12-26:** the repository owner reviewed the verification and lifted the integrity hold ([record](../INTEGRITY_HOLD.md)). Only the status lines were updated; the results below are those of 2026-12-08. For F29 to F36 and the newest results, see [BUG_FIX_REPORT.md](../../doc/BUG_FIX_REPORT.md).

This is the single verification report of this IP. It holds every verification activity and result from the first release to now. Other documents repeat parts of it; this file is the one to read.

## Tóm tắt (tiếng Việt)

| Hạng mục | Trạng thái |
|---|---|
| Kết luận | **Chưa sign-off**. `INTEGRITY_HOLD` đã được gỡ ngày 2026-12-26 sau khi chủ repository review |
| Test | Mọi run trên RTL hiện tại đều PASS; không còn obligation nào FAIL |
| Coverage (không tính run bơm lỗi) | line 99.0 %, branch 98.2 %, toggle 95.7 %; **chưa đo functional coverage** |
| Fault injection | Level 1 và 2: không có lỗi nguy hiểm nào bị bỏ sót tại 47 vị trí chọn tay (không phải mọi flop) |
| Mã nguồn | F1–F28 đã có trong `main` (PR #3 merge ngày 2026-12-08) |
| Sự cố đã xảy ra | Số liệu fault injection công bố ở PR #1 là **sai**, đã rút (mục 4.7) |
| Chưa làm | STA, gate-level, CDC/RDC, formal, AXI VIP, waveform, phân tích độ trễ phát hiện lỗi |

## Contents

0 Summary · 1 Identification and history · 2 Scope and environment · 3 Rule compliance · 4 Test results · 5 Coverage and mutation · 6–10 Exclusions, waivers, deviations, VIP, forces · 11 Bugs and fixes · 12 AI provenance · 13 Residual risk, open items, sign-off · 14 Evidence files · 15 Closure · 16 Why the passes can be believed · 17 Replay · 18 Generation · 19 Strategy records · 20 Performance · 21 Logic depth and area · 22 ECC code properties · 23 Baseline AXI_SRAM_3RD

## 0. Summary

| Verdict | Result | Section |
|---|---|---|
| Overall status | Integrity hold lifted on 2026-12-26. **Not signed off** | 4.7, 13 |
| Regression, Icarus | 39 / 39 runs PASS; handshake trace identical without ECC and at levels 0, 1, 2 | 4.1 |
| Coverage campaign, Verilator | 47 / 47 runs PASS | 4.1 |
| Specification-derived plan | 24 / 24 obligations PASS with both sets of expected values; some with narrower stimulus than planned | 4.0.1, 4.0.2 |
| First plan (30 obligations) | 13 met, 17 partly met, 0 failing | 4.0.3 |
| Fault injection (`sfault`), 47 sites | level 1: 3367 / 3367 and level 2: 3347 / 3347 dangerous upsets detected; level 0: 18 / 1138 | 4.2 |
| Mutation | 21 / 21 killed, 4 / 4 controls pass; no mutant for F28 | 5.3 |
| Code coverage, without injected or forced faults | line 99.0 %, branch 98.2 %, toggle 95.7 % (target above 90 % met); FSM coverage: not measured | 5 |
| Functional and assertion coverage | not measured; no SystemVerilog assertions are used | 5 |
| Testcase quality | 4 test groups with demonstrated defect detection, 5 without; none reviewed | 4.6 |
| Priority-test waveforms | 0 of 10 | 4.6 |
| Reviews | 1, by the repository owner (2026-12-26) | 4.5, 4.6 |
| False-PASS integrity incidents | 1 | 4.7 |
| Open test failures | 0 | 4.3 |
| Bugs | F1 to F28 found and addressed (F18 by restricting the configuration); open limitations in 13 | 11 |
| Not checked | STA, gate level, CDC / RDC, formal, AXI protocol VIP, detection latency, multi-point and latent faults | 2, 13 |

**What a reader must not conclude:** that the safety mechanisms are complete or certified. The fault figures cover hand-picked state sites with single-bit upsets only. SP-13 and SP-17 pass only after an RTL change and a testbench classification, both made after the failure was seen. Nobody has reviewed any of this work.

## 1. Identification and history

### 1.1 Identification

| Field | Value |
|---|---|
| Project / artifact | `AXI4-SRAM-CONTROLLER` / `AXI_SRAM_4TH`, top `m_vlsi_axi4_sram` |
| Level | block |
| Version | `main`, merge commit `699dc10`; RTL of commit `801bb95` |
| In `main` | F1 to F28: up to F27 by PR #2, F28 by PR #3, both merged 2026-12-08 |
| Specification | `doc/DESIGN.md` (sections 2 to 6 are the behaviour specification) |
| Protocol standard | AXI4 behaviour as described in the specification; the standard revision is not recorded |
| Tools | Icarus Verilog 14 devel, Verilator 5.053 devel, yosys with slang (oss-cad-suite) on Windows |
| UVM / VIP | none (project-local SystemVerilog testbench) |
| Verification plans | `sim/docs/00_plan/vplan.csv`, `spec_testplan.md`, `spec_b_testplan.md` |
| Author / approver | Claude (Sonnet 5.5) / none |

### 1.2 Verification history, all campaigns

| Date | Baseline | What was run | Result | Still valid? |
|---|---|---|---|---|
| 2026-12-05 | `AXI_SRAM_3RD` | baseline regression (section 23) | PASS | yes, for 3RD only |
| 2026-12-05 | 4TH first release, PR #1 (`fe5a9ee`) | 22 regression runs, 14 mutants, fault campaigns of 288 upsets, ECC unit tests, performance | published as all PASS, with "155/155" and "148/148" faults detected | **no: the fault figures were false (4.7)**; the rest is superseded |
| 2026-12-07 | PR #1 RTL | diagnosis with injection between clock edges; first coverage measurement | 6 to 10 silent upsets per run; line 88.3 %, branch 92.0 %, toggle 95.3 % | history (`sim/runs/diag_20261207/`) |
| 2026-12-07 | PR #1 RTL | repaired testbench (check of the check) | 160 silent at level 1, 147 at level 2, 27 alarms before injection | yes, as proof that the testbench detects (16) |
| 2026-12-07 / 08 | PR #2 (`83399ad`, `3266b6f`) | F19 to F27 fixed; regression, mutants, coverage, specification plan | all PASS except SP-13 and SP-17 at level 2 | superseded by the F28 reruns |
| 2026-12-08 | PR #3 (`f1ed21e`, `801bb95`) | F28 fixed; every campaign repeated; second set of expected values; performance re-measured | all PASS | **current** |

## 2. Scope and environment

### 2.1 In scope

Obligations of both plans, regression over parameter configurations, code coverage, single-bit fault injection, mutation, random power-up, reset in each RMW phase, cycle comparison across ECC and safety levels, parameter guards, performance, logic-depth estimate.

Legal limits of the design: safety levels 1 and 2 need ECC, code words of at most 32 bits and 32-bit data; `PARA_RMW_FAST=1` needs ECC off. 64-bit data is simulated at level 0 only, by the specification campaign.

### 2.2 Out of scope

| Item | Reason |
|---|---|
| ISO 26262 metrics (SPFM, LFM, PMHF), detection latency, multi-point, latent and combinational faults, clock and reset faults | need failure rates, the final netlist and the system context |
| Gate-level simulation, STA, CDC / RDC | no netlist or library; one clock, one reset |
| Formal proof (planned for OB-05, 07, 08, 12) | not run |
| AXI4 protocol VIP, commercial simulators, equivalence with 3RD | not run |
| `PARA_NUM_BANKS > 4`, `PARA_SRAM_IDX_WD` other than 10 at system level, data widths other than 32 and 64 | not exercised |

### 2.3 Testbench

`verification/tb_axi_sram4.sv` with the SRAM model `m_vlsi_sram4_iv.sv` (strobe groups, ECC words, address-fault injection).

| Checker | What it compares | What it cannot see |
|---|---|---|
| AXI scoreboard | data, response, ID, order, LAST against a reference memory | protocol rules not listed here (no VIP) |
| SRAM access monitor | address and strobe of every access; port rules | |
| Stored-data compare | the memory content after each completed run | the content at intermediate times |
| Stall stability and X checks | valid payload stable under stall; no unknowns | |
| Read-credit invariant (white box) | credit + R-FIFO count + pending every cycle | |
| Alarm monitors | no alarm without a fault; unknown `o_safe_src[6:0]` is an error | bit 7 may be unknown after power-up |

Modes: `rand` (random INCR / FIXED / WRAP bursts, sizes, strobes, back-pressure), `fault` (single and double SRAM bit errors, address fault, exact counting of CE / UE), `perf`, `rstphase` (reset in each RMW phase), `safety` (watchdog and ECC-copy compare, uses `force`), `sfault` (upsets in RTL state), `spec` (obligations of the specification plan, `tb_spec_tests.svh`). Unit tests: `tb_ecc.sv`, `tb_ecc_func.sv`.

## 3. Rule compliance

Only the rules that decide the verdict are listed; the others were **not assessed**.

| Rule | State | Note |
|---|---|---|
| R-100 verified results only | passed | result tables are generated from the files of section 14; items without a retained log are marked |
| R-112 evidence bundle per run | failed | summaries kept; no per-run hashes or `resource_usage.json` |
| R-113, R-230 human gates | not run | G0 and later not approved |
| R-117 AI label | manual | report and plans are labelled; no provenance tool run |
| R-232 specification-only authoring | passed for expected set A; set B has a disclosed exposure; failed in part otherwise | section 12 |
| R-241 all checkers on | partly | disabled during injection, with reasons (19.2) |
| R-243 no verdict tampering | manual | expected values unchanged; testbench changes after results in 19.3; **approval missing** |
| R-244 reviewed rows | failed | no reviewer for any row |
| R-246 combined-function tests | partly | 4.0.4 |
| R-248, R-295 verification specification | not run | `dv_spec.md` not written |
| R-254 reuse VIP | not run | none searched |
| R-257 exclusions | passed | none used |
| R-258 force record | passed | section 10 |
| R-259 single report | passed | this file |
| R-277 resource budget | not run | 3 GB free-disk guard in the Verilator runners only |
| R-281, R-286 testcase header and five checks | not assessed | |
| R-283, R-284 waveforms and engineer review | not run | |
| R-285 false-PASS response | closed | claims retracted, reruns done, owner review done; hold lifted on 2026-12-26 |

## 4. Test results

No result row of this section has been reviewed (R-244).

### 4.0 Plan obligations

#### 4.0.1 Specification-derived plan

Plan `00_plan/spec_testplan.md` (24 obligations), expected values `verification/spec_expected.svh` (set A) and `spec_expected_b.svh` (set B), runner `run_spec.sh`, Verilator. 26 build configurations: no ECC; ECC with 8 / 16 / 32 / 64-bit code words; levels 1 and 2; 1 and 2 banks; FIFO depth 4 and 16; watchdog limit 32 and 64; no AR queue. 23 of them run the directed obligations and 23 run 6591 to 6890 random bursts each. A build without the checked mechanism reports N/A.

Sets A and B were run on the same RTL and stimulus. 28 of the 164 expected values differ, most of them stricter in B. The two summaries are identical, so no observation fell where the sets disagree.

| SP | Subject (specification section) | Builds PASS / FAIL | Note |
|---|---|---|---|
| 01 | partial writes never corrupt data (2, 4) | 21 / 0 overlap, 23 / 0 random | old and new bytes both observed by overlapping reads |
| 02 | uncorrectable word met by a partial write (4) | 12 / 0 | record: a `wstrb=0` beat over a bad word answers OKAY, no UE pulse |
| 03 | no false alarm without a fault (3, 6) | 23 / 0 | random runs; reset in mid-traffic in the regression (`rp_*`) |
| 04 | uncorrectable word on a read (5) | 13 / 0 | |
| 05 | every single-bit error corrected (5) | 13 / 0 | |
| 06 | every double-bit error flagged (5) | 13 / 0 | |
| 07 | partial write scrubs a single error (4) | 12 / 0 | |
| 08 | address is part of the code word (5) | 13 / 0 | all 1- and 2-bit index differences flagged. Record: of 200 random differences of 3 or more bits, 1 to 4 read silently |
| 09 | strobe handling (4) | 17 / 0 | no SRAM port violation |
| 10 | RMW against reads, credit invariant (4) | 11 / 0 | |
| 11 | FIFO entry parity (6.1) | 9 / 0 | |
| 12 | FIFO pointers, flags, pointer shadows (6.1) | 9 / 0 | empty, partly filled and full each hit |
| 13 | head state, head-valid flag and copy (6.1) | 9 / 0 | failed at level 2 before F28 (4.3) |
| 14 | state between read issue and use (6.1) | 9 / 0 | |
| 15 | UE accumulator, RMW phase flags (4, 6.1) | 9 / 0 | |
| 16 | read-credit counter and shadow (4, 6.1) | 9 / 0 | |
| 17 | lockstep shadow chain (6.1) | 5 / 0 | 5 shadow-arbiter upsets never used again are not exercised (19.3). Record: forced main control signals raised bit 6 in 24 of 24 cases per build |
| 18 | duplicated ECC encoder and decoder (6.1) | 5 / 0 | record: a force in an idle cycle also raises the alarm |
| 19 | arbitration watchdog (6.1) | 7 / 0 | record: RREADY, BREADY or WVALID low for 4 times the limit raises no watchdog alarm |
| 20 | sticky monitor and reset (3) | 5 / 0 | |
| 21 | level 0 raises nothing (6.1) | 12 / 0 | |
| 22 | illegal safety configurations reported (2) | 8 / 0 elaborations | Icarus |
| 23 | SRAM word format (3, 5) | 17 / 0 | 39 / 44 / 56 / 72 bits |
| 24 | cycle counts and read throughput (2) | 13 / 0 | 3 and 2 cycles per partial beat; 1 read beat per cycle |

Alarm trials of SP-11 to SP-17 by fault class, 10108 upsets in total. *Missed* = the expected source bit did not rise.

| Fault class | Level 1: upsets / dangerous / missed | Level 2: upsets / dangerous / missed | Never used (not exercised) |
|---|---|---|---|
| `FIFO_ENTRY` | 546 / 446 / 0 | 634 / 505 / 0 | 0 |
| `FIFO_POINTER` | 768 / 614 / 0 | 912 / 737 / 0 | 0 |
| `FIFO_FLAG` | 768 / 407 / 0 | 912 / 482 / 0 | 0 |
| `HEAD_STATE` | 640 / 605 / 0 | 800 / 750 / 0 | 0 |
| `HEAD_VALID` | 96 / 72 / 0 | 120 / 91 / 0 | 0 |
| `HEAD_VALID_COPY` | 96 / 0 / 0 | 120 / 0 / 0 | 0 |
| `RET_TAG` | 144 / 144 / 0 | 180 / 180 / 0 | 0 |
| `MERGE_REG` | 96 / 59 / 0 | 128 / 81 / 0 | 0 |
| `MERGE_COPY` | 96 / 0 / 0 | 128 / 0 / 0 | 0 |
| `RMW_BAD_0to1` | 72 / 36 / 0 | 96 / 48 / 0 | 0 |
| `UE_ACCUM` | 48 / 48 / 0 | 60 / 60 / 0 | 0 |
| `UE_ACCUM_COPY` | 48 / 0 / 0 | 60 / 0 / 0 | 0 |
| `RMW_PHASE` | 96 / 58 / 0 | 120 / 76 / 0 | 0 |
| `RMW_PHASE_COPY` | 96 / 0 / 0 | 120 / 0 / 0 | 0 |
| `CREDIT` | 144 / 62 / 0 | 180 / 77 / 0 | 0 |
| `FIFO_PTR_SHADOW` | - | 456 / 0 / 0 | 0 |
| `CREDIT_SHADOW` | - | 180 / 0 / 0 | 0 |
| `SHADOW_HEAD` | - | 920 / 0 / 0 | 0 |
| `SHADOW_CTRL` | - | 180 / 0 / 0 | 5 |
| `RET_BANK` | 24 / 20 / 0 | 24 / 21 / 0 | 0 |

#### 4.0.2 Where the stimulus is narrower than the plans

* The SRAM model initialises its words at reset; the plan asked for a write sweep through the design.
* SP-02 and SP-04 to SP-09 run with one bank only.
* SP-03: reset in mid-traffic was run at level 0 and 2, not level 1; the plan's bound on master gaps is not asserted.
* SP-06 and SP-18 use code word 0 of the SRAM word only.
* SP-07: the flip in an untouched code word is not run with byte code words and a strobed macro.
* SP-11 flips the entry at the read pointer, not every occupied position. There is no AW FIFO: the AW head is the write beat generator.
* SP-13 and SP-17 flip address, ID, count, last and error state, not the address flip mask; `sfault` flips the main flip mask.
* SP-17: the bank-arbiter shadow holds no state, so nothing is flipped there.
* A flip is a direct assignment and is not read back; "state in use" is a condition on internal signals, not a proof of later use.
* Items of the second plan that no test runs: upset of an error-flag copy; two fault sources in one cycle; watchdog limit 16 and watchdog per bank; uncorrectable words with WRAP or FIXED bursts, with every partial strobe or with several bad beats; B FIFO full while a bad burst ends; external stalls of 10 times the limit (4 times was run); "a read does not repair the memory"; uncorrectable word in one of several code words of a SRAM word; address fault on an RMW read; netlist inspection.

#### 4.0.3 First plan (30 obligations, `00_plan/vplan.csv`)

Written by an agent whose context was not fully clean (section 12). The plan check passes (30 rows, 0 errors); that validates the plan, not the closure. The `status` column of `vplan.csv` still reads `planned`; the states below are the assessment of the author of this report.

| OB | Requirement | Subject | State | Evidence or gap |
|---|---|---|---|---|
| 01, 02 | REQ-9.4-SAFE-L1 / L2 | upset in every state element | partly | `sfault` 47 sites and SP-11 to SP-17; not every bit of every flop; some checker flops never injected |
| 03 | REQ-9.4-CLASS | classifier qualification | partly | level-0 control, old-RTL run, mutants; no known-answer seeding per error type |
| 04 | REQ-6.3-SRC0 | UE source bit on read and RMW | partly | SP-02, SP-04 assert bit 0; 32-bit code words only at levels 1 and 2 |
| 05, 07, 08 | REQ-6.3-SRC1, 3, 4 | FIFO, RMW state, credit | partly | SP-11, 12, 15, 16 pass in simulation; planned formal proof not run |
| 06 | REQ-6.3-SRC2 | head parity | partly | SP-13: bit 2 raised in every trial; burst and size (address flip mask) injected by `sfault` only, which does not check the source bit |
| 09 | REQ-6.3-SRC5 | watchdog boundary | partly | limits 17, 32, 64, 200; stalls below and above the limit; the exact boundary cycle is not checked |
| 10 | REQ-6.3-SRC6 | lockstep, main and shadow side | partly | SP-13, SP-17 pass (F28); not every main and shadow signal is flipped; no mutant removes a head compare |
| 11 | REQ-6.3-SRC7 | ECC copy compare | partly | SP-18: every output bit of both copies, code word 0 only |
| 12 | REQ-6.2-COMPL | complement copies, either flop | partly | head-valid, UE accumulator and phase pairs; error-flag and R-FIFO late-bit pairs not; no formal |
| 13 | REQ-3-ALARM | alarm pulse, sticky, clear | met | SP-20; flag delay and stickiness checked in every alarm trial |
| 14 | REQ-3-ALARM | no alarm in fault-free runs | met | monitor in every `rand`, `perf`, `pu_*` run |
| 15, 16 | REQ-2-CB, REQ-5-HSIAO | check-bit count, matrix | partly | `tb_ecc_func.sv` on the functions, SP-23 on the SRAM word; not black box through the encoder |
| 17, 18 | REQ-5-SBE, DBE | single and double errors | met | `tb_ecc.sv`, SP-05, SP-06 |
| 19 | REQ-5-ADDR | address errors | partly | all 1- and 2-bit differences; wider ones sampled |
| 20 | REQ-5-RESP | ECC read response | met | `fault` runs, SP-04 |
| 21 | REQ-4-RMW | RMW merge | met | `rand`, SP-09 (every strobe value), SP-10, both merge modes |
| 22 | REQ-4-TOUCH | untouched groups | partly | SP-07, SP-09; fault positions swept with one strobe pattern |
| 23 | REQ-4-UESKIP | UE skips the write-back | met | SP-02: first, middle, last beat, then clean bursts |
| 24 | REQ-2-AXI | AXI bursts | partly | random traffic and stability checks; no protocol checker |
| 25 | REQ-2-BANK | banks | met | 1, 2 and 4 banks with memory compare |
| 26 | REQ-2-FIFO | back-pressure, depths | met | depths 2, 4, 8, 16; AR queue 0 and 4 |
| 27 | REQ-3-RESET | reset | met | `rp_qm`, `rp_fast`, `rp_a2`; reset after a sticky alarm (SP-20) |
| 28 | REQ-11-GUARD | parameter guards | met | SP-22 |
| 29 | REQ-8-NOCYC | levels add no cycles | met | cycle comparison of the regression |
| 30 | REQ-TASK-COV | coverage above 90 % | met by measurement | section 5; the plan marks it `review`, and nobody approved it |

#### 4.0.4 Planned combined tests and what implemented them (R-246)

The first plan names tests that were not built under those names. This is the mapping.

| Planned test | Functions combined | Implemented by | State |
|---|---|---|---|
| `t_sram_err` | ECC response, UE skip, strobe groups, back-pressure, RMW, bursts | `fault` mode; SP-02, 04, 07 | run, PASS |
| `t_alarm_clean`, `t_axi_rand` | alarms, back-pressure, bursts, RMW, banks, strobes | `rand`, `pu_*`; SP-01, 03, 09, 10 | run, PASS |
| `t_inj_ecc_ue` | UE alarm, response, UE skip, alarms, reset | SP-02, 04, 20 | run, PASS |
| `t_sfi_l1`, `t_sfi_l2` | upsets during bursts, RMW, back-pressure | `sfault` | run, PASS (hand-picked sites, not a tool inventory) |
| `t_reset_mid` | reset, bursts, RMW, alarms | `rstphase` | run, PASS |
| `t_inj_compl`, `credit`, `ecc_dup`, `fifo`, `head`, `lockstep`, `rmw_state`, `wdog` | one mechanism under traffic | SP-11 to SP-19; `safety` | run, PASS |
| `t_ecc_errors`, `t_ecc_matrix` | ECC code | `tb_ecc.sv`, `tb_ecc_func.sv` | run, PASS |
| `t_sfi_qual` | classifier | old-RTL run and level-0 control | partly |
| `t_cfg_guard`, `t_cycle_equiv`, `t_cov_merge` | guards, cycles, coverage | SP-22, cycle comparison, `cov_merge.py` | run, PASS |

### 4.1 Regression runs (all configurations)

Icarus: `run_regress4.sh`, `results/regress.txt`. Verilator: `run_cov4.sh`, `results/cov/summary.txt`. BWE = SRAM has write strobes; L = safety level; NB = banks; FD = FIFO depth. Errors are 0 in every row. For `sfault` rows, "rounds" is the number of upsets and the CE / UE counts come from the injected faults.

| Run | Mode | Configuration | Rounds / seed | Icarus: result, checks | Verilator: result, checks | RMW beats | CE / UE |
|---|---|---|---|---|---|---|---|
| `qm_def` | rand | BWE=1, no ECC, L0 | 8 / 1 | PASS 127921 | PASS 151902 | 0 | 0 / 0 |
| `b0` | rand | BWE=0, no ECC, L0 | 8 / 2 | PASS 95325 | PASS 158400 | 1331 | 0 / 0 |
| `b0f` | rand | BWE=0, FAST, no ECC, L0 | 8 / 3 | PASS 135806 | PASS 136093 | 1992 | 0 / 0 |
| `b0_nb2` | rand | BWE=0, no ECC, L0, NB=2 | 8 / 4 | PASS 144436 | PASS 118805 | 2302 | 0 / 0 |
| `e32` | rand | BWE=0, ECC32, L0 | 8 / 5 | PASS 168553 | PASS 143442 | 1227 | 0 / 0 |
| `e32_f` | fault | BWE=0, ECC32, L0 | 8 / 6 | PASS 158831 | PASS 170045 | 4094 | 4504 / 3189 |
| `e8` | rand | BWE=1, ECC8, L0 | 8 / 7 | PASS 134989 | PASS 155702 | 0 | 0 / 0 |
| `e8_f` | fault | BWE=1, ECC8, L0 | 8 / 8 | PASS 162643 | PASS 174801 | 0 | 3975 / 2585 |
| `e16` | rand | BWE=1, ECC16, L0 | 8 / 9 | PASS 125354 | PASS 123390 | 1959 | 0 / 0 |
| `e32_nb2` | rand | BWE=0, ECC32, L0, NB=2 | 8 / 10 | PASS 118150 | PASS 161304 | 2010 | 0 / 0 |
| `asilB_e32` | rand | BWE=0, ECC32, L1 | 8 / 11 | PASS 123273 | PASS 102367 | 2127 | 0 / 0 |
| `asilB_e32_f` | fault | BWE=0, ECC32, L1 | 8 / 12 | PASS 180987 | PASS 182416 | 4093 | 4485 / 3296 |
| `asilB_e8` | rand | BWE=1, ECC8, L1 | 8 / 13 | PASS 132511 | PASS 148744 | 0 | 0 / 0 |
| `asilB_e8_f` | fault | BWE=1, ECC8, L1 | 8 / 14 | PASS 197943 | PASS 162375 | 0 | 4198 / 2509 |
| `asilD_e32` | rand | BWE=0, ECC32, L2 | 8 / 15 | PASS 143352 | PASS 153271 | 1421 | 0 / 0 |
| `asilD_e32_f` | fault | BWE=0, ECC32, L2 | 8 / 16 | PASS 173353 | PASS 161180 | 4177 | 4515 / 3407 |
| `asilD_e8` | rand | BWE=1, ECC8, L2 | 8 / 17 | PASS 143975 | PASS 132363 | 0 | 0 / 0 |
| `asilD_e8_f` | fault | BWE=1, ECC8, L2 | 8 / 18 | PASS 162190 | PASS 187184 | 0 | 4120 / 2507 |
| `asilD_nb2` | rand | BWE=0, ECC32, L2, NB=2 | 8 / 19 | PASS 159816 | PASS 120734 | 2312 | 0 / 0 |
| `asilD_fd2` | rand | BWE=0, ECC32, L2, FD=2 | 8 / 20 | PASS 134589 | PASS 126808 | 2473 | 0 / 0 |
| `perf_b0` | perf | BWE=0, no ECC, L0 | 1 / 21 | PASS 82451 | PASS 82035 | 1281 | 0 / 0 |
| `perf_b0f` | perf | BWE=0, FAST, no ECC, L0 | 1 / 22 | PASS 79932 | PASS 79741 | 1281 | 0 / 0 |
| `safety_a1` | safety | BWE=0, ECC32, L1 | 1 / 41 | PASS 235 | PASS 238 | 0 | 0 / 0 |
| `safety_a2` | safety | BWE=0, ECC32, L2 | 1 / 42 | PASS 397 | PASS 395 | 0 | 0 / 0 |
| `sfi_a2` | sfault | BWE=0, ECC32, L2 | 376 / 31 | PASS 833589 | - | 20633 | 10 / 2 |
| `rp_qm` | rstphase | BWE=0, no ECC, L0 | 4 / 61 | PASS 91820 | PASS 94619 | 2184 | 0 / 0 |
| `rp_fast` | rstphase | BWE=0, FAST, no ECC, L0 | 4 / 63 | PASS 68890 | PASS 68522 | 2205 | 0 / 0 |
| `rp_a2` | rstphase | BWE=0, ECC32, L2 | 4 / 62 | PASS 92836 | PASS 89906 | 2436 | 0 / 0 |
| `nb4_a2` | rand | BWE=0, ECC32, L2, NB=4 | 8 / 64 | PASS 101985 | PASS 151156 | 1821 | 0 / 0 |
| `fd4_a1` | rand | BWE=0, ECC32, L1, FD=4 | 8 / 65 | PASS 185730 | PASS 136490 | 2774 | 0 / 0 |
| `arq0_a0` | rand | BWE=0, no ECC, L0, no AR queue | 8 / 66 | PASS 144174 | PASS 115789 | 1815 | 0 / 0 |
| `arq0_a2` | rand | BWE=0, ECC32, L2, no AR queue | 8 / 67 | PASS 118255 | PASS 123133 | 3003 | 0 / 0 |
| `sfi_arq0` | sfault | BWE=0, ECC32, L2, no AR queue | 376 / 68 | PASS 758058 | - | 18121 | 12 / 3 |
| `safety_t17` | safety | BWE=0, ECC32, L2, TMO=17 | 1 / 69 | PASS 289 | - | 0 | 0 / 0 |
| `safety_t200` | safety | BWE=0, ECC32, L2, TMO=200 | 1 / 70 | PASS 705 | - | 0 | 0 / 0 |
| `trace_noecc` | rand | BWE=0, no ECC, L0 | 6 / 71 | PASS 114823 | - | 2217 | 0 / 0 |
| `trace_ecc_l0` | rand | BWE=0, ECC32, L0 | 6 / 71 | PASS 114823 | - | 2217 | 0 / 0 |
| `trace_ecc_l1` | rand | BWE=0, ECC32, L1 | 6 / 71 | PASS 114823 | - | 2217 | 0 / 0 |
| `trace_ecc_l2` | rand | BWE=0, ECC32, L2 | 6 / 71 | PASS 114823 | - | 2217 | 0 / 0 |
| `safety_a2g8` | safety | BWE=1, ECC8, L2 | 1 / 43 | - | PASS 399 | 0 | 0 / 0 |
| `sf_a0` | sfault | BWE=0, ECC32, L0 | 1504 / 31 | - | PASS 3341057 | 83647 | 36 / 18 |
| `sf_a1` | sfault | BWE=0, ECC32, L1 | 1504 / 31 | - | PASS 3341057 | 83647 | 36 / 18 |
| `sf_a2` | sfault | BWE=0, ECC32, L2 | 1504 / 31 | - | PASS 3341057 | 83647 | 36 / 18 |
| `sf_a1_g8` | sfault | BWE=1, ECC8, L1 | 1504 / 32 | - | PASS 3346100 | 0 | 37 / 30 |
| `sf_a2_g8` | sfault | BWE=1, ECC8, L2 | 1504 / 33 | - | PASS 3342235 | 0 | 39 / 27 |
| `sf_a1_nb2` | sfault | BWE=0, ECC32, L1, NB=2 | 1504 / 34 | - | PASS 3324758 | 84008 | 49 / 28 |
| `sf_a2_nb2` | sfault | BWE=0, ECC32, L2, NB=2 | 1504 / 35 | - | PASS 3342078 | 83929 | 52 / 25 |
| `pu_qm` | rand | BWE=0, no ECC, L0 | 4 / 51 | - | PASS 61198 | 1290 | 0 / 0 |
| `pu_a1` | rand | BWE=0, ECC32, L1 | 4 / 52 | - | PASS 110468 | 1114 | 0 / 0 |
| `pu_a2` | rand | BWE=0, ECC32, L2 | 4 / 53 | - | PASS 68448 | 1035 | 0 / 0 |
| `pu_a2g8` | rand | BWE=1, ECC8, L2 | 4 / 54 | - | PASS 52621 | 0 | 0 / 0 |
| `pu_a2_nb2` | rand | BWE=0, ECC32, L2, NB=2 | 4 / 55 | - | PASS 85670 | 1221 | 0 / 0 |
| `pu_a2_fd2` | rand | BWE=0, ECC32, L2, FD=2 | 4 / 56 | - | PASS 96296 | 486 | 0 / 0 |

In addition:

* **Cycle comparison** (`trace_*`): PASS, 26633 trace lines identical between no ECC and ECC at levels 0, 1 and 2.
* **ECC unit tests:** `tb_ecc.sv` 188 600 checks and `tb_ecc_func.sv` 121 192 checks, 0 errors, both run again in the Verilator campaign.
* **Random power-up** (`pu_*`, every uninitialised flop starts at a random value): 6 of 6 PASS, no alarm.

### 4.2 Fault injection (`sfault`)

One single-bit upset (a flop or one FIFO storage bit) per case at one of 47 sites, at a random cycle 3 to 90 after the start of concurrent read and write traffic, applied at the falling clock edge. *Dangerous* = wrong response, data, SRAM address, strobe or stored data, or a hang. *Detected* = an alarm after the injection. *Silent* = dangerous and not detected. An alarm before the injection fails the run (none occurred).

| Campaign | Level | Configuration | Seed | Injections | Dangerous | Detected | Silent |
|---|---|---|---|---|---|---|---|
| `sf_a0` | 0 | BWE=0, ECC32 | 31 | 1502 | 1138 | 18 | 1120 |
| `sf_a1` | 1 | BWE=0, ECC32 | 31 | 1502 | 1138 | 1138 | 0 |
| `sf_a1_g8` | 1 | BWE=1, ECC8 | 32 | 1440 | 1082 | 1082 | 0 |
| `sf_a1_nb2` | 1 | 2 banks, BWE=0, ECC32 | 34 | 1503 | 1147 | 1147 | 0 |
| `sf_a2` | 2 | BWE=0, ECC32 | 31 | 1502 | 1138 | 1138 | 0 |
| `sf_a2_g8` | 2 | BWE=1, ECC8 | 33 | 1440 | 1080 | 1080 | 0 |
| `sf_a2_nb2` | 2 | 2 banks, BWE=0, ECC32 | 35 | 1501 | 1129 | 1129 | 0 |

Per site (base configuration `BWE=0, ECC32`; the last three columns sum the six level-1 and level-2 campaigns):

| Site | L0 base: dangerous / detected | L1 base: dangerous / detected | L2 base: dangerous / detected | L1+L2, 6 campaigns: injected | dangerous | silent |
|---|---|---|---|---|---|---|
| `wfifo.mem` | 6 / 0 | 6 / 6 | 6 / 6 | 192 | 50 | 0 |
| `rfifo.mem` | 3 / 0 | 3 / 3 | 3 / 3 | 192 | 23 | 0 |
| `bfifo.mem` | 0 / 0 | 0 / 0 | 0 / 0 | 192 | 3 | 0 |
| `arq.mem` | 29 / 0 | 29 / 29 | 29 / 29 | 192 | 175 | 0 |
| `wfifo.wr_ptr` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `wfifo.rd_ptr` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `rfifo.wr_ptr` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 191 | 0 |
| `rfifo.rd_ptr` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `bfifo.wr_ptr` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `arq.rd_ptr` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `wfifo.empty` | 15 / 0 | 15 / 15 | 15 / 15 | 192 | 76 | 0 |
| `bfifo.full` | 30 / 0 | 30 / 30 | 30 / 30 | 192 | 177 | 0 |
| `axw.addr` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 184 | 0 |
| `axw.cnt` | 31 / 0 | 31 / 31 | 31 / 31 | 192 | 177 | 0 |
| `axw.fm` | 19 / 0 | 19 / 19 | 19 / 19 | 192 | 111 | 0 |
| `axw.id` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 191 | 0 |
| `axw.last` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `axw.hvalid` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `axr.addr` | 30 / 0 | 30 / 30 | 30 / 30 | 192 | 179 | 0 |
| `axr.cnt` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 180 | 0 |
| `axr.fm` | 18 / 0 | 18 / 18 | 18 / 18 | 192 | 101 | 0 |
| `axr.id` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `axr.last` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `axr.hvalid` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `arb.toggle` | 0 / 0 | 0 / 0 | 0 / 0 | 192 | 0 | 0 |
| `rmw.ph_rd` | 11 / 5 | 11 / 11 | 11 / 11 | 192 | 65 | 0 |
| `rmw.ph_wr` | 15 / 0 | 15 / 15 | 15 / 15 | 192 | 109 | 0 |
| `credit` | 1 / 0 | 1 / 1 | 1 / 1 | 192 | 26 | 0 |
| `rd_pending` | 32 / 13 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `rmw.reg_m` | 20 / 0 | 20 / 20 | 20 / 20 | 125 | 77 | 0 |
| `ue_acc` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `ret_achk` | 0 / 0 | 0 / 0 | 0 / 0 | 192 | 0 | 0 |
| `ret_id` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `ret_last` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `rfifo.empty` | 19 / 0 | 19 / 19 | 19 / 19 | 192 | 89 | 0 |
| `wfifo.full` | 14 / 0 | 14 / 14 | 14 / 14 | 192 | 62 | 0 |
| `bfifo.rd_ptr` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `bfifo.empty` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 182 | 0 |
| `arq.wr_ptr` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `arq.empty` | 31 / 0 | 31 / 31 | 31 / 31 | 192 | 182 | 0 |
| `arq.full` | 26 / 0 | 26 / 26 | 26 / 26 | 192 | 149 | 0 |
| `rfifo.full` | 21 / 0 | 21 / 21 | 21 / 21 | 192 | 124 | 0 |
| `axw.err` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `axr.err` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `ret_err` | 32 / 0 | 32 / 32 | 32 / 32 | 192 | 192 | 0 |
| `ret_bank` | 0 / 0 | 0 / 0 | 0 / 0 | 192 | 60 | 0 |
| `rmw_bad` | 31 / 0 | 31 / 31 | 31 / 31 | 123 | 123 | 0 |

* Sites with no dangerous case in the level-1 and level-2 campaigns (`arb.toggle`, `ret_achk`) are **not shown to be protected**, only harmless in this workload.
* 0 silent in about 3 300 dangerous injections per level bounds the silent fraction of **this population** at about 0.1 % (95 %, rule of three). It says nothing about state outside the list.
* The sites are chosen by hand and are not every flop: checker flops, parity and complement copies and shadows are not among them (SP-11 to SP-17 flip many of those, not all).
* The campaign was written by the same author as the checks it measures.
* In the specification campaign too, no upset that caused a wrong result went without an alarm.

### 4.3 Failures and quarantined tests

No test is quarantined and no obligation fails on the current RTL. SP-13 and SP-17 **failed** at level 2 before F28, with both sets of expected values:

| Obligation | Observed before F28 (level 2, 5 builds) | Harm observed | Resolution | Now |
|---|---|---|---|---|
| SP-13 `HEAD_STATE` | 32 of 800 upsets raised parity bit 2 but not lockstep bit 6: the read or write **beat counter** while the head was on its last beat | none | RTL: the counter is in the head compare (F28) | 0 of 800 missed |
| SP-17 `SHADOW_HEAD` | 30 of 920 upsets of the **shadow** beat counter on the last beat raised no alarm | none (the shadow drives no function) | same | 0 of 920 missed |
| SP-17 `SHADOW_CTRL` | 5 of 180 upsets of the shadow arbiter toggle raised no alarm; no cycle with competing requests followed | none | testbench: counted as never used, no RTL change (19.3) | 5 of 180 not exercised |

The third row rests on the sentence of the plan that an injection into state never used again is "NOT EXERCISED", not PASS. The classification was added after the result was known. Both resolutions were proposed by the author and asked for by the user on 2026-12-08. The expected values were not changed.

### 4.4 Failure analysis (every failure seen)

Failures that led to a numbered fix are in section 11. These are the observations of the verification work after the first release:

| Observation | Root cause | Class | Action |
|---|---|---|---|
| Published fault figures could not be reproduced | testbench defects | testbench | F21, F22, F23; section 4.7 |
| Silent upsets in `ret_id`, `ret_last`, `ret_err`, `reg_m`, `rmw_bad` | no check in the RTL | design | F19 |
| Silent upsets of `ph_rd`, `ph_wr` at level 1 | no check against a legal-state flip | design | F20 |
| 27 cases with an alarm before injection at level 2 | lockstep compared resetless payload of an invalid head | design | F26 |
| `o_safe_src` bits 1 and 6 unknown with no AR queue | undriven checker nets | design | F27 |
| SP-13, SP-17 failed at level 2 | beat counter not compared; toggle never used again | design and testbench | F28; `never_used` class |
| Mutants m16, m17 survived | detection flag carried between cases | testbench | F23 |
| `WD-1` failed | `o_safe_src` unknown after power-up | design (bit 6), simulation artefact (bit 7) | F26; expectation changed (19.3) |
| Forced-copy test had no effect | forced net collapsed with the source net | testbench | force moved to the copy's output |
| SP-15 failed: OKAY response before the alarm | time of an earlier B handshake captured | testbench | capture restarted before the burst |
| False UE and data errors with 64-bit data | model memory too small; SP-10 regions overlapped | testbench | sized by data width |
| SP-14 failed with byte code words on a strobed macro | that build has no RMW | testbench | reported N/A (19.3) |
| Plan stimulus missing (FIFO empty / full, idle head, forced signals, long stalls) | testbench incomplete | testbench | added |

### 4.5 Review and feedback log

| Date | Reviewer | Scope | Result |
|---|---|---|---|
| 2026-12-26 | Repository owner | The verification | Reviewed; integrity hold lifted. No separate review minutes |

### 4.6 Testcase quality, priority waveforms, engineer review

"Detects" means that a defect planted on purpose made the test fail.

| Test group | Purpose | Detects (evidence) | Quality | Waveform | Engineer review |
|---|---|---|---|---|---|
| `rand` | data, response and access correctness; no false alarm | m01, m03, m05, m07, m10 to m14, m20, m21 | effective | none | none |
| `fault` | ECC correction, reporting, RMW over bad words | m02, m04, m06, m08, m09 | effective | none | none |
| `sfault` | detection of upsets in state | m15 to m19; old RTL gives silent cases | effective | none | none |
| `spec` | obligations written from the specification | RTL before F28 fails SP-13 and SP-17 | effective | none | none |
| `perf` | latency and throughput | none planted | not assessed | none | none |
| `safety` | watchdog, ECC-copy compare | none planted | not assessed | none | none |
| `rstphase` | reset inside an RMW | none planted | not assessed | none | none |
| `tb_ecc`, `tb_ecc_func` | properties of the code | none planted on their own | not assessed | none | none |
| cycle comparison | ECC and safety add no cycles | none planted | not assessed | none | none |

"Effective" states only that at least one planted defect was caught. The five required checks per test (R-286), the testcase headers and the ten priority waveforms (R-283) were not produced.

### 4.7 False-PASS integrity incident (R-285)

| Field | Content |
|---|---|
| False claim | PR #1 published "level 1: 155/155, level 2: 155/155 and 148/148 dangerous injections detected, silent 0". **That was false.** This is a misleading AI verification result and an integrity failure |
| Found by | a second review and mutants that survived |
| Root causes | (1) upsets applied at the sampling edge, racing the flops (F21); (2) stored SRAM data never compared (F22); (3) the detection flag of one case counted for the next (F23) |
| What it hid | five registers with no check (F19), two phase flags (F20) and a false alarm after reset (F26) |
| Retracted | the figures above, in `DESIGN.md`, `BUG_FIX_REPORT.md` and `README.md`. The commit message of `fe5a9ee` and the text of PR #1 still carry them (history not rewritten) |
| Preserved evidence | `results/sfault_final_*.log` (original, invalid); `sim/runs/diag_20261207/`; `sim/runs/qual_20261207/` |
| Corrective action | testbench repaired, RTL fixed, every campaign repeated |
| Diagnosis on the PR #1 RTL | injection between edges, 288 upsets per run, seeds 31 to 35: 6 to 10 silent per run, all in `ret_id` and `ret_last`. The race of cause (3) was still present then, so these are lower bounds |
| Disposition | **Closed on 2026-12-26.** Reviewed by the repository owner, who lifted the hold. Record: `sim/INTEGRITY_HOLD.md` |

## 5. Coverage and mutation

### 5.1 Code coverage

Verilator, union by RTL source point over all configurations; no exclusion. The specification campaign collects no coverage and does not count here.

| Metric | Without the runs that inject or force faults | All runs | Goal |
|---|---|---|---|
| Line | 97 / 98 = **99.0 %** | 98 / 98 = 100 % | above 90 %, met |
| Branch | 108 / 110 = **98.2 %** | 110 / 110 = 100 % | above 90 %, met |
| Toggle | 8577 / 8958 = **95.7 %** | 8771 / 8958 = 97.9 % | above 90 %, met |
| Functional | not measured | | |
| Assertion | none used | | |

Per file, without fault runs:

| RTL file | Branch | Line | Toggle |
|---|---|---|---|
| `VLSIT_CELL_INV.sv` | - | - | 4/4 (100.0%) |
| `m_vlsi_arbiter.sv` | 2/2 (100.0%) | 2/2 (100.0%) | 14/14 (100.0%) |
| `m_vlsi_axbeat.sv` | 10/10 (100.0%) | 15/15 (100.0%) | 794/812 (97.8%) |
| `m_vlsi_axi4_sram.sv` | 8/8 (100.0%) | 9/9 (100.0%) | 2539/2650 (95.8%) |
| `m_vlsi_axi_fifopack.sv` | 2/2 (100.0%) | 2/2 (100.0%) | 742/746 (99.5%) |
| `m_vlsi_bank_arb.sv` | - | - | 176/176 (100.0%) |
| `m_vlsi_ecc_achk.sv` | - | 2/2 (100.0%) | 38/40 (95.0%) |
| `m_vlsi_ecc_dec.sv` | - | 5/5 (100.0%) | 462/464 (99.6%) |
| `m_vlsi_ecc_enc.sv` | - | 2/2 (100.0%) | 158/160 (98.8%) |
| `m_vlsi_ecc_func.svh` | 6/6 (100.0%) | 14/14 (100.0%) | - |
| `m_vlsi_fifo.sv` | 28/28 (100.0%) | 15/15 (100.0%) | 1248/1308 (95.4%) |
| `m_vlsi_rmw_ctl.sv` | 6/6 (100.0%) | 2/2 (100.0%) | 26/26 (100.0%) |
| `m_vlsi_safe_mon.sv` | 6/8 (75.0%) | 6/7 (85.7%) | 53/118 (44.9%) |
| `m_vlsi_sram_ctrl.sv` | 40/40 (100.0%) | 23/23 (100.0%) | 2323/2440 (95.2%) |

Read these with two cautions. Without `tb_ecc_func.sv` line coverage is **88.8 %**: the code-matrix functions run only at elaboration inside the RTL. `pu_*` runs collect no coverage.

History: line 88.3 %, branch 92.0 %, toggle 95.3 % on 2026-12-07 (7514 toggle points); toggle points then grew with added configurations (7952, 8878) and with the beat-count signals of F28 (8958).

### 5.2 Uncovered

Line and branch: the watchdog time-out in `m_vlsi_safe_mon.sv`, reached only with a force. Toggle: `m_vlsi_safe_mon.sv` is lowest (watchdog counter bits and sticky source bits); every other file is at 95 % or more.

### 5.3 Mutation test (`run_mutants4.sh`, Icarus)

| Mutant | Injected defect | Caught by mode | Verdict |
|---|---|---|---|
| `m01_merge_strobe_inverted` | RMW merge strobe inverted | rand | killed |
| `m02_ecc_no_correction` | ECC correction removed | fault | killed |
| `m03_ue_flags_clean_word` | clean word flagged uncorrectable | rand | killed |
| `m04_ue_acc_never_set` | burst UE accumulator never set | fault | killed |
| `m05_fifo_empty_stuck_low` | FIFO empty flag stuck low | rand | killed |
| `m06_rmw_no_write_skip` | RMW writes back over a bad word | fault | killed |
| `m07_credit_check_false_alarm` | credit check raises falsely | rand | killed |
| `m08_encoder_ignores_address` | encoder ignores the address | fault | killed |
| `m09_ue_not_reported` | UE not reported | fault | killed |
| `m10_fifo_full_stuck_low` | FIFO full flag stuck low | rand | killed |
| `m11_shadow_decoder_wrong_addr` | shadow decoder given a wrong address | rand | killed |
| `m12_lockstep_shadow_stalled` | lockstep shadow stalled | rand | killed |
| `m13_hvalid_copy_wrong_set` | `hvalid` copy set wrongly | rand | killed |
| `m14_fifo_ptr_parity_wrong` | FIFO pointer parity wrong | rand | killed |
| `m15_return_tag_check_removed` | return-tag check removed (F19) | sfault | killed |
| `m16_rmw_copy_compare_removed` | RMW copy compare removed (F19) | sfault | killed |
| `m17_return_bank_check_removed` | return-bank check removed (F19) | sfault | killed |
| `m18_return_alarm_not_connected` | return-path alarm not connected (F19) | sfault | killed |
| `m19_rmw_phase_copy_removed` | RMW phase copy removed (F20) | sfault | killed |
| `m20_lockstep_compare_unqualified` | lockstep compare not qualified by valid (F26) | rand | killed |
| `m21_arq0_checker_bits_floating` | AR-queue checker nets floating (F27) | rand | killed |

21 of 21 killed. 4 of 4 control runs (unchanged RTL under the same targeted fault campaigns) pass, so those kills come from the removed check. **No mutant removes the compare added by F28.**

## 6. Exclusions

None.

## 7. Waivers

None.

## 8. Protocol deviations

Not assessed against the AXI4 standard (no protocol checker). Known behaviour differences stated by the design: a burst crossing 4 KB wraps inside the page; a WRAP burst with an illegal length behaves differently from 3RD.

## 9. VIP creation or update

None. The project-local testbench was extended: stored-data compare, falling-edge injection, `safety`, `rstphase` and `spec` modes, SRAM port monitor, strict alarm monitors, handshake trace, 64-bit data and no-AR-queue builds.

## 10. Force report

All forces are in the testbench, exist only in the named test and are released inside it.

| Signal | Reason | Rejected alternative | Scope and duration |
|---|---|---|---|
| `g_mon.u_safe_mon.i_progress`, `i_req` | a healthy arbiter never starves | upset of arbiter state (no lasting stall) | `safety` WD-1..7 |
| `u_arbiter.o_arb_sel`, `o_arb_write_en` (grant off) | same | same | SP-19, SP-20; limit ± 8 cycles |
| `u_arbiter.o_arb_sel`, `o_arb_write_en`, `u_rmw_ctl.o_busy` (inverted) | one main control signal must differ | upset of the flop behind it (covered by `sfault`) | SP-17 record-only part; one cycle |
| `u_sram_ctrl.g_enc.g_dup.g_grp[0].u_enc_s.o_chk` | the two encoders get the same inputs | forcing the copy's input (collapsed with the main net) | `safety` DUPE; a few cycles |
| `u_sram_ctrl.g_dec.g_dup.g_grp[0].u_dec_s.i_chk` | same for the decoders | stored-data fault (hits both copies) | `safety` DUPD; a few cycles |
| `g_enc.g_grp[0].u_enc.o_chk`, `g_dec.g_grp[0].u_dec.o_data / o_sbe / o_ue` and the copies' outputs | plan SP-18 | stored-data fault | SP-18; one cycle |

## 11. Bugs and fixes

Every defect found since the IP was derived from 3RD. Details per fix: `doc/BUG_FIX_REPORT.md`.

| ID | Class | Symptom | Fix | Found by / proven by |
|---|---|---|---|---|
| F1 | function | partial write re-encoded untouched ECC words, hiding their error | strobe only for touched groups | `fault` / mutant m06 |
| F2 | function | partial write over an uncorrectable word produced valid-looking data | skip the write-back, answer SLVERR | `fault` / m04, m06, m09 |
| F3 | function | RMW read counted as a read issue; port conflict | separate `rmw_start`; block reads | credit monitor / every run |
| F4 | tooling | check-bit loop too slow to elaborate | closed form | simulation |
| F5 | timing | paths of 19 to 24 levels | restructured (section 21) | `ltp` |
| F6 | safety gap | UE accumulator unprotected | complement copy | `sfault` |
| F7 | safety gap | FIFO pointer and flag upsets silent at level 1 | pointer parity, flag check, head parity | `sfault` |
| F8 | timing | duplicated-decoder compare above 18 levels | registered difference; code words ≤ 32 at levels 1, 2 | `ltp` |
| F9 | testbench | no multi-beat RMW with faults: m04 survived | test step added | mutation |
| F10 | testbench | ECC test used the old decoder port | new `tb_ecc.sv` | review |
| F11 | function | FAST mode did not elaborate in Icarus | driver in that generate branch | regression / `b0f` |
| F12 | testbench | checks fired by design under injection | disabled there (19.2) | bring-up |
| F13 | safety gap | read `hvalid` unprotected | complement copy | `sfault` / m13 |
| F14 | timing | arbitration to `o_safe_flt` 19 levels | watchdog inputs registered | `ltp` |
| F15 | safety / synthesis | complement copies removable by synthesis | explicit `VLSIT_CELL_INV` cells | review of the owner's requirement |
| F16 | timing | 19 levels with the inverter cells | parity and XOR trees restructured | `ltp` |
| F17 | testbench | two mutants silently not applied | patterns updated; reported as not applied | mutation output |
| F18 | scope | 64-bit data at levels 1, 2 not within 18 levels | **restricted**: rejected at time 0 (not a structural fix) | `ltp` / SP-22 |
| F19 | safety gap, escaped to `main` | five registers with no check: wrong RID / RLAST / RRESP or wrong stored data | tag and bank parity, complement copies | repaired `sfault` / m15 to m18 |
| F20 | safety gap | RMW phase flags silent at level 1 | complement copies | `sfault` / m19 |
| F21 | testbench, false PASS | injection raced the flops | falling-edge injection | review / old-RTL run |
| F22 | testbench, false PASS | stored data never compared | memory compare after each run | review / old-RTL run |
| F23 | testbench, false PASS | detection flag carried between cases | one owner of the flag | m16, m17 survived before |
| F24 | testbench gap | watchdog and ECC-copy alarm never raised | `safety` tests with force | toggle coverage |
| F25 | model | zero-width select rejected by Verilator | width kept ≥ 1 | build |
| F26 | design, escaped to `main` | **false safety fault after reset** at level 2 | compare payload only while valid | repaired `sfault` / `pu_*`, m20 |
| F27 | design | safety outputs undriven without an AR queue | tie to 0 | specification campaign / `arq0_*`, m21 |
| F28 | safety gap, was in `main` until PR #3 | beat-counter upset on the last beat passed the lockstep compare; no wrong result seen | counter added to the compare | SP-13, SP-17 (fail without it); no mutant |

Two further flow defects: a duplicated generate name broke every ECC compile (renamed), and runs started before the last RTL edit had written into the same result file (all runs repeated).

## 12. AI provenance

All code, documents and analysis: Claude (Sonnet 5.5).

* **Expected set A and its plan** (`spec_testplan.md`, `spec_expected.md`, `spec_expected.svh`): an agent that opened one file, `00_plan/spec_extract.md`. Its context held a memory-index line reading "project notes" and the working-directory path, no design fact. SHA-256 (first 16 digits): plan `10812db89142a739`, values `b89037233da10e29`, extract `06eb12f630c3eb5b`, basis as delivered `b492c421d70c2359` (two local paths shortened in the repository).
* **Limits of that independence:** the extract was prepared by the main author from sections the RTL author had partly written; it restates the watchdog limit loosely and leaves out section 6.2 and internal names. An earlier agent was discarded because its context said which signals were unprotected.
* **Expected set B** (`spec_b_testplan.md`, `spec_b_basis.md`, `spec_expected_b.svh`): another agent that opened one file, `DESIGN.md` sections 2 to 6 verbatim as before F28 (`spec_b_input.md`). Its context held a memory line saying that safety bugs had been found in this design, naming no mechanism or value (quoted in `spec_b_basis.md` section 4). SHA-256: values `04aa5c2d6dd42d23`, plan `1f4c3b5d80419401`, input `aaf2ecd2790f5729`, basis as delivered `98619d0f4435f2fa` (two local paths changed).
* **Testbench code**, including where and when each upset is applied: the main author, with the RTL in view.
* **First plan** (`verification_plan.md`, `requirements.txt`, `vplan.csv`): a separate agent given `DESIGN.md` and `README.md`, with one RTL-derived line in its context. Not treated as independent.

## 13. Residual risk and sign-off

### 13.1 Residual risk

| Risk | Impact | Mitigation available |
|---|---|---|
| State never injected: checker flops of the return path and head parity bits, copies of the head error flags and of the R-FIFO late bit, shadow flip mask, watchdog counter, monitor register | a fault there may disable a check unnoticed | tool-exported site inventory |
| Detection latency unknown | an alarm may rise after wrong data has left the interface | latency analysis |
| Multi-point, latent, common-cause and combinational faults not modelled | safety metrics unknown | FMEDA on the netlist |
| Watchdog does not report a master holding RREADY, BREADY or WVALID low; the specification does not say whether it should | a hang outside the bridge is not flagged | decide (13.4) |
| Back-end may remove `VLSIT_CELL_INV` copies or merge shadows | mechanisms silently lost | netlist check |
| 2-bank safety configurations: 19 logic levels in the flat estimate (budget 18) | timing may fail | STA |
| F28 has no mutant | a later edit could drop the compare without the regression noticing (the specification campaign would) | add a mutant |
| Shadow-arbiter toggle upset that no later arbitration uses is not reported | none observed | accept or change |
| At level 2, `o_safe_flt` is unknown after reset in 4-state simulation (18 cycles in the level-2 performance run) | noise in gate-level simulation | initialise, or mask in the testbench |
| Level 0 has no protection beyond ECC (1.6 % of dangerous upsets detected) | by design | use level 1 or 2 |
| Sticky flag has no clear input; no self-test of watchdog and credit checks | integration limitation | add at integration |

### 13.2 Open items

| Item | Blocking sign-off |
|---|---|
| Review of the verification (R-285) | no: done by the repository owner on 2026-12-26 |
| Review of testcases and waveforms (R-284); no waveforms were produced | yes |
| Approval of the testbench changes of 19.3 and of the gates | yes |
| Obligations marked partly (4.0.3) and stimulus gaps (4.0.2) | yes |
| STA, CDC / RDC, gate level | yes |
| `dv_spec.md`, waveforms, testcase headers, formal proofs | yes, by the project rules |
| Specification questions (13.4) | those marked open |

### 13.3 Sign-off

None. The integrity hold was lifted on 2026-12-26; the other items of 13.2 still block a sign-off.

### 13.4 Specification questions for the engineer

Merged from the three authoring agents (`verification_plan.md` Q01 to Q15, `spec_expected.md`, `spec_b_basis.md`).

| # | Question | Current handling | State |
|---|---|---|---|
| 1 | By when must a fault be detected? | any time before the end of the run | open |
| 2 | Which source bit reports the head-valid and error copies, the pointer shadows and the shadow credit counter? | tests accept either plausible bit | open |
| 3 | Which are the 16 control outputs compared by the lockstep? | head fields are now listed in `DESIGN.md` section 6.1; the outputs are not | open |
| 4 | Watchdog: what are "request" and "progress"; may AXI back-pressure fire it; exact firing cycle? | recorded only; back-pressure does not fire it | open |
| 5 | `DESIGN.md` section 4 reads two ways for byte code words on a macro without strobe | tests require unstrobed bytes to be preserved | open (text) |
| 6 | Uncorrectable code word that is not strobed, with several code words per SRAM word | not tested | open |
| 7 | 4 KB crossing, illegal WRAP length, unaligned and exclusive accesses; ordering; AXI4 revision | partly stated in the design limits | open |
| 8 | Which address bits select the bank; which bank counts are legal? | 1, 2 and 4 banks tested | open |
| 9 | Legal parameter ranges; behaviour of other illegal combinations | safety guards and FAST with ECC rejected | open |
| 10 | Address differences of 3 or more bits; uninitialised words | `DESIGN.md` section 5 now states the limited guarantee | text updated, not confirmed |
| 11 | Does the flag rise with the source bit; is level 0 silent? | flag one cycle later (`DESIGN.md` section 7); level 0 silent (SP-21) | text and test, not confirmed |
| 12 | Is a qualified AXI4 VIP available? | none searched | open |

## 14. Evidence files

All paths relative to `AXI_SRAM_4TH/`. "Measured on" says which RTL produced the file.

| File | Content | Measured on | Git blob |
|---|---|---|---|
| `verification/results/regress.txt` | Icarus regression, 39 runs and the cycle comparison | 801bb95 (F28) | dd143183880e |
| `verification/results/mutants.txt` | mutation test | 801bb95 (F28) | 00e275b4909e |
| `verification/results/cov/summary.txt` | Verilator coverage campaign, 47 runs | 801bb95 (F28); text equal to the previous campaign | 7fb36cc4aaad |
| `verification/results/cov/coverage.txt` | merged code coverage | 801bb95 (F28) | 32118b1a825f |
| `verification/results/cov/sf_a1.sites.txt` | per-site fault table (one of seven) | 801bb95 (F28); text equal to the previous campaign | 1e952ff36ec3 |
| `verification/results/spec/summary.txt` | specification campaign, expected set A | 801bb95 (F28) | 01c59ab3df57 |
| `verification/results/spec_b/summary.txt` | specification campaign, expected set B | 801bb95 (F28) | 01c59ab3df57 |
| `verification/results/perf_qm_b0.log` | latency and throughput | 801bb95 (re-measured for this report) | fd9ce3cc500e |
| `verification/results/perf_qm_b0f.log` | same, FAST RMW | 801bb95 (re-measured for this report) | e4fe29eb481d |
| `verification/results/perf_asilD.log` | same, level 2 | 801bb95 (re-measured for this report) | 19414fe148c5 |
| `verification/results/tb_ecc.log` | ECC unit test statistics | fe5a9ee; ECC RTL and test unchanged since | e39b08d4f237 |
| `verification/results/3rd_regress.txt` | AXI_SRAM_3RD regression | fe5a9ee (3RD unchanged since) | 9b80821bef08 |
| `verification/results/sfault_final_asil1.log` | **INVALID** first fault campaign (one of four) | fe5a9ee; history only | 9e41c0f570e7 |
| `sim/runs/diag_20261207/neg.txt` | diagnosis of the false figures | PR #1 RTL | f3ab57373e93 |
| `sim/runs/qual_20261207/old_rtl_fe5a9ee_level1.sites.txt` | repaired testbench on the PR #1 RTL | PR #1 RTL | 9dd12242e6ea |

Source blobs (`git hash-object`, first 12 digits) of the RTL and of the verification code:

| File | Blob | File | Blob |
|---|---|---|---|
| VLSIT_CELL_INV.sv | 36f0f0ef2284 | m_vlsi_arbiter.sv | eabd2c7569bc |
| m_vlsi_axbeat.sv | db5669e2863c | m_vlsi_axi4_sram.sv | e585273a5ab8 |
| m_vlsi_axi_fifopack.sv | 615bd4ed7392 | m_vlsi_bank_arb.sv | 1b0f25a215e5 |
| m_vlsi_ecc_achk.sv | 58092d8127ae | m_vlsi_ecc_dec.sv | a850f2d4f4ef |
| m_vlsi_ecc_enc.sv | 9fd920b91791 | m_vlsi_ecc_func.svh | be14341ca5cf |
| m_vlsi_fifo.sv | 812db80577d4 | m_vlsi_rmw_ctl.sv | 5c3d62483f78 |
| m_vlsi_safe_mon.sv | f00b84a5ba90 | m_vlsi_sram_ctrl.sv | c1afbdb78c4c |
| cov_merge.py | f88ac49cc6b3 | m_vlsi_sram4_iv.sv | e409ed5f117a |
| run4.sh | ce841bb96429 | run_cov4.sh | 6f1e4266973e |
| run_mutants4.sh | 72cbcb053698 | run_regress4.sh | 9b7f4d1d2275 |
| run_spec.sh | 42430435b8e4 | run_spec1.sh | 8e055b9f0a6f |
| spec_expected.svh | fb2dd2f6c8a9 | spec_expected_b.svh | 00ac06284398 |
| tb_axi_sram4.sv | 9fbd53e79f1f | tb_ecc.sv | 9cf738fb51f0 |
| tb_ecc_func.sv | 4e611a702b29 | tb_spec_inject.svh | 3b8f90c7ffe6 |
| tb_spec_tests.svh | f2fdda380c4e |  |  |

## 15. Measured closure and reference models

| Verdict | Result |
|---|---|
| Plan validation | pass (`vlsit_verify_plan.py check`, 30 rows) |
| Artifact validation | not run (no evidence manifests) |
| Measured closure | not run (no closure contract) |
| Human sign-off | none |

Reference values come from the scoreboard memory, from the code-matrix properties computed in `tb_ecc_func.sv`, and from the two expected-value files. No separate C or Python reference model exists.

## 16. Why the passes can be believed, and how far

* The testbench was run against the RTL it had wrongly passed: 160 silent upsets at level 1, 147 at level 2, 27 early alarms.
* The RTL before F28 fails SP-13 and SP-17 under the specification campaign, with both sets of expected values.
* Mutants m15 to m21 remove or disconnect each later check, qualification or tie-off; all are killed and the controls pass.
* Every alarm trial of the specification campaign first runs the same traffic without the upset and requires no alarm.
* Limit: the same author wrote the RTL fixes and the testbench; the closure and evidence scripts of the method were not run.

## 17. Replay

From `AXI_SRAM_4TH/verification/`, in Git Bash, one script at a time:

```sh
./run_regress4.sh        # 39 Icarus runs and the cycle comparison -> results/regress.txt
./run_mutants4.sh        # mutants and controls (Icarus)           -> results/mutants.txt
./run_cov4.sh            # coverage and fault campaigns (Verilator, C++ compiler) -> results/cov/
./run_spec.sh            # specification campaign, set A           -> results/spec/
EXPSET=b ./run_spec.sh   # specification campaign, set B           -> results/spec_b/
```

One run: `./run4.sh t1 rand 10 7 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2`. One obligation: `PLUS=+SP=13 ./run_spec1.sh s2 spec 1 7 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2`. Tool paths can be set with `VERILATOR_ROOT`, `CXX_BIN`, `PYTHON`. Seeds are in the scripts. Builds and the logs of passing runs are deleted after each run (`KEEP=1` keeps them). The Verilator runners stop when less than 3 GB of disk is free. Cold replay from a fresh copy was not run.

## 18. Reusable generation

No testcase or environment generator was produced.

## 19. Strategy records

### 19.1 Method allocation (first plan)

Planned: simulation for 25 obligations, formal plus simulation for 4 (OB-05, 07, 08, 12), review for 1 (OB-30). Executed: simulation only.

### 19.2 Disabled checkers

During injection (`sfault`, specification alarm trials and forces): read-credit invariant, "no alarm" checks, unknown-source check, abort on many errors (all expected to fire). In `fault`: SRAM address monitor, memory compare and safety-flag check. Record-only reads of the specification campaign suppress scoreboard error lines.

### 19.3 Testbench changes after a result (need approval)

| Change | Why | Effect |
|---|---|---|
| `WD-1` "all sources 0" → "no source reads 1" | failed on X after power-up | weaker; later tightened to "bits 6..0 are 0, bit 7 not 1" |
| Mutants m15 to m19 run on the sites their check protects, with other case counts | m16 and m17 survived the broad campaign | targeted; unchanged RTL passes the same runs |
| Detection flag sampled by one process at the falling edge; alarm before injection fails the run | F23 | stronger |
| Unknown `o_safe_src[6:0]` is an error | F26 | stronger |
| Stored SRAM data compared after every run | F22 | stronger |
| SP-14: merge classes N/A in builds without RMW | state never used there | removes a FAIL; no expected value changed |
| SP-15 directed cases also allow source bit 0 | the case plants an uncorrectable word itself | wider allowed set in two cases; set before the final campaign |
| Targeted injection times for FIFO fill states and idle head | random timing missed them | stronger |
| SP-17: shadow-arbiter toggle upset with no later competing requests counted as `never_used` | the state is never used | removes 5 missed cases of 180; asked for by the user (2026-12-08), no engineer approval |

## 20. Performance

`perf` mode, 1 bank, FIFO depth 8, 32-bit. Measured on the current RTL with Icarus; the last column is the 3RD baseline for comparison. "RW" and "W" rows show total beats per cycle.

| Scenario | No ECC, registered RMW | Level 2, ECC32, registered RMW | No ECC, FAST RMW | AXI_SRAM_3RD (2026-12-05) |
|---|---|---|---|---|
| single write latency (AWVALID->BVALID) | 3 cycles | 3 cycles | 3 cycles | 3 cycles |
| single read  latency (ARVALID->RVALID) | 5 cycles | 5 cycles | 5 cycles | 5 cycles |
| W  256 x 1-beat INCR | 0.988 beat/cycle | 0.988 beat/cycle | 0.988 beat/cycle | 0.988 beat/cycle |
| W  64 x 16-beat INCR | 0.997 beat/cycle | 0.997 beat/cycle | 0.997 beat/cycle | 0.997 beat/cycle |
| W  4 x 256-beat INCR | 0.997 beat/cycle | 0.997 beat/cycle | 0.997 beat/cycle | 0.997 beat/cycle |
| R  256 x 1-beat INCR | 0.981 beat/cycle | 0.981 beat/cycle | 0.981 beat/cycle | 0.981 beat/cycle |
| R  64 x 16-beat INCR | 0.995 beat/cycle | 0.995 beat/cycle | 0.995 beat/cycle | 0.995 beat/cycle |
| R  4 x 256-beat INCR | 0.995 beat/cycle | 0.995 beat/cycle | 0.995 beat/cycle | 0.995 beat/cycle |
| RW 32 x 16-beat each, disjoint | 0.996 beat/cycle | 0.996 beat/cycle | 0.996 beat/cycle | 0.996 beat/cycle |
| RW 128 x 1-beat each, disjoint | 0.985 beat/cycle | 0.985 beat/cycle | 0.985 beat/cycle | 0.985 beat/cycle |
| RW 32 x 16-beat, +1 word offset | 0.996 beat/cycle | 0.996 beat/cycle | 0.996 beat/cycle | 0.996 beat/cycle |
| R  64 x 16-beat, RREADY 50% | 0.500 beat/cycle | 0.500 beat/cycle | 0.504 beat/cycle | 0.504 beat/cycle |
| R  64 x 1-beat, RREADY 10% | 0.104 beat/cycle | 0.104 beat/cycle | 0.137 beat/cycle | 0.073 beat/cycle |
| R  32 x 16-beat, RREADY 10% | 0.097 beat/cycle | 0.097 beat/cycle | 0.105 beat/cycle | 0.098 beat/cycle |
| R  4 x 256-beat, RREADY 10% | 0.099 beat/cycle | 0.099 beat/cycle | 0.101 beat/cycle | 0.100 beat/cycle |
| W  256 x 1-beat, BREADY 50% | 0.505 beat/cycle | 0.505 beat/cycle | 0.513 beat/cycle | 0.484 beat/cycle |
| W  256 x 1-beat partial strobe | 0.332 beat/cycle | 0.332 beat/cycle | 0.497 beat/cycle | - |
| W  32 x 16-beat partial strobe | 0.333 beat/cycle | 0.333 beat/cycle | 0.499 beat/cycle | - |
| RW 32 x 16-beat, writes partial | 0.570 beat/cycle | 0.570 beat/cycle | 0.665 beat/cycle | - |
| single partial write latency (AWVALID->BVALID) | 5 cycles | 5 cycles | 4 cycles | - |

The level-2 column equals the unprotected column in every row: ECC and the safety mechanisms add no cycles. A single-port macro needs a read and a write per partial beat, so 2 cycles per partial beat is the lower bound, which FAST reaches.

## 21. Logic depth and area (estimate, not STA)

Requirement: no path above 18 logic levels. Method: yosys `synth -flatten -noshare`, `abc` with 2-input gates and MUX, then `ltp -noff`; "kept" keeps shadow and inverter instances as modules. The estimate moves by about 2 levels between netlists. The raw yosys logs are **not retained** in the repository. Measured during the PR #2 work, before F28.

| Configuration | Flat | Kept | Flops | Gates | Cells |
|---|---|---|---|---|---|
| default (strobes, no ECC, L0) | 14 | 14 | 996 | 1428 | 2424 |
| BWE=0, registered RMW | 17 | 15 | 1046 | 1527 | 2573 |
| BWE=0, FAST | 15 | 15 | 1013 | 1495 | 2508 |
| BWE=0, ECC32 | 16 | 16 | 1057 | 1898 | 2955 |
| BWE=1, ECC8 | 14 | 16 | 1004 | 1887 | 2891 |
| BWE=1, ECC16 | 16 | 17 | 1048 | 1941 | 2989 |
| 2 banks, BWE=0, ECC32 | 17 | 18 | 1058 | 1990 | 3048 |
| 64-bit, BWE=0, ECC64 | 18 | 17 | 1633 | 2753 | 4386 |
| 64-bit, BWE=1, ECC8 | 17 | 17 | 1548 | 2902 | 4450 |
| L1, BWE=0, ECC32 | 17 | 17 | 1190 | 2822 | 4012 |
| L2, BWE=0, ECC32 | 16 | 17 | 1425 | 3528 | 4953 |
| L1, BWE=1, ECC8 | 16 | 16 | 1100 | 2713 | 3813 |
| L2, BWE=1, ECC8 | 16 | 17 | 1327 | 3363 | 4690 |
| L2, BWE=1, ECC16 | 17 | 17 | 1424 | 3564 | 4988 |
| **L1, 2 banks, BWE=0, ECC32** | **19** | 17 | 1194 | 2917 | 4111 |
| **L2, 2 banks, BWE=0, ECC32** | **19** | 17 | 1432 | 3644 | 5076 |

F28, level 2, before → after: flat 16 → 16 (1 bank), 19 → 18 (2 banks), 16 → 16 (byte code words); kept: top 9 → 9, longest submodule 16 → 16; 7 to 46 more cells. Not measured: more than 2 banks, other index widths, no AR queue. Lint (`verilator --lint-only -Wall`) is described in `DESIGN.md` section 12; no lint log is retained.

## 22. ECC code properties

Hsiao SEC-DED; the word index is part of the code word. Checks per code word: 6 (8 and 16 data bits), 7 (32), 8 (64) with 10 index bits.

* All single-bit data and check errors are corrected; all double-bit errors are flagged; all single-bit address errors are flagged as address errors (`tb_ecc.sv`).
* Triple errors are **not** guaranteed, as with any SEC-DED code. Measured over six data / address width pairs (about 3 200 to 3 800 cases each): 34 % to 43 % flagged, the rest silently miscorrected (`results/tb_ecc.log`).
* Address differences of 1 or 2 bits are always detected; wider ones are not guaranteed (SP-08).

## 23. Baseline AXI_SRAM_3RD

`AXI_SRAM_4TH` derives from `AXI_SRAM_3RD`, which is unchanged since 2026-12-05. Source: `../AXI_SRAM_3RD/REVIEW.md`.

| Item | Result | Retained log |
|---|---|---|
| Regression (`run_regress.sh`): banks 1, 2, 4 with 3 seeds; FIFO depths 2, 4, 16; three FIFO depth mixes; increment width 32 | **16** random runs and the performance run PASS | `results/3rd_regress.txt` |
| AR queue depths 0, 2, 8, 16 | stated as PASS | none |
| Mutation, 20 injected defects | stated as all caught | none |
| 2ND under the same testbench | stated as PASS | none |
| Verilator lint | stated: only unused-signal and unconnected-pin warnings | none |
| Findings that led from 2ND to 3RD (throughput limits, area, one lost-write root cause with one bank) | fixed in 3RD | `REVIEW.md` section 2 |
| Not run | the 51 VCS / VIP tests of 2ND; STA | |

Earlier documents of 4TH said "18 random runs" for this regression; the script and the log have 16.
