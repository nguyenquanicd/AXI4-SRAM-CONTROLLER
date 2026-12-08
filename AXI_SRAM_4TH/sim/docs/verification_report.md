# Verification report: AXI_SRAM_4TH

**AI-generated (Claude). Not reviewed by an engineer. No gate is signed.** Date 2026-12-08.

## 0. Summary

| Item | State |
|---|---|
| Verdict | **INTEGRITY_HOLD** (`../INTEGRITY_HOLD.md`). Not signed off |
| Specification-derived plan (24 obligations, `00_plan/spec_testplan.md`) | **24 PASS** on the RTL with F28, with both sets of expected values (4.0.1). Before F28: 22 PASS, SP-13 and SP-17 failing at level 2 (4.3). 5 upsets of state never used again are counted as not exercised (19.3). Several obligations were run with narrower stimulus than planned (4.0.2) |
| Regression (Icarus) | 39/39 runs PASS; ECC and safety levels add no cycles (handshake trace identical) |
| Coverage, runs without injected or forced faults | line 99.0 %, branch 98.2 %, toggle 95.7 % (target > 90 % met) |
| Fault injection (`sfault`), levels 1 and 2 | 0 silent in 6 campaigns of about 1 500 upsets each, over 47 hand-picked sites |
| Mutation | 21/21 killed, 4/4 controls pass |
| First plan (30 obligations, `00_plan/vplan.csv`) | 13 met (one of them, OB-30, by measurement only), none failing, **17 only partly met** (4.0.3) |
| RTL changed | yes: five defects fixed (F19, F20, F26, F27, F28). The first four reached `main` with PR #2; F28 is not in `main` |

What a reader must not conclude: that the safety mechanisms are complete or certified. SP-13 and SP-17 pass only after an RTL change and a testbench classification, both made after the failure was seen, and nobody has reviewed any of this work.

## 1. Identification

Branch `fix/axi-sram-4th-ret-protection` from `main` (`fe5a9ee` content). Tools: Icarus Verilog 14 devel, Verilator 5.053 devel, yosys with slang (oss-cad-suite). Source blobs (`git hash-object`, first 12 digits) of the files the runs used:

| File | Blob | File | Blob |
|---|---|---|---|
| m_vlsi_axi4_sram.sv | e585273a5ab8 | m_vlsi_sram_ctrl.sv | c1afbdb78c4c |
| m_vlsi_rmw_ctl.sv | 5c3d62483f78 | m_vlsi_safe_mon.sv | f00b84a5ba90 |
| m_vlsi_axbeat.sv | db5669e2863c | m_vlsi_bank_arb.sv | 1b0f25a215e5 |
| m_vlsi_fifo.sv | 812db80577d4 | m_vlsi_arbiter.sv | eabd2c7569bc |
| m_vlsi_axi_fifopack.sv | 615bd4ed7392 | VLSIT_CELL_INV.sv | 36f0f0ef2284 |
| m_vlsi_ecc_enc.sv | 9fd920b91791 | m_vlsi_ecc_dec.sv | a850f2d4f4ef |
| m_vlsi_ecc_achk.sv | 58092d8127ae | m_vlsi_ecc_func.svh | be14341ca5cf |
| tb_axi_sram4.sv | 9fbd53e79f1f | m_vlsi_sram4_iv.sv | e409ed5f117a |
| tb_spec_tests.svh | f2fdda380c4e | tb_spec_inject.svh | 3b8f90c7ffe6 |
| spec_expected.svh | fb2dd2f6c8a9 | tb_ecc.sv | 9cf738fb51f0 |
| tb_ecc_func.sv | 4e611a702b29 | run_spec.sh | 42430435b8e4 |
| run_spec1.sh | 8e055b9f0a6f | run_regress4.sh | 9b7f4d1d2275 |
| run_mutants4.sh | 72cbcb053698 | run_cov4.sh | 6f1e4266973e |
| run4.sh | ce841bb96429 | spec_expected_b.svh | 00ac06284398 |

All runs below started after the last edit of these files.

## 2. Scope

