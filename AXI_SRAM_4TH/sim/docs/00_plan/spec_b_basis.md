# Basis of the expected values

"S" = stated by the specification (section given). "J" = my judgement.
Bits: 0 UE, 1 FIFO, 2 head, 3 RMW/accumulator/return path, 4 credit, 5 watchdog, 6 lockstep, 7 ECC copy (6.3).

## 1. Fault classes

MAY bits are in general J: they are the secondary effects that a careful reader would accept after the upset has corrupted behaviour. A bit left out of MAY is one for which I see no legitimate path; if it appears, review it.

| Class | MUST / ANY | MAY (all J) |
|---|---|---|
| UE_READ | bit 0: S (6.3 bit 0; 5 "Read") | none: a bad word is not an internal fault |
| UE_RMW | bit 0: S (4 "uncorrectable is not written back", 6.3) | none |
| FIFO_ENTRY | bit 1: S (6.1 FIFO parity, 6.3) | bit 2 (corrupt AW/AR entry reaches a head), bit 5 (corrupt length stalls) |
| FIFO_POINTER, L1 | bit 1: S (6.1 pointer parity) | bits 2 to 5: stale or lost entries |
| FIFO_POINTER, L2 | ANY bit 1 or 6: J (A1) | same |
| FIFO_FLAG | as FIFO_POINTER: S (flag-versus-pointer check) / J at L2 | same |
| FIFO_PTR_SHADOW | L2 only: S (6.1); ANY bit 1 or 6: J (A1) | none: a shadow upset must not disturb function |
| HEAD_STATE | L1 bit 2: S (6.1 head parity). L2 bit 6 as well: S for "registered comparators of the heads"; that every head field is compared is J | bit 3 (err-copy source not stated, A2), bit 5 |
| HEAD_VALID | detection: S (6.1 complement copy); ANY bit 2 or 3: J (A2). L2 bit 6: J (valid flag is compared) | bits 1, 5 |
| HEAD_VALID_COPY | ANY bit 2 or 3: J (A2) | none: the copy drives no function |
| UE_ACCUM, UE_ACCUM_COPY | bit 3: S (6.3 "UE accumulator complement broken") | L2 main only: bit 6 (a compared output could differ) |
| RMW_PHASE | bit 3: S (6.3). L2 bit 6: J (RMW control is shadowed, 6.1, but the list of the 16 outputs is not given, A4) | bits 0, 1, 4, 5: spurious or lost RMW step |
| RMW_PHASE_COPY | bit 3: S | none |
| RET_TAG | bit 3: S (6.3) | bit 1 (entry stored with a bad tag), L2 bit 6 |
| RET_BANK | bit 3: S (6.3) | bit 0 (wrong bank data fails ECC), bit 1, L2 bit 6 |
| MERGE_REG, MERGE_COPY | bit 3: S (6.3) | none: data path only |
| CREDIT | bit 4: S (6.3) | bit 1 (R FIFO overrun), bit 5 (reads starve), L2 bit 6 |
| CREDIT_SHADOW | L2 only; ANY bit 4 or 6: J (A3) | none |
| SHADOW_HEAD | L2 bit 6: S (6.1, 6.3) | bits 2, 3: the shadow's own checkers may be connected |
| SHADOW_CTRL | L2 bit 6: S; applies when the state reaches a compared output | bits 3, 4 |
| ECC_ENC_COPY, ECC_DEC_COPY | L2 bit 7: S (6.1, 6.3) | bit 0 (the main copy was the one disturbed) |
| WATCHDOG | bit 5: S (6.1, 6.3) | L2 bit 6 (the injected block disturbs only the main arbiter) |

## 2. Constants

| Constant | Value | Basis |
|---|---|---|
| EXP_FLT_MAX_LAG | 1 | J: flt is "Registered" (3), no cycle count given |
| EXP_UE_PULSE_CYCLES | 1 | S (3 "One-cycle pulse") |
| EXP_CE_SETS_FLT | 0 | J from 6.3: no source bit for a corrected error |
| EXP_WD_QUIET_MARGIN | 2 | J: limit is TMO + 1 (6.1) |
| EXP_WD_FIRE_MARGIN | 4 | J: TMO + 1 plus off-by-one and input registering |
| EXP_CB_G8 / G16 / G32 / G64 | 6 / 6 / 7 / 8 | S (2 "Derived"): GRAN + IDX = 18, 26, 42, 74 |
| EXP_WSTRB0_CHANGES_MEM | 0 | S (4 "a beat with wstrb = 0 writes nothing", "Only the macro strobe groups that contain a strobe bit"); applied to all configurations J |
| EXP_UE_PARTIAL_WRITES_WORD | 0 | S (4) |
| EXP_SBE_PARTIAL_SCRUBS | 1 | S (4 "implicit scrub") |
| EXP_ADDR_DIFF1_MUST_UE | 1 | S (5 "all single-bit address errors flagged ue+aerr") |
| EXP_ADDR_DIFF2_MUST_NONZERO | 1 | S (5 "one or two word-index bits gives a non-zero syndrome") |
| EXP_ADDR_DIFF3_GUARANTEED | 0 | S (5 "Larger address differences are not guaranteed") |
| EXP_SRC_AT_L0 | 00 | S (6.3 level column, 6.1 QM "none") |
| EXP_SRC_AFTER_RESET | 00 | S (3 "sticky until reset") |
| EXP_WSTRB0_BRESP | OKAY | J (AXI practice) |
| EXP_UE_PARTIAL_BRESP | SLVERR | S (4) |
| EXP_NEXT_BURST_BRESP | OKAY | S (4 "cleared at the B push") |

