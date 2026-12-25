# INTEGRITY_HOLD - AXI_SRAM_4TH fault-injection results (2026-12-07)

**Status: LIFTED on 2026-12-26** by decision of the repository owner, after the owner's review of the
verification. See "Hold lifted" at the end. The sections in between are kept as written at their dates, so
statements there that the hold stays are history.

AI-generated record.

## The earlier claim was false
"Level 1: 155/155 and level 2: 155/155, 148/148 dangerous injections detected, silent 0" is wrong.
Do not rely on it.

## Root cause
`verification/tb_axi_sram4.sv:726` injects at `posedge clk`, racing with the DUT flops. For a flop
that is rewritten every cycle the flip is overwritten before anything samples it, so the case is
counted as "masked" (Icarus), or the outcome depends on the simulator (Verilator).

## Second root cause, found later the same day
The detection flag of the campaign was set by `always @(posedge clk) ... det_any <= 1` and cleared by the
test task with `det_any = 0` at the same rising edge. The alarm outputs stay high until reset, so the
non-blocking set of the previous case overrode the clear: once one case raised an alarm, following cases
were counted as detected. Seen on Icarus (mutant with the RMW copy compare removed: the `rmw_bad` site
reported 8 of 8 detected, and 0 of 4 when run alone). The table below was measured with this race still in
the testbench, so its silent counts are lower bounds. Every campaign was repeated after the fix (current
numbers: `docs/verification_report.md`).

## Measured with injection at the falling edge (scratch copy of the testbench, 288 injections per run)
| Simulator | Level | Seeds | Silent dangerous | Sites |
|---|---|---|---|---|
| Verilator | 1 | 31..35 | 6..10 per run | `reg_ret_id`, `reg_ret_last` only |
| Verilator | 2, 2 (GRAN=8) | 31..35 | 6..10 per run | `reg_ret_id`, `reg_ret_last` only |
| Icarus | 2 | 31 | 12 of 195 (93.8 % detected) | `ret_id` 7, `ret_last` 5 |

`reg_ret_id` and `reg_ret_last` (`rtl/m_vlsi_sram_ctrl.sv:96-97,412-413`) drive RID and RLAST and
have no protection at any safety level: a single upset gives a wrong RID or RLAST with no alarm.

## Affected statements
`doc/DESIGN.md` sections 9 and 10, `doc/BUG_FIX_REPORT.md` and `README.md`: corrected on branch
`fix/axi-sram-4th-ret-protection`. Still carrying the false figures: commit fe5a9ee message and the PR #1
text (history, not rewritten); `verification/results/sfault_final_*.log` (kept unchanged as the original
evidence).

## State after the repair (2026-12-08)
The table above showed two registers; the repaired testbench showed that five registers (and, at level 1,
the two phase flags) had no check. All were protected, a level-2 false alarm after reset was fixed, and all
campaigns were repeated: no silent upset at levels 1 and 2 in the listed sites
(`docs/verification_report.md`).

**The hold is NOT lifted.** R-285 needs fresh reruns (done) and an engineer's review (not done).
Owner of that review: not assigned.

## Also open
The campaign has 47 hand-picked sites and does not enumerate every flop (checker, parity, complement and
shadow flops are not injected). Evidence of the diagnosis: `runs/diag_20261207/`; of the check of the
testbench against the old RTL: `runs/qual_20261207/`.

## After the specification-derived campaign (2026-12-08)
A test plan and expected alarm sources written from the behaviour specification only were run
(`docs/verification_report.md` 4.0). 22 of 24 obligations pass. SP-13 and SP-17 **fail at level 2** (some
upsets not reported by lockstep; no wrong result observed) and the expected values were not changed. The
campaign also found F27 (safety outputs undriven without the AR queue), now fixed. The hold stays.

## After F28 (2026-12-08)
The beat counter was added to the lockstep compare and the campaign repeated with two sets of expected
values: 24 of 24 obligations pass. 5 upsets of a shadow flop never used again are counted as not exercised,
a classification added after the failure. **The hold stays**: no engineer has reviewed the work.

## Hold lifted (2026-12-26)
| Condition of R-285 | State |
|---|---|
| Fresh reruns | Done, last on the RTL with F36 on 2026-12-25 and 2026-12-26 (`../doc/BUG_FIX_REPORT.md`, section F36) |
| Review | Done: the repository owner stated on 2026-12-26 that they reviewed the verification |
| Decision | The repository owner lifted the hold on 2026-12-26 |

The repository holds no separate review minutes; this entry records the owner's statement.

Lifting the hold does not change these points:
- The figures of PR #1 (155/155 and 148/148) remain false and must not be used.
- Fault injection covers hand-picked sites, not every flop.
- It is not a sign-off and not an ISO 26262 certification. The items that still block a sign-off are in
  `docs/verification_report.md`, section 13.2.
