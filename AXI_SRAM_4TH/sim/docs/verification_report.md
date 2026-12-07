# Verification report: AXI_SRAM_4TH

**AI-generated (Claude). Not reviewed by an engineer. No gate is signed.** Date 2026-12-08.

## 0. Summary

| Item | State |
|---|---|
| Verdict | **INTEGRITY_HOLD** (`../INTEGRITY_HOLD.md`). Not signed off |
| Regression (Icarus) | 25/25 runs PASS |
| Coverage, runs without injected or forced faults | line 99.0 %, branch 98.2 %, toggle 95.4 % (target > 90 % met) |
| Fault injection, levels 1 and 2 | 0 silent in 6 campaigns of about 1 500 upsets each, over 47 hand-picked sites |
| Mutation | 20/20 killed, 4/4 controls pass |
| Plan obligations (30) | 5 met, 1 met by measurement but not reviewed (OB-30), **24 only partly met** (4.0) |
| RTL changed | yes: three safety defects fixed (F19, F20, F26) |

What a reader must not conclude: that the safety mechanisms are complete. The campaign covers a chosen list of state sites, and its author also wrote the checks it measures.

## 1. Identification

Branch `fix/axi-sram-4th-ret-protection` from `main` (`fe5a9ee` content). Tools: Icarus Verilog 14 devel, Verilator 5.053 devel, yosys with slang (oss-cad-suite). Source blobs (`git hash-object`, first 12 digits) of the files the runs used:

| File | Blob | File | Blob |
|---|---|---|---|
| m_vlsi_axi4_sram.sv | 80d83b9adda4 | m_vlsi_sram_ctrl.sv | c1afbdb78c4c |
| m_vlsi_rmw_ctl.sv | 5c3d62483f78 | m_vlsi_safe_mon.sv | f00b84a5ba90 |
| m_vlsi_axbeat.sv | 0a279197fbed | m_vlsi_bank_arb.sv | 1b0f25a215e5 |
| m_vlsi_fifo.sv | 812db80577d4 | m_vlsi_arbiter.sv | eabd2c7569bc |
| m_vlsi_axi_fifopack.sv | 615bd4ed7392 | VLSIT_CELL_INV.sv | 36f0f0ef2284 |
| m_vlsi_ecc_enc.sv | 9fd920b91791 | m_vlsi_ecc_dec.sv | a850f2d4f4ef |
| m_vlsi_ecc_achk.sv | 58092d8127ae | m_vlsi_ecc_func.svh | be14341ca5cf |
| tb_axi_sram4.sv | 307485a85bff | m_vlsi_sram4_iv.sv | e409ed5f117a |
| tb_ecc.sv | 9cf738fb51f0 | tb_ecc_func.sv | 4e611a702b29 |

All runs below started after the last edit of these files. `run_cov4.sh` was edited after the campaign only to write the `*.sites.txt` extracts, which were produced from the same logs with the same command.

## 2. Scope

In: regression, code coverage, single-bit fault injection, mutation, random power-up, parameter guards, depth proxy.
Out: ISO 26262 metrics, detection latency, multi-point and latent faults, combinational transients, clock and reset faults, gate level, STA, CDC/RDC, formal proof, AXI protocol VIP, functional coverage, 64-bit data in simulation, 4 banks, AR queue depth 0.

## 3. Rule compliance

Only the rules that decide the verdict are listed; the others were **not assessed**.

| Rule | State | Note |
|---|---|---|
| R-100 verified results only | passed | each number comes from a file named here; "not run" listed |
| R-112 evidence bundle per run | failed | logs and summaries kept; no per-run hashes or `resource_usage.json` |
| R-113, R-230 human gates | not run | G0 and later not approved by anyone |
| R-117 AI label | manual | this report and the plan are labelled; no provenance tool run |
| R-232 specification-only authoring | failed in part | plan by a separate agent from the spec; testbench code and its expected values by the author who had read the RTL (section 12) |
| R-243 no verdict tampering | manual | oracle changes in 19.3; **approval missing** |
| R-244 reviewed rows | failed | no reviewer |
| R-248, R-295 verification specification | not run | `dv_spec.md` not written |
| R-254 reuse VIP | not run | no VIP searched; existing testbench extended |
| R-257 exclusions | passed | none used |
| R-258 force record | passed | section 10 |
| R-259 single report | partly | this file; several template items are "none" or "not run" |
| R-277 resource budget | not run | one campaign simulation at a time, 3 GB free-disk guard; no budget file |
| R-283, R-284 waveforms and engineer review | not run | no waveforms |
| R-285 false-PASS response | open | claims retracted, reruns done, engineer review missing |
| R-286 five checks per test | not assessed | |

