# AXI_SRAM_4TH verification plan (block level)

**AI-generated draft, not reviewed or approved by an engineer.** Date 2026-12-07. Status: planned; gate G0 not approved; nothing built or run.
Companions: `requirements.txt`, `vplan.csv` (30 obligations OB-01..OB-30).

Authoring inputs: `doc/DESIGN.md`, `README.md` and the requester's task only; no RTL, testbench or result file was opened. Measured figures in the documents are not used.
Independence caveat (R-232): the author's auto-loaded session memory held a one-line implementation finding about this IP (internal signals said to be unprotected).
It was not followed up and FM-05 names only signals that DESIGN.md names, but the authoring context was not fully clean; an independent review is advised.

## 1. Scope

In: safety intent at PARA_SAFETY_LEVEL 1 and 2; Hsiao SEC-DED with address; functional behaviour (summary); code coverage closure.
Out: ISO 26262 metrics and FTTI, multi-point and latent faults, transients on combinational nodes (except the forced points of section 4), clock/reset faults,
gate level (retention of `dont_touch` shadows and INV cells), STA, CDC/RDC, SRAM macro internals beyond the model, equivalence with 3RD.
Safety intent: a single-bit upset in **any** state element that leads to a wrong AXI response, data, ID or LAST, a wrong SRAM address, strobe or data, or a hang
must raise `o_safe_flt`, an `o_safe_src` bit or `o_safe_ue`. `o_safe_ce` alone is not an alarm.

Coverage configurations (BWE = SRAM_BYTE_WE, Gn = ECC GRAN, Ln = safety level, NB = banks, FD = FIFO depth):
K1 default; K2 BWE0 no ECC; K3 BWE0 RMW_FAST; K4 BWE0 G32; K5 BWE1 G8; K6 BWE1 G16; K7 BWE0 G32 L1; K8 BWE1 G8 L1; K9 BWE0 G32 L2; K10 BWE1 G8 L2;
K11 BWE0 G32 L2 NB2; K12 BWE0 G16 L1 NB4 FD2 AR-queue 0; K13 DATA_WD64 G64 BWE0 L0.
Campaign configurations, each at L1 and L2: S1 BWE0 G32; S2 BWE1 G8; S3 BWE1 G16; S4 BWE0 G32 NB2; S5 BWE0 G32 FD2 AR-queue 0.

## 2. Failure modes

| ID | Failure mode | Obligations |
|---|---|---|
| FM-01 | Upset gives wrong RDATA, RRESP, RID or RLAST with no alarm | OB-01, 02 |
| FM-02 | Wrong BID or BRESP, lost or extra B or R beat | OB-01, 02 |
| FM-03 | Wrong or spurious SRAM access; stored data corrupted and seen only later | OB-01, 02 |
| FM-04 | Hang, including one with no arbitration request pending (watchdog cannot see it) | OB-01, 02, 09 |
| FM-05 | Upset in state with no mechanism listed in DESIGN 6.1 (`reg_m`, `ret_*`, `reg_ret_achk`, `reg_ret_err`, `reg_rmw_bad`) | OB-01, 02 |
| FM-06 | Flip from one legal RMW phase to another escapes the state check | OB-07 |
| FM-07, 08 | FIFO entry/pointer/flag upset, or AW/AR head upset, consumed without alarm | OB-05, 06 |
| FM-09 | Complement copy not independent or not compared | OB-12 |
| FM-10 | Credit upset overflows the R FIFO or stalls reads without alarm | OB-08 |
| FM-11 | Watchdog silent, early, or fired by legal back-pressure | OB-09 |
| FM-12, 13 | Lockstep or duplicated-ECC compare misses a signal or a path | OB-10, 11 |
| FM-14, 15 | UE not signalled; alarm not sticky, wrong pulse, not cleared by reset, or false | OB-04, 13, 14, 20 |
| FM-16 | Classifier credits a miss as detected or drops a run | OB-03 |
| FM-17, 18 | Wrong check-bit count or matrix; single miscorrected, double or address error accepted | OB-15..20 |
| FM-19 | RMW merges wrong byte, rewrites untouched word, writes back a UE word, loses SLVERR | OB-21..23 |
| FM-20 | Wrong burst addressing, bank aliasing, loss under stall, stale state after reset | OB-24..27 |
| FM-21, 22 | Illegal configuration accepted or cycles added; coverage inflated by fault runs or averaging | OB-28..30 |

## 3. Method per obligation

| Obligations | Method | Reason |
|---|---|---|
| OB-05, 07, 08, 12 | formal + simulation | Small control state: golden/faulty miter with one free bit flip proves "difference implies alarm"; simulation shows system effect |
| OB-01..04, 06, 09..11, 13, 14, 20..27, 29 | simulation | Data paths and long sequences need an end-to-end scoreboard |
| OB-15..19, 28 | simulation (exhaustive per configuration) | Combinational code and elaboration checks can be enumerated |
| OB-30 | review | Judgement over merged measured reports |

