# Basis of the expected values

## Files read

- `spec_extract.md` (the only file opened)

No other file or folder was opened, listed or searched. No web access, no tool run on the design. `spec_expected.svh` has not been compiled.

## Context disclosure

The session context held two items naming this design, neither with any behaviour, implementation or test fact. Neither was followed up.

- Auto-memory index line: "- [AXI_SRAM_4TH state](axi-sram-4th-state.md) — project notes"
- Environment working directory: the `AXI_SRAM_4TH/verification` folder of the repository

## Rule used for the alarm masks

- MUST: the specification names both the mechanism and the source bit.
- ANY: the specification names the mechanism but not (or not uniquely) the bit.
- MAY: bits that a corrupted functional state can plausibly trip as a consequence. The specification says nothing about consequences, so every non-zero MAY is the author's judgement, not a specification statement.
- Bits 6 and 7 exist only at level 2 (6.3), so no level 1 mask contains them.

## Alarm classes

| Class | What the specification says (own words) | Choice |
|---|---|---|
| UE_READ | An uncorrectable word read gives SLVERR and a UE pulse (5); bit 0 is the uncorrectable ECC source from level 1 (6.3). | MUST 01 |
| UE_RMW | An uncorrectable word met by RMW is not written, pulses UE, and the burst gets SLVERR (4). | MUST 01 |
| FIFO_ENTRY | Level 1 puts parity on FIFO entries (R: per 16 bits); level 2 per byte; bit 1 (6.1, 6.3). | MUST 02 |
| FIFO_POINTER | Level 1 has pointer parity, bit 1. Level 2 replaces the pointer check with shadows, whose bit is not named. | L1 MUST 02; L2 ANY 42 |
| FIFO_FLAG | Level 1 checks flags against pointers; level 2 has shadow flags. | L1 MUST 02; L2 ANY 42 |
| FIFO_PTR_SHADOW | Shadows exist only at level 2; bit not named. | L2 ANY 42 |
| HEAD_STATE | Head state has parity (bit 2); level 2 also compares the heads of the two chains (bit 6). | L1 MUST 04; L2 MUST 44 |
| HEAD_VALID, HEAD_VALID_COPY | The flag of both generators has an inverted copy that is compared. No row of 6.3 mentions it. | ANY 0C |
| UE_ACCUM, copy | An inverted copy is compared; bit 3 names the broken complement. | MUST 08 |
| RMW_PHASE, copy | Phase state is checked and flags have inverted copies; bit 3. | MUST 08 |
| RET_TAG, RET_BANK | State between read issue and use is checked; bit 3 names tag and return bank. | MUST 08 |
| MERGE_REG | The merged word is checked; bit 3 names the merge register. | MUST 08 |
| MERGE_COPY | The specification never says the merged word has a second copy. | L1 ANY 08; L2 ANY 88 |
| CREDIT | A read-credit invariant is checked, bit 4. | MUST 10 |
| CREDIT_SHADOW | Level 2 has a shadow credit counter; bit not named. | L2 ANY 50 |
| SHADOW_HEAD, SHADOW_CTRL | Level 2 compares heads and 16 control outputs of a shadow chain; bit 6. | L2 MUST 40 |
| ECC_ENC_COPY, ECC_DEC_COPY | Level 2 duplicates encoder and decoder and compares; bit 7. | L2 MUST 80 |
| WATCHDOG | No progress with a pending request beyond the limit is reported on bit 5. | MUST 20 |

## Other values