## 4. Test results

### 4.0 Plan obligations (`00_plan/vplan.csv`)

"met" means the stated checker ran and passed in the configurations run, which are fewer than the plan's K1–K13 (no 64-bit, 4 banks or AR queue 0).

| OB | Subject | State | Evidence or gap |
|---|---|---|---|
| 01, 02 | upset in every state element, L1 / L2 | partly | 47 sites, not every bit; shadow, checker and copy flops not injected; 0 silent on the list |
| 03 | classifier qualification | partly | level-0 control, old-RTL run and mutant m18 give silent cases; no separate known-answer seeding per error type |
| 04–08 | named source bit 0–4 per mechanism | partly | upsets raise *an* alarm; the named bit is not asserted; no formal miter |
| 09 | watchdog boundary | partly | WD-1..7: short stall, limit, set, sticky, clear; one `PARA_SAFE_TMO` value |
| 10 | lockstep, main and shadow side | partly | main-side upsets and mutant m12 only; bit 6 not asserted |
| 11 | ECC copy compare | partly | DUPE and DUPD force one shadow copy, code word 0; primary side not forced |
| 12 | complement copies, either flop | partly | originals injected, copies not |
| 13 | alarm pulse, sticky, accumulate, clear | partly | sticky and clear; accumulation of two sources not checked |
| 14 | no alarm in fault-free runs | met | checker in every `rand`, `perf`, `pu_*` run |
| 15, 16 | check-bit count, matrix properties | partly | `tb_ecc_func.sv` on the functions; not black-box through the encoder; SRAM width not checked |
| 17, 18 | single and double errors | met | `tb_ecc.sv`, six D/A pairs |
| 19 | address errors | partly | single-bit only; wider differences not classified |
| 20 | ECC read response | met | `fault` runs: exact CE/UE counts, SLVERR |
| 21 | RMW merge | partly | random strobes, both modes, memory compare; `wstrb=0` not a directed case |
| 22, 23 | untouched groups, UE skip | partly | `fault` runs and mutants m04, m06; no SRAM strobe assertion per group for every position |
| 24–27 | bursts, banks, back-pressure, reset | partly | random traffic; no protocol VIP; 4 banks, AR queue 0 and reset at each RMW phase not run |
| 28 | parameter guards | met | 5 illegal configurations report an error at time 0, 2 legal ones are silent (run by hand with `iverilog -P`) |
| 29 | levels add no cycles | partly | `perf` output identical for levels 0, 1, 2 and no-ECC; handshakes not compared cycle by cycle |
| 30 | coverage > 90 % | met by measurement | section 5; the plan marks it `review`, and no reviewer approved |

Count: met OB-14, 17, 18, 20, 28; OB-30 met by measurement; the other 24 partly.

### 4.1 Regression

`verification/results/regress.txt` (25 runs) and `results/cov/summary.txt` (40 runs on Verilator: the same configurations, 3 `safety`, 7 `sfault`, 6 `pu_*`, 2 ECC unit tests). All PASS, script exit status 0.

### 4.2 Fault injection

One upset per case, at a falling edge. Classes and table: `../../doc/DESIGN.md` 9.4; per site: `verification/results/cov/sf_*.sites.txt`.

| Level | Configurations | Dangerous | Detected | Silent |
|---|---|---|---|---|
| 0 | BWE=0 G32 | 1138 | 18 | 1120 |
| 1 | BWE=0 G32; BWE=1 G8; 2 banks | 3367 | 3367 | 0 |
| 2 | BWE=0 G32; BWE=1 G8; 2 banks | 3347 | 3347 | 0 |