In: obligations of the specification-derived plan, regression, code coverage, single-bit fault injection, mutation, random power-up, reset in each read-modify-write phase, cycle comparison across ECC / safety levels, parameter guards, depth proxy.
Out: ISO 26262 metrics, detection latency, multi-point and latent faults, combinational transients, clock and reset faults, gate level, STA, CDC/RDC, formal proof, AXI protocol VIP, functional coverage. 64-bit data is simulated at level 0 only (the safety levels reject it).

## 3. Rule compliance

Only the rules that decide the verdict are listed; the others were **not assessed**.

| Rule | State | Note |
|---|---|---|
| R-100 verified results only | passed | each number comes from a file named here; "not run" listed |
| R-112 evidence bundle per run | failed | logs and summaries kept; no per-run hashes or `resource_usage.json` |
| R-113, R-230 human gates | not run | G0 and later not approved by anyone |
| R-117 AI label | manual | this report and the plans are labelled; no provenance tool run |
| R-232 specification-only authoring | passed for the first set of expected values; second set with a disclosed exposure; failed in part otherwise | test plan and `spec_expected.svh` by an agent that read only a behaviour extract; `spec_expected_b.svh` by an agent that read sections 2 to 6 of the specification; stimulus, binding to internal state and checks were coded by the author who had read the RTL (section 12) |
| R-243 no verdict tampering | manual | expected values unchanged (same hash as delivered); testbench changes made after results are in 19.3; **approval missing** |
| R-244 reviewed rows | failed | no reviewer |
| R-248, R-295 verification specification | not run | `dv_spec.md` not written |
| R-254 reuse VIP | not run | no VIP searched; existing testbench extended |
| R-257 exclusions | passed | none used |
| R-258 force record | passed | section 10 |
| R-259 single report | partly | this file; several template items are "none" or "not run" |
| R-277 resource budget | not run | a 3 GB free-disk guard in the Verilator runners; no budget file |
| R-283, R-284 waveforms and engineer review | not run | no waveforms |
| R-285 false-PASS response | open | claims retracted, reruns done, engineer review missing |
| R-286 five checks per test | not assessed | |

## 4. Test results

### 4.0 Plan obligations

#### 4.0.1 Specification-derived plan (`run_spec.sh`, Verilator, `verification/results/spec/summary.txt`; `EXPSET=b`, `results/spec_b/summary.txt`)

26 build configurations (no ECC; ECC with 8/16/32/64-bit code words; levels 1 and 2; 1 and 2 banks; FIFO depth 4 and 16; watchdog limit 32 and 64; no AR queue). 23 of them run the directed obligations and 23 run 6591 to 6890 random bursts each with every strobe value. A build in which the checked mechanism does not exist reports N/A.

The campaign was run twice on the same RTL and stimulus, once per set of expected values. 28 of the 164 values differ between the sets, most of them stricter in the second. The two summaries are identical, so no observation fell where the sets disagree, and the table holds for both. The second plan (`00_plan/spec_b_testplan.md`) was not used for stimulus (4.0.2).

| SP | Subject | Builds PASS / FAIL | Note |
|---|---|---|---|
| 01 | partial writes never corrupt data | 21 / 0 overlap, 23 / 0 random | old and new bytes both observed by overlapping reads |
| 02 | uncorrectable word met by a partial write | 12 / 0 | record: a `wstrb=0` beat over a bad word answers OKAY, no UE pulse |
| 03 | no false alarm without a fault | 23 / 0 | random runs; reset in mid-traffic in the regression (`rp_*`) |
| 04 | uncorrectable word on a read | 13 / 0 | |
| 05 | every single-bit error corrected | 13 / 0 | |
| 06 | every double-bit error flagged | 13 / 0 | |
| 07 | partial write scrubs a single error | 12 / 0 | |
| 08 | address is part of the code word | 13 / 0 | all 1- and 2-bit index differences flagged. Record: of 200 random differences of 3 or more bits, 1 to 4 read silently |
| 09 | strobe handling | 17 / 0 | no SRAM port violation |
| 10 | RMW against reads, credit invariant | 11 / 0 | |
| 11 | FIFO entry parity | 9 / 0 | 1180 upsets |
| 12 | FIFO pointers, flags, pointer shadows | 9 / 0 | empty, partly filled and full each hit |
| 13 | head state, head-valid flag and copy | 9 / 0 | levels 1 and 2; failed at level 2 before F28 (4.3) |
| 14 | state between read issue and use | 9 / 0 | |
| 15 | UE accumulator, RMW phase flags | 9 / 0 | |
| 16 | read-credit counter and shadow | 9 / 0 | |
| 17 | lockstep shadow chain | 5 / 0 | 5 shadow-arbiter upsets never used again are not exercised (19.3). Record: forced main control signals raised bit 6 in 24 of 24 cases per build |
| 18 | duplicated ECC encoder and decoder | 5 / 0 | record: a force in an idle cycle also raises the alarm |
| 19 | arbitration watchdog | 7 / 0 | record: RREADY, BREADY or WVALID low for 4 times the limit raises no watchdog alarm |
| 20 | sticky monitor and reset | 5 / 0 | |
| 21 | level 0 raises nothing | 12 / 0 | |
| 22 | illegal safety configurations reported | 8 / 0 elaborations | |
| 23 | SRAM word format | 17 / 0 | 39 / 44 / 56 / 72 bits |
| 24 | cycle counts and read throughput | 13 / 0 | 3 and 2 cycles per partial beat; 1 read beat per cycle |