## 3. Ambiguities and contradictions

- A1. Source bit of the level-2 pointer shadows is not stated. 6.1 says they replace the level-1 pointer check (bit 1); they are also a shadow comparison (bit 6).
- A2. Source bit of the complement copies of hvalid and of err is not stated: 6.3 bit 2 says "head-state parity" only, and bit 3 does not list them. The err copy appears in 6.2 but not in the 6.1 level list, so its level is also implicit.
- A3. Source bit of the shadow credit counter is not stated (4 or 6).
- A4. The "16 control outputs" compared by the lockstep are not listed, so which upsets must raise bit 6 cannot be derived exactly.
- A5. Contradiction in section 4: with BYTE_WE = 0 a beat with some strobes is partial, yet "with ECC and byte code words nothing is partial". With BYTE_WE = 0 the macro has one group (MGW = 1), so the second sentence can hold only for BYTE_WE = 1 (section 2 says the same). J: GRAN = 8 with BYTE_WE = 0 does RMW.
- A6. "A touched word that is uncorrectable": SRAM word or code word is not said when NG > 1. Open: whether a bad code word that is fully overwritten, or untouched, blocks the write, pulses o_safe_ue or gives SLVERR.
- A7. "With MGW = 1 (no strobe) all groups are written": MGW is also 1 for GRAN = DATA with a strobed macro.
- A8. Watchdog: "request pending" and "no progress" are not defined. Whether AXI back-pressure counts is not said. J: it must not, because the flag is sticky with no clear input.
- A9. Watchdog limit: section 2 says PARA_SAFE_TMO, 6.1 says PARA_SAFE_TMO + 1; the counting start with registered inputs is not defined.
- A10. Section 4: "ECC and the safety levels do not change these figures (measured at level 2)" cannot apply to the FAST column, which requires ECC off.
- A11. Whether the AR transaction queue counts as a FIFO for parity and pointer protection is not said. J: it does.
- A12. RMW_FAST = 1 with ECC, and GRAN not dividing DATA: no reaction is specified (the time-0 $error is stated only for the safety-level limits).
- A13. Level 0 behaviour of o_safe_flt is implied only. J: stays 0.
- A14. o_safe_ce on an RMW read is not stated explicitly. J: it pulses.
- A15. No detection latency is specified for any mechanism, and no behaviour of the bus after a detected internal fault.
- A16. Per-beat versus per-burst read error response is not stated. J: only the beat of the bad word is SLVERR.

## 4. Disclosure

Files opened: only `spec.md` (kept here as `spec_b_input.md`). No other file or folder was opened, listed or searched; no web; no tool run on a design. Files written: `expected.svh`, `testplan.md`, `basis.md` in the same folder.

Context items present before the task that mention this design, word for word:

1. From the auto-memory index (MEMORY.md):
   "- [AXI_SRAM_4TH state](axi-sram-4th-state.md) — 2026-12-08: PR #2 open (not merged) fixes safety bugs still on main (PR #1 fault claim was false); INTEGRITY_HOLD until engineer review; spec-only agents see this line unless it is neutralized before session start"
2. From the environment block:
   "Primary working directory: (the AXI_SRAM_4TH folder of the repository)"
   "Is a git repository: false"

Borderline item (does not name this design; it concerns the cell-name prefix seen in 6.2):
   "- [VLSIT_CELL basic cells + R-032](vlsit-cell-models-r032.md) — 52 cell trong 000_Common/rtl_cells, rule R-032, cell_tests, đã đổi tên EX_SYNC_* và EX_SRAM thành VLSIT_CELL_*"

The linked memory files were not opened. Item 1 was seen and cannot be unseen: it tells the reader that safety bugs were found in this design. It names no mechanism, signal or value, and no value above was chosen from it. The independence claim should still be stated with this exposure.