Environment: project-local AXI4 BFM and passive monitor, reference memory, SRAM model with data and address fault hooks, SRAM-side access predictor, alarm latch.
The scoreboard compares every response and SRAM access and, at end of test, the whole memory image. All checkers stay on in every test; a white-box check that
must be off during injection is listed with scope and reason (R-241). Internal signal names are bound at integration and do not change expected results.

## 4. Fault-injection procedure

1. Site inventory: every state bit of the elaborated design per configuration (flops, FIFO storage, shadows, checkers), exported by a tool, not hand-picked.
   The injectable list must reconcile with it; each excluded bit needs a reason and an approver.
2. Timing: flip **between active clock edges** (after the falling edge, inputs stable), re-evaluate, read back, then clock. Never at the sampling edge.
3. Phases: each bit at each applicable phase: idle, read burst, full write, RMW c1, RMW c2, full or stalled FIFO. Storage bits are flipped while occupied.
4. Classes: *dangerous* = scoreboard error, protocol error or timeout (timing-only change is benign); *detected* = alarm rises after the injection and before the
   end of drain; *silent* = dangerous and not detected. Alarm before injection invalidates the run. Crash, X or unconfirmed flip = unresolved, never benign.
5. Report per site and level: injected, confirmed, benign, detected-benign, dangerous-detected, silent, unresolved, and detection latency (not gated, Q01).
6. A silent case is a failing obligation and a defect report; sites, checkers and classes are not changed to remove it (R-243).
7. Forces (OB-09 grant held inactive; OB-11 encoder/decoder output inverted): force table with signal, reason, rejected alternative, window, owner, removal (R-258).

## 5. ECC unit-test properties

Columns are obtained black-box from the encoder (walking one on data and address; linearity confirmed on random pairs) and judged by an independent Python model.
- Count: CB is the smallest r with 2^(r-1) - r >= GRAN + IDX (matches DESIGN 2); SRAM width = DATA_WD + NG*CB. At IDX 10: G8, G16, G32, G64 give CB 6, 6, 7, 8.
- Matrix: all data, address and check columns non-zero, distinct and of odd weight; check columns form the identity; data and address columns weigh at least 3.
- Clean word: zero syndrome, no sbe/ue/aerr, data unchanged. Single error: sbe, corrected, not ue. Double error: ue, not sbe. `aerr` implies `ue`; `sbe` and `ue` exclusive.
- Address: 1-bit difference gives ue and aerr; 2-bit gives ue. All wider differences are enumerated and reported by class (Q06). Triple data errors: report only.
- Row weights are reported (balance is not a stated requirement).

## 6. Tests and expected results

Common injection checks INJ (all `t_inj_*`): I1 flip confirmed between edges; I2 no alarm before it; I3 the named `o_safe_src` bit sets before end of drain;
I4 `o_safe_flt` rises and stays; I5 flag clears only on reset; I6 any dangerous effect has an alarm.

| Test (OB) | Expected results (at least five checks, R-286) |
|---|---|
| `t_ecc_matrix` (15, 16) | CB formula; width; distinct columns; odd weights; identity; linearity |
| `t_ecc_errors` (17-19) | clean word; single corrected; double ue; 1-bit address ue+aerr; 2-bit address ue; class exclusivity |
| `t_sfi_qual` (3) | each seeded wrong ID/LAST/B/SRAM write/hang is dangerous; level-0 control shows silent cases; masked alarms turn detected into silent; flip confirmed; fault-free twin clean |
| `t_sfi_l1`, `t_sfi_l2` (1, 2) | silent = 0; unresolved = 0; inventory reconciled; all phases hit; no pre-injection alarm; flips confirmed |
| `t_inj_ecc_ue` (4, 13) | INJ with bit 0; one `o_safe_ue` cycle per UE read; SLVERR; UE word unchanged on RMW; sources accumulate; reset clears |
| `t_inj_fifo` (5) | INJ with bit 1, per FIFO and field, including pointers and flags |
| `t_inj_head` (6) | INJ with bit 2, AW and AR, per head field |
| `t_inj_rmw_state` (7) | INJ with bit 3 |
| `t_inj_credit` (8) | INJ with bit 4 |
| `t_inj_wdog` (9) | INJ with bit 5; no alarm for stall up to PARA_SAFE_TMO; alarm for longer stall (exact cycle Q04) |
| `t_inj_lockstep` (10) | INJ with bit 6, main and shadow side |
| `t_inj_ecc_dup` (11) | INJ with bit 7, encoder and decoder, primary and shadow |
| `t_inj_compl` (12) | INJ I1, I2, I4, I5, I6 for every pair and side (source bit Q03) |
| `t_alarm_clean` (14) | `o_safe_flt`, `o_safe_src`, `o_safe_ce`, `o_safe_ue` stay 0; data correct; no hang |
| `t_axi_rand` (21, 24-26) | data and image match; ID, LAST, response correct; SRAM address and strobe as predicted; stable under stall; no read in an RMW slot; no overflow |
| `t_sram_err` (20, 22, 23) | CE data corrected with one pulse each; UE gives SLVERR; scrub of touched single error; untouched group not written; UE word not written; one SLVERR B, next burst OKAY |
| `t_reset_mid` (27) | outputs idle in reset; alarms cleared; no response from aborted burst; no SRAM write in reset; new traffic correct |
| `t_cfg_guard` (28) | error for FAST+ECC, L>0 without ECC, L>0 with G64, L>0 with DATA_WD 64; legal neighbour silent |
| `t_cycle_equiv` (29) | same cycle for AW, W, B, AR, R handshakes across L0, L1, L2 with equal RMW mode |
| `t_cov_merge` (30) | line, branch, toggle each > 90 %; fault runs absent from the merge; every source file listed; per-metric counts; exclusions approved |