#### 4.0.2 Where the stimulus is narrower than the plan

* The SRAM model initialises its words at reset; the plan asked for a write sweep through the design.
* SP-02 and SP-04 to SP-09 run with one bank only.
* SP-03: reset in mid-traffic was run at level 0 and 2, not level 1; the plan's bound on master gaps is not asserted.
* SP-06 and SP-18 use code word 0 of the SRAM word only.
* SP-07: the flip in an untouched code word is not run with byte code words and a strobed macro.
* SP-11 flips the entry at the read pointer (the next one consumed), not every occupied position. There is no AW FIFO: the AW head is the write beat generator.
* SP-13 and SP-17 flip address, ID, count, last and error state (the fields the plan names), not the address flip mask; `sfault` flips the main flip mask.
* SP-17: the bank-arbiter shadow holds no state, so nothing is flipped there.
* Items of the second plan that no test runs: upset of an error-flag copy; two fault sources in one cycle; watchdog limit 16 and watchdog per bank; uncorrectable words with WRAP or FIXED bursts, with every partial strobe or with several bad beats; B FIFO full while a bad burst ends; external stalls of 10 times the limit (4 times was run); "a read does not repair the memory"; uncorrectable word in one of several code words of a SRAM word; address fault on an RMW read; netlist inspection.
* Alarm procedure, step 2: a flip is a direct assignment and is not read back; "state in use" is a condition on internal signals, not a proof of later use.

#### 4.0.3 First plan (`00_plan/vplan.csv`, written by an agent whose context was not clean, section 12)

| OB | Subject | State | Evidence or gap |
|---|---|---|---|
| 01, 02 | upset in every state element, L1 / L2 | partly | `sfault` 47 sites and SP-11 to SP-17; not every bit of every flop; some checker flops never injected |
| 03 | classifier qualification | partly | level-0 control, old-RTL run, mutants; no known-answer seeding per error type |
| 04 | UE source bit on read and RMW | partly | SP-02, SP-04 assert bit 0, GRAN=32 only at levels 1 and 2 |
| 05, 07, 08 | FIFO, RMW state, credit source bits | partly | SP-11, 12, 15, 16 pass in simulation; planned formal proof not run |
| 06 | head parity | partly | SP-13: bit 2 raised in every trial; burst and size (held as the address flip mask) are injected by `sfault` only, which does not assert the source bit |
| 09 | watchdog boundary | partly | limits 17, 32, 64, 200; stalls of limit−8 / limit−4 and limit+8; the exact boundary cycle is not checked |
| 10 | lockstep, main and shadow side | partly | SP-13 and SP-17 pass (F28); not every main and shadow signal is flipped (4.0.2); no mutant removes a head compare |
| 11 | ECC copy compare | partly | SP-18: every output bit of both copies, code word 0 only |
| 12 | complement copies, either flop | partly | head-valid, UE accumulator and phase pairs; error-flag and R-FIFO late-bit pairs not; no formal |
| 13 | alarm pulse, sticky, accumulate, clear | met | SP-20; flag delay and stickiness checked in every alarm trial |
| 14 | no alarm in fault-free runs | met | checker in every `rand`, `perf`, `pu_*` run |
| 15, 16 | check-bit count, matrix properties | partly | `tb_ecc_func.sv` on the functions, SP-23 on the SRAM word; not black-box through the encoder |
| 17, 18 | single and double errors | met | `tb_ecc.sv`, SP-05, SP-06 |
| 19 | address errors | partly | all 1- and 2-bit differences; wider ones sampled, not classified exhaustively |
| 20 | ECC read response | met | `fault` runs, SP-04 |
| 21 | RMW merge | met | `rand`, SP-09 (every strobe value, including 0), SP-10, both merge modes |
| 22 | untouched groups | partly | SP-07 and SP-09; fault positions swept with one strobe pattern |
| 23 | UE skips the write-back | met | SP-02: first, middle, last beat, then clean bursts |
| 24 | AXI bursts | partly | random traffic and stall-stability checks; no protocol checker or VIP |
| 25 | banks | met | 1, 2 and 4 banks with memory compare |
| 26 | back-pressure and FIFO depths | met | depths 2, 4, 8, 16; AR queue 0 and 4 |
| 27 | reset | met | `rp_qm`, `rp_fast`, `rp_a2`; reset after a sticky alarm (SP-20) |
| 28 | parameter guards | met | SP-22, now scripted |
| 29 | levels add no cycles | met | `cycle_equiv` in `results/regress.txt` |
| 30 | coverage > 90 % | met by measurement | section 5; the plan marks it `review`, and no reviewer approved |