No case had an alarm before its injection. Sites with no dangerous case in a configuration (for example `ret_achk`, `arb.toggle`) are not shown to be protected, only to be harmless in this workload. A line "safety flag without fault" can appear after the verdict in a Verilator `sfault` log: it is the sticky alarm of the last case, sampled in the final time step.

### 4.3 Failures and quarantined tests

None in the final runs. No test is quarantined.

### 4.4 Failure analysis (failures seen while building this result)

| Observation | Root cause | Class | Action | Review |
|---|---|---|---|---|
| Silent upsets in `ret_id`, `ret_last`, `ret_err`, `reg_m`, `rmw_bad` | no check in the RTL | design | F19 | none |
| Silent upsets of `ph_rd`, `ph_wr` at level 1 | no check against a legal-state flip | design | F20 | none |
| 27 cases with an alarm before injection at level 2 | lockstep compared resetless payload of an invalid head | design | F26 | none |
| Mutants m16, m17 survived | detection flag carried between cases | testbench | F23 | none |
| `WD-1` failed | `o_safe_src` unknown (X) after power-up | design (bits 6) and simulation artefact (bit 7) | F26; expectation changed (19.3) | none |
| `DUPE` force had no effect | forced net collapsed with the source net | testbench | force moved to the copy's output | none |

### 4.5 Review and feedback log

Empty: no reviewer.

### 4.6 Testcase quality, priority waveforms, engineer review

Not done. No waveform was produced. The existing `perf` and `rand` testcases were not re-reviewed.

### 4.7 False-PASS integrity incidents

One incident, `../INTEGRITY_HOLD.md`. Retracted: "155/155" and "148/148" detected at levels 1 and 2. Causes: injection at the sampling edge, stored data never compared, detection flag carried between cases. Old logs kept unchanged. Fresh runs: this report. Engineer review: **missing**.

## 5. Coverage

`verification/results/cov/coverage.txt`; union by RTL source point; no exclusion.

| Metric | Without `sf_*` and `safety_*` | All runs |
|---|---|---|
| line | 97/98 = 99.0 % | 98/98 = 100 % |
| branch | 108/110 = 98.2 % | 110/110 = 100 % |
| toggle | 7590/7952 = 95.4 % | 7785/7952 = 97.9 % |

Without `tb_ecc_func.sv` line coverage is 88.8 %: the code-matrix functions run only at elaboration in the RTL. `pu_*` runs collect no coverage.

**Uncovered:** line and branch: the watchdog time-out of `m_vlsi_safe_mon.sv` (lines 67–68), reached only with a force. Toggle: `m_vlsi_safe_mon.sv` is lowest (44.1 % without forced runs: watchdog counter bits and sticky source bits); remaining bits are mostly in `m_vlsi_sram_ctrl.sv`, `m_vlsi_fifo.sv` and the top. Functional coverage and assertion coverage: not measured.

## 6. Exclusions

None.

## 7. Waivers

None.

## 8. Protocol deviations

Not assessed (no AXI protocol checker).

## 9. VIP creation or update

None. The project-local testbench was extended: stored-data compare, falling-edge injection, 11 more sites, `+SFLO/+SFHI`, `safety` mode, alarm-before-injection and unknown-source checks.

## 10. Force report

All forces are in `tb_axi_sram4.sv` mode `safety`; owner: testbench author; removal: they exist only in that mode and are released inside the same task.

| Signal | Reason | Rejected alternative | Scope and duration |
|---|---|---|---|
| `g_mon.u_safe_mon.i_progress`, `i_req` | a healthy arbiter never starves, so the watchdog cannot be reached by stimulus | upset of arbiter state (does not give a lasting stall) | tests WD-1..7; released within the test |
| `u_sram_ctrl.g_enc.g_dup.g_grp[0].u_enc_s.o_chk` | the two encoders get the same inputs and cannot differ | forcing the copy's input (collapsed with the main net) | DUPE-1..5; a few cycles |
| `u_sram_ctrl.g_dec.g_dup.g_grp[0].u_dec_s.i_chk` | same for the decoders | stored-data fault (hits both copies) | DUPD-1..5; a few cycles |