Order: widest combinations first (`vlsit_verify_plan.py matrix vplan.csv`); `t_sfi_qual` must pass before any campaign. Seeds and finite timeouts are recorded.
Priority waveforms (R-283): `t_sfi_l2`, `t_sfi_l1`, the `t_inj_` tests wdog, ecc_dup, lockstep, rmw_state, fifo, head, then `t_sram_err`, `t_axi_rand`.

## 7. Closure criteria

- Line, branch and toggle each **above 90 %** on the RTL, Verilator, union by source point over K1-K13 functional and unit runs; never averaged; each shown with counts.
  Fault-injection coverage and results are reported separately and not merged. Exclusions need evidence and a named approver (R-257).
- Zero silent and zero unresolved on S1-S5 at L1 and L2; every `o_safe_src` bit seen set by its own directed test.
- All 30 obligations passing with source-bound evidence; no false alarm; each scoreboard and checker rejects at least one seeded fault.
- Questions that change an expected result are answered; a named engineer reviews tests and waveforms (R-284). Before any run: resource budget (R-277 to R-280).

## 8. Open questions (A/B; "rec" = recommendation; other answers welcome)

- Q01 Detection deadline? A (rec) any time before drain, latency recorded; B before the bad transfer handshakes, e.g. a wrong RDATA beat.
- Q02 Does an alarm raised only by the bench's final readback count? A (rec) no; B yes, e.g. UE found by the sweep.
- Q03 Which bit reports `hvalid`/`err` copies, R late bit, shadow pointers and shadow credit? A the protected structure (2, 2, 1, 1, 4); B bit 6. Which 16 control outputs are compared?
- Q04 Watchdog: what are `req` and `progress`, TMO range, exact firing cycle? May RREADY low beyond TMO fire it? A never; B yes, the integrator bounds stalls.
- Q05 Does `o_safe_flt` rise with `o_safe_src` or one cycle later (DESIGN 7)? At L0 are `src`/`flt` tied 0? A one later, tied 0; B same cycle.
- Q06 DESIGN 5 says any other address gives a non-zero syndrome. With CB 6-8 < IDX 10 some multi-bit differences must give zero. A (rec) guarantee 1 and 2 bits, fix the text; B stronger code.
- Q07 "Uninitialised word is read as ue" cannot hold for every content (with a linear code, all-zero at index 0 is valid). A (rec) require initialisation only; B code has an offset, state it.
- Q08 `wstrb=0` with BWE=0: DESIGN 4's definition says not partial, its next sentence says partial. A (rec) memory unchanged, OKAY, whichever path; B define otherwise.
- Q09 Which address bits select the bank, are they in the ECC index, which NB values are legal (K12 assumes 4)?
- Q10 Response to 4 KB crossing, illegal WRAP length, unaligned, exclusive access; ordering and arbitration policy (3RD documents were not an input)? AXI4 revision?
- Q11 Port list, clock/reset names and polarity, SRAM read latency, memory content after reset mid-RMW, unit-level ECC ports?
- Q12 A silent case in FM-05 state: A (rec) design defect; B accepted residual with approver.
- Q13 Coverage: A (rec) union by module source point, unit runs included; B per instance. How does the installed Verilator separate branch from line? Who approves exclusions?
- Q14 Legal ranges of DATA_WD, GRAN, IDX_WD, FIFO depths, AR queue depth? K12/K13 may be adjusted.
- Q15 Is a qualified AXI4 VIP or protocol checker available (R-254)? None was searched for here.