### 4.1 Regression

`verification/results/regress.txt` (39 runs and the trace comparison) and `results/cov/summary.txt` (47 runs on Verilator: 29 regression configurations, 3 `safety`, 7 `sfault`, 6 `pu_*`, 2 ECC unit tests; all PASS, script exit status 0).

### 4.2 Fault injection (`sfault`)

One upset per case, at a falling edge. Classes and table: `../../doc/DESIGN.md` 9.4; per site: `verification/results/cov/sf_*.sites.txt`.

| Level | Configurations | Dangerous | Detected | Silent |
|---|---|---|---|---|
| 0 | BWE=0 G32 | 1138 | 18 | 1120 |
| 1 | BWE=0 G32; BWE=1 G8; 2 banks | 3367 | 3367 | 0 |
| 2 | BWE=0 G32; BWE=1 G8; 2 banks | 3347 | 3347 | 0 |

No case had an alarm before its injection. Sites with no dangerous case in a configuration (for example `ret_achk`, `arb.toggle`) are not shown to be protected, only to be harmless in this workload. A line "safety flag without fault" can appear after the verdict in a Verilator `sfault` log: it is the sticky alarm of the last case, sampled in the final time step.

In the SP campaign, no upset that caused a wrong result went without an alarm (column `silent_dangerous` is 0 in every class of every build).

### 4.3 Failures and quarantined tests

No test is quarantined and no obligation fails on the final RTL. SP-13 and SP-17 **failed** at level 2 on the RTL before F28, with both sets of expected values:

| Obligation | Observed before F28 (level 2, 5 builds) | Harm observed | Resolution | Now |
|---|---|---|---|---|
| SP-13 `HEAD_STATE` | 32 of 800 upsets raised parity bit 2 but not lockstep bit 6: the read or write **beat counter** while the head was on its last beat | none (0 dangerous) | RTL: the counter is in the head compare (F28) | 0 of 800 missed |
| SP-17 `SHADOW_HEAD` | 30 of 920 upsets of the **shadow** beat counter on the last beat raised no alarm | none (the shadow drives no function) | same | 0 of 920 missed |
| SP-17 `SHADOW_CTRL` | 5 of 180 upsets of the shadow arbiter toggle raised no alarm; no cycle with competing requests followed | none | testbench: counted as never used, no RTL change (19.3) | 5 of 180 not exercised, 0 missed |

The third row rests on the sentence of the plan's procedure that an injection into state never used again is "NOT EXERCISED", not PASS. The classification was added after the result was known. Both resolutions were proposed by the author and asked for by the user on 2026-12-08. No engineer has reviewed them. The expected values of both sets were not changed.

### 4.4 Failure analysis (failures seen while building this result)