| Name | Basis (own words) |
|---|---|
| EXP_FLT_MAX_LAG = 2 | The flag is registered and driven by a monitor holding the sources; no latency is given. UNSPECIFIED. |
| EXP_SRC_AT_L0 = 00 | Level 0 has no mechanisms, and each source bit applies from level 1 or 2. |
| EXP_SRC_AFTER_RESET = 00 | Sources are sticky and only reset clears them. |
| EXP_UE_PULSE_CYCLES = 1 | The UE output is a one-cycle pulse. |
| EXP_CE_SETS_FLT = 0 | The flag means a safety mechanism fired; corrected errors have no source bit. |
| WD margins = 8 | Only the limit is given, not the exact start or end of counting. UNSPECIFIED. |
| Check bits 6, 6, 7, 8 | Hsiao SEC-DED needs distinct odd-weight columns for data, address and check bits: data + 10 + r must fit in 2^(r-1). This gives 6, 6, 7, 8 for 8, 16, 32, 64, inside the stated 6 to 8. The 8-bit case also relies on that stated range. |
| WSTRB0 OKAY, no change | A beat with no strobe writes nothing; the response is not stated. UNSPECIFIED response. |
| UE partial: SLVERR, no write | Stated in the RMW rules. |
| Next burst OKAY | The error is remembered only until the failed burst's B response. |
| SBE partial scrubs = 1 | Single-bit errors in a touched word are corrected and written back. |
| Address difference 1 / 2 / 3 | One bit is flagged uncorrectable; two bits give a non-zero syndrome (not necessarily uncorrectable); more is not guaranteed. |

## Ambiguities, contradictions and gaps

1. **Section 4 on byte code words conflicts with itself.** The definition of partial is per macro strobe group, so with no strobe (BYTE_WE=0) a subset of strobes is partial. The same paragraph, right after the BYTE_WE=0 case, says that with ECC and GRAN=8 nothing is partial. Section 2 says byte writes avoid RMW only when the macro has one strobe per code word. The plan takes the section 2 reading and, in any case, requires unstrobed bytes to be preserved.
2. Head-valid copy mismatch has a mechanism (6.1) but no source bit (6.3).
3. Level 2 pointer shadows, shadow flags and shadow credit counter: no source bit is named.
4. "Level 1 except the pointer check": unclear whether the flag-versus-pointer check is removed together with pointer parity.
5. Head parity "one bit per 4 low address bits plus one for the rest": "the rest" may mean the remaining head state or only the remaining address bits. The plan assumes all head state is covered.
6. Level 2: which head fields are compared and which are the "16 control outputs" is not listed.
7. How the merged word and the RMW uncorrectable flag are checked is not stated.
8. Watchdog: "progress" and "request pending" are not defined. It is unclear whether long AXI back-pressure or a missing W beat must, may or must not fire it. A legal but slow master could set a sticky safety flag.
9. Latency from corrupted state to alarm is not given for any mechanism. Whether state that is never used must be detected is not given.
10. "Touched word uncorrectable": with several code words per SRAM word and BYTE_WE=1, unclear whether an uncorrectable code word that is not strobed raises an error, and whether other strobed code words of the same word are still written.
11. "With MGW=1 (no strobe) all groups are written": MGW=1 also arises with a strobed macro and one code word per word (DATA_WD = GRAN), where a wstrb=0 beat must still write nothing.
12. The other beats of a burst containing an uncorrectable word are not explicitly said to be written; the plan infers that they are.
13. "All double-bit errors flagged" must mean two errors in one code word; one error in each of two code words is two corrections.
14. `o_safe_ue` is described as "a word was read (SLVERR returned)"; for RMW the SLVERR is on B. Adjacent bad beats would give a high level longer than one cycle, so pulses must be counted by cycles.
15. Whether `o_safe_ce` pulses for a correction made inside an RMW is only implied by the port description; SP-07 requires it.
16. Level 0 behaviour of `o_safe_flt`, `o_safe_ce` and `o_safe_ue` is not stated outright.
17. Illegal combinations other than the safety-level ones (for example RMW_FAST=1 with ECC) have no stated behaviour.
18. The extract refers to a predecessor ("3RD") and has no section 6.2. Base AXI behaviour (burst types, unaligned and narrow transfers, ordering between reads and writes, error responses other than ECC, reset behaviour) is not specified.
19. `RPW`, `pending`, `LPARA_SDW` and `LPARA_MGW` are used without full definitions.
20. Steady-state cycle counts (3 and 2 per partial beat) do not say under which conditions they hold, for example with competing reads or ECC pipeline settings.