Fault injection (`sfault`) writes flip a flop once by direct assignment; it is the fault under test, not stimulus.

## 11. Bugs and fixes

`../../doc/BUG_FIX_REPORT.md`; F19–F26 are new in this work. F19 and F26 are present in `main` today: F19 loses responses or data silently under a single upset at levels 1 and 2; F26 raises a false safety fault after reset at level 2.

## 12. AI provenance

All code, documents and analysis of this work: Claude (Sonnet 5.5). The plan, requirements and `vplan.csv` were written by a separate agent given only `DESIGN.md`, `README.md` and the task; its context held one memory-index line saying some internal signals were unprotected. The testbench extensions and `tb_ecc_func.sv` were written by the main author with the RTL in view, so they are not independent of the design. Only part of the plan was implemented (4.0).

## 13. Residual risk and sign-off

### 13.1 Residual risk

* State outside the 47 sites, including every checker, copy and shadow flop, is untested against upsets.
* Detection latency is unknown: an alarm may rise after the wrong data has left the interface.
* Depth proxy: 2-bank safety configurations 19 levels flat (budget 18), 17 kept-hierarchy.
* The back-end must keep the `VLSIT_CELL_INV` copies and shadows; no netlist was checked.
* `o_safe_src[7]` unknown after power-up in 4-state simulation at level 2.
* Level 0 has no protection beyond ECC.

### 13.2 Open items

Engineer review (R-285, R-244, R-284); gates; `dv_spec.md`; plan questions Q01–Q15; obligations marked partly; STA; waveforms; approval of 19.3.

### 13.3 Sign-off

None. Not eligible while the integrity hold is open.

## 14. Attachments

`00_plan/` (plan), `../INTEGRITY_HOLD.md`, `../runs/diag_20261207/` (diagnosis), `../runs/qual_20261207/` (testbench against the old RTL), `../../verification/results/`.

## 15. Measured closure and reference models

No closure database. Reference values: scoreboard memory in the testbench; code-matrix properties computed in `tb_ecc_func.sv`.

## 16. Anti-false-closure evidence

* Old RTL under the final injection method: 160 silent (level 1), 147 silent (level 2), 27 early alarms (level 2).
* Mutants m15–m20 remove or disconnect each new check or qualification; all killed; controls pass.
* The closure and evidence scripts of the skill were not run.

## 17. Replay

From `verification/`: `./run_regress4.sh`, `./run_mutants4.sh`, `./run_cov4.sh` (needs a C++ compiler; paths through `VERILATOR_ROOT`, `CXX_BIN`, `PYTHON`). Seeds are in the scripts. Builds go to the temporary directory.

## 18. Reusable generation

Not produced.

## 19. Strategy records

### 19.1 Method allocation

Simulation only. The plan's formal obligations (OB-05, 07, 08, 12) were not run.

### 19.2 Disabled checkers

In `sfault`: read-credit invariant, ECC-alarm and safety-flag "no alarm" checks, unknown-source check, abort on many errors (all expected to fire under injection). In `fault`: SRAM address monitor, memory compare and safety-flag check.

### 19.3 Oracle changes after a failure (need approval)

| Change | Why | Effect |
|---|---|---|
| `WD-1` "all sources 0" → "no source reads 1" | failed on X after power-up | weaker; later tightened to "bits 6..0 are 0, bit 7 not 1" after F26 |
| Mutants m15–m19 run on the sites their check protects, with other case counts | m16 and m17 survived the broad campaign | targeted; unchanged RTL passes the same runs (controls) |
| Detection flag sampled by one process at the falling edge; alarm before injection fails the run | F23 | stronger |
| Unknown `o_safe_src[6:0]` is an error | F26 | stronger |
| Stored SRAM data compared after every run | F22 | stronger |