| Observation | Root cause | Class | Action | Review |
|---|---|---|---|---|
| Silent upsets in `ret_id`, `ret_last`, `ret_err`, `reg_m`, `rmw_bad` | no check in the RTL | design | F19 | none |
| Silent upsets of `ph_rd`, `ph_wr` at level 1 | no check against a legal-state flip | design | F20 | none |
| 27 cases with an alarm before injection at level 2 | lockstep compared resetless payload of an invalid head | design | F26 | none |
| `o_safe_src` bits 1 and 6 unknown with no AR queue | undriven checker nets | design | F27 | none |
| Mutants m16, m17 survived | detection flag carried between cases | testbench | F23 | none |
| `WD-1` failed | `o_safe_src` unknown (X) after power-up | design (bit 6) and simulation artefact (bit 7) | F26; expectation changed (19.3) | none |
| `DUPE` force had no effect | forced net collapsed with the source net | testbench | force moved to the copy's output | none |
| SP-15 failed: OKAY response before the alarm | the time of a B handshake of the preceding fill was captured | testbench | capture restarted before the burst | none |
| False UE and data errors with 64-bit data | model had 512 words for 10 index bits; SP-10 read and write regions overlapped | testbench | model and regions sized by data width | none |
| SP-14 failed with byte code words on a strobed macro | no read-modify-write exists in that build | testbench | reported as N/A (19.3) | none |
| Plan stimulus missing in the first version (FIFO empty / full, idle head, forced main signals, long external stalls) | testbench incomplete | testbench | added; states random timing never hit are targeted | none |
| SP-13, SP-17 failed at level 2 | beat counter not in the lockstep compare; upsets of a toggle never used again | design and testbench | F28; `never_used` class (4.3, 19.3) | none |

### 4.5 Review and feedback log

Empty: no reviewer.

### 4.6 Testcase quality, priority waveforms, engineer review

Not done. No waveform was produced. The existing `perf` and `rand` testcases were not re-reviewed.

### 4.7 False-PASS integrity incidents

One incident, `../INTEGRITY_HOLD.md`. Retracted: "155/155" and "148/148" detected at levels 1 and 2. Causes: injection at the sampling edge, stored data never compared, detection flag carried between cases. Old logs kept unchanged. Fresh runs: this report. Engineer review: **missing**.

## 5. Coverage

`verification/results/cov/coverage.txt`; union by RTL source point; no exclusion. The SP campaign collects no coverage and does not count here.

| Metric | Without `sf_*` and `safety_*` | All runs |
|---|---|---|
| line | 97/98 = 99.0 % | 98/98 = 100 % |
| branch | 108/110 = 98.2 % | 110/110 = 100 % |
| toggle | 8577/8958 = 95.7 % | 8771/8958 = 97.9 % |

Without `tb_ecc_func.sv` line coverage is 88.8 %: the code-matrix functions run only at elaboration in the RTL. `pu_*` runs collect no coverage. The number of toggle points grew from 7952 in the previous campaign because of the added configurations, and from 8878 to 8958 with the beat-count signals of F28.

**Uncovered:** line and branch: the watchdog time-out of `m_vlsi_safe_mon.sv`, reached only with a force. Toggle: `m_vlsi_safe_mon.sv` is lowest (44.9 % without forced runs: watchdog counter bits and sticky source bits); every other file is at 95 % or more. Functional coverage and assertion coverage: not measured.

## 6. Exclusions

None.

## 7. Waivers

None.

## 8. Protocol deviations

Not assessed (no AXI protocol checker).

## 9. VIP creation or update

None. The project-local testbench was extended: stored-data compare, falling-edge injection, `safety`, `rstphase` and `spec` modes, SRAM port rule monitor, strict alarm monitors, handshake trace, 64-bit data and no-AR-queue builds.

## 10. Force report

All forces are in the testbench; owner: testbench author; removal: they exist only in the named test and are released inside it.

| Signal | Reason | Rejected alternative | Scope and duration |
|---|---|---|---|
| `g_mon.u_safe_mon.i_progress`, `i_req` | a healthy arbiter never starves, so the watchdog cannot be reached by stimulus | upset of arbiter state (does not give a lasting stall) | `safety` WD-1..7 |
| `u_arbiter.o_arb_sel`, `o_arb_write_en` (grant off) | same | same | SP-19, SP-20; limit ± 8 cycles |
| `u_arbiter.o_arb_sel`, `o_arb_write_en`, `u_rmw_ctl.o_busy` (inverted) | the plan asks for one main control signal to differ | upset of the flop behind it (covered by `sfault`) | SP-17 record-only part; one cycle |
| `u_sram_ctrl.g_enc.g_dup.g_grp[0].u_enc_s.o_chk` | the two encoders get the same inputs and cannot differ | forcing the copy's input (collapsed with the main net) | `safety` DUPE; a few cycles |
| `u_sram_ctrl.g_dec.g_dup.g_grp[0].u_dec_s.i_chk` | same for the decoders | stored-data fault (hits both copies) | `safety` DUPD; a few cycles |
| `g_enc.g_grp[0].u_enc.o_chk`, `g_dec.g_grp[0].u_dec.o_data / o_sbe / o_ue` and the same outputs of the copies | plan SP-18 | stored-data fault | SP-18; one cycle |

Fault injection writes flip a flop once by direct assignment; it is the fault under test, not stimulus.

## 11. Bugs and fixes

`../../doc/BUG_FIX_REPORT.md`; F19–F28 are new in this work. F19, F20, F26 and F27 were fixed in `main` by PR #2 (merged 2026-12-08); F28 is still present in `main` until this change is merged. What each did: F19 loses responses or data silently under a single upset at levels 1 and 2; F26 raises a false safety fault after reset at level 2; F27 leaves safety outputs undriven when the AR queue is not built; F28 lets an upset of the beat counter on the last beat pass the lockstep compare.

## 12. AI provenance

All code, documents and analysis of this work: Claude (Sonnet 5.5).

* **SP plan and expected values** (`00_plan/spec_testplan.md`, `spec_expected.md`, `verification/spec_expected.svh`): an agent that opened one file, `00_plan/spec_extract.md`. Its context held a memory-index line reading "project notes" and the working-directory path, and no design fact. SHA-256 (first 16 digits), identical in the repository and in the agent's delivery folder: plan `10812db89142a739`, expected values `b89037233da10e29`, extract `06eb12f630c3eb5b`. The basis file (`spec_expected.md`, delivered as `b492c421d70c2359`) differs only in two lines where absolute local paths were shortened.
* **Limits of that independence:** the extract was prepared by the main author, from sections of `DESIGN.md` that the RTL author had partly written; it restates the watchdog as "`PARA_SAFE_TMO` cycles without progress" (the document says limit + 1 with registered inputs) and leaves out section 6.2 and internal names. A first spec-only agent was discarded because its context held a line saying which signals were unprotected.
* **Second set of expected values** (`00_plan/spec_b_testplan.md`, `spec_b_basis.md`, `verification/spec_expected_b.svh`): another agent that opened one file, sections 2 to 6 of `DESIGN.md` verbatim as they were before F28 (`00_plan/spec_b_input.md`). Its context held a memory-index line saying that safety bugs were found in this design; the line names no mechanism, signal or value (quoted in `spec_b_basis.md` section 4). SHA-256 (first 16 digits): expected values `04aa5c2d6dd42d23`, plan `1f4c3b5d80419401`, input `aaf2ecd2790f5729`, basis as delivered `98619d0f4435f2fa` (two lines with local paths changed in the repository).
* **Testbench code** (`tb_spec_tests.svh`, `tb_spec_inject.svh`, `tb_axi_sram4.sv`, `tb_ecc_func.sv`): the main author, with the RTL in view. It decides where and when an upset is applied.
* **First plan** (`verification_plan.md`, `requirements.txt`, `vplan.csv`): a separate agent given `DESIGN.md` and `README.md`, with one RTL-derived line in its context. Not treated as independent.

## 13. Residual risk and sign-off

### 13.1 Residual risk

* F28 is checked by the SP campaign that found the gap (it fails without the fix); no mutant removes the new compare. An upset of the shadow arbiter toggle that no later arbitration uses is not reported.
* State never injected: checker flops of the return path and head parity bits, copies of the head error flags and of the R-FIFO late error bit, the shadow flip mask, the watchdog counter, the monitor register.
* Detection latency is unknown: an alarm may rise after the wrong data has left the interface.
* The watchdog does not report a master that holds RREADY, BREADY or WVALID low; whether it should is not specified.
* Depth proxy: 2-bank safety configurations 19 levels flat (budget 18), 17 kept-hierarchy.
* The back-end must keep the `VLSIT_CELL_INV` copies and shadows; no netlist was checked.
* `o_safe_src[7]` unknown after power-up in 4-state simulation at level 2.
* Level 0 has no protection beyond ECC.

### 13.2 Open items

Engineer review (R-285, R-244, R-284), including F28 and the never-used classification; gates; `dv_spec.md`; the ambiguities listed in `00_plan/spec_expected.md` and `spec_b_basis.md` section 3 and plan questions Q01–Q15; obligations marked partly; items of 4.0.2; STA; waveforms; approval of 19.3.

### 13.3 Sign-off

None. Not eligible while the integrity hold is open.

## 14. Attachments

`00_plan/` (plans, extract), `../INTEGRITY_HOLD.md`, `../runs/diag_20261207/` (diagnosis), `../runs/qual_20261207/` (testbench against the old RTL), `../../verification/results/`.

## 15. Measured closure and reference models

No closure database. Reference values: scoreboard memory in the testbench; code-matrix properties computed in `tb_ecc_func.sv`; expected alarm sources in `spec_expected.svh`.

## 16. Anti-false-closure evidence

* Old RTL under the final injection method: 160 silent (level 1), 147 silent (level 2), 27 early alarms (level 2).
* RTL before F28 under the SP campaign: SP-13 and SP-17 fail, with both sets of expected values.
* Mutants m15–m21 remove or disconnect each new check, qualification or tie-off; all killed; controls pass.
* Every alarm trial of the SP campaign first runs the same traffic without the upset and requires no alarm.
* The closure and evidence scripts of the skill were not run.

## 17. Replay

From `verification/`, one script at a time: `./run_spec.sh`, `EXPSET=b ./run_spec.sh`, `./run_regress4.sh`, `./run_mutants4.sh`, `./run_cov4.sh` (the first and last need a C++ compiler; paths through `VERILATOR_ROOT`, `CXX_BIN`, `PYTHON`). Seeds are in the scripts. Builds go to the temporary directory and are deleted after the run, as are raw coverage data and the logs of passing runs (`KEEP=1` keeps them). One SP obligation alone: `PLUS=+SP=13 ./run_spec1.sh s2 spec 1 7 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2`.

## 18. Reusable generation

Not produced.

## 19. Strategy records

### 19.1 Method allocation

Simulation only. The first plan's formal obligations (OB-05, 07, 08, 12) were not run.

### 19.2 Disabled checkers

During injection (`sfault`, SP alarm trials and forces): read-credit invariant, ECC-alarm and safety-flag "no alarm" checks, unknown-source check, abort on many errors (all expected to fire). In `fault`: SRAM address monitor, memory compare and safety-flag check. SP record-only reads suppress scoreboard error lines.

### 19.3 Testbench changes after a result (need approval)

| Change | Why | Effect |
|---|---|---|
| `WD-1` "all sources 0" → "no source reads 1" | failed on X after power-up | weaker; later tightened to "bits 6..0 are 0, bit 7 not 1" after F26 |
| Mutants m15–m19 run on the sites their check protects, with other case counts | m16 and m17 survived the broad campaign | targeted; unchanged RTL passes the same runs (controls) |
| Detection flag sampled by one process at the falling edge; alarm before injection fails the run | F23 | stronger |
| Unknown `o_safe_src[6:0]` is an error | F26 | stronger |
| Stored SRAM data compared after every run | F22 | stronger |
| SP-14: merge classes N/A in builds without read-modify-write | the state is never used there | removes a FAIL; no expected value changed |
| SP-15 directed cases also allow source bit 0 | the case itself plants an uncorrectable word, which the specification reports on bit 0 | wider allowed set in two directed cases; set before the final campaign |
| Targeted injection times for FIFO fill states and idle head | the plan asks for those states and random timing missed some | stronger |
| SP-17: an upset of the shadow arbiter toggle with no later cycle of competing requests is counted as `never_used`, not as a miss | the state is never used; the plan's procedure calls this NOT EXERCISED | removes 5 missed cases of 180; no expected value changed; asked for by the user (2026-12-08), no engineer approval |
