# Test plan derived from the behaviour specification only

Source: `spec_extract.md`. Expected values: `spec_expected.svh` (`include it in the testbench).

## Common bench

- AXI4 master BFM with random bursts, strobes, IDs and ready/valid gaps. Unless an obligation says otherwise, every gap is at most `PARA_SAFE_TMO/4` cycles.
- Behavioural SRAM model, one array per bank, with backdoor read, write and bit flip. The whole array is initialised with valid code words before the first read (write sweep through the DUT, then checked).
- Reference byte memory and scoreboard (data, RRESP, BRESP, RID, BID, RLAST, one B per write burst).
- Monitor of `o_safe_ce`, `o_safe_ue`, `o_safe_flt`, `o_safe_src` every cycle.
- Every wait has a timeout. A timeout is a FAIL unless the obligation expects a hang after fault injection.

## Configurations

| Name | Parameters (others default) |
|---|---|
| Q0 | no ECC, BYTE_WE=1, LEVEL=0 |
| R3 | no ECC, BYTE_WE=0, RMW_FAST=0 |
| R2 | no ECC, BYTE_WE=0, RMW_FAST=1 |
| E32 / E16 / E8 | ECC_EN=1, GRAN=32/16/8, LEVEL=0, run with BYTE_WE=0 and 1 |
| E64 | DATA_WD=64, ECC_EN=1, GRAN=64, LEVEL=0 |
| S1 / S2 | ECC_EN=1, GRAN=32, LEVEL=1 / 2, BYTE_WE=0 and 1 |
| S1x / S2x | S1/S2 with GRAN=16 and 8, NUM_BANKS=2 |

## Alarm check procedure ALM(C, L)

Used by the fault obligations. Each injection starts from reset.

1. Run the same traffic once without injection. `o_safe_src` must stay 0, otherwise the case is invalid.
2. Flip one bit of the named state once (or force as stated), at a time when that state is live. Confirm by reading the node that the flip took effect, and confirm that the state is later used or compared. An injection that was never live is reported as NOT EXERCISED, not as PASS.
3. Observe until the traffic ends or `PARA_SAFE_TMO + 32` cycles pass. Accumulate `src`.
4. PASS only if all hold:
   - `(src & EXP_C_MUST_L) == EXP_C_MUST_L`
   - `EXP_C_ANY_L == 0` or `(src & EXP_C_ANY_L) != 0`
   - `(src & ~(MUST | ANY | MAY)) == 0`
   - `o_safe_flt == 1` no later than `EXP_FLT_MAX_LAG` cycles after the first `src` bit (when `src != 0`)
   - no bit of `src` returns to 0, and `flt` does not fall, before reset

Repeat each class over several bit positions, several instances (all FIFOs, both AW and AR sides, all banks) and several times of injection.

## Obligations (ordered by risk)

### SP-01 Partial writes never corrupt data
- Spec: 2, 4. Config: Q0, R3, R2, E32, E16, E8 (BYTE_WE 0 and 1), E64, S1, S2, S2x.
- Stimulus: at least 5000 random bursts, every strobe pattern, INCR bursts, back-to-back partial beats to the same word, reads mixed with writes to the same and to other addresses and banks. Include BYTE_WE=0 with GRAN=8 and partial strobes.
- Pass: every read byte equals the reference (for a read overlapping an outstanding write, old or new value per byte of a completed beat is accepted); at the end the backdoor data field of every word equals the reference; all responses OKAY; no `ce`, no `ue` pulse.

### SP-02 Uncorrectable word met by a partial write
- Spec: 4, 3, 6.3. Config: E32 (BYTE_WE 0 and 1), E16 with BYTE_WE=0, S1, S2. ALM class UE_RMW at S1/S2.
- Stimulus: flip two bits of one code word in a touched word. Issue (a) a single partial beat, (b) a burst where the bad word is the first, a middle and the last beat, then a clean burst immediately after, same ID and different ID, (c) a full-strobe write over a bad word, (d) a wstrb=0 beat over a bad word.
- Pass: (a)(b) `BRESP == EXP_UE_PARTIAL_BRESP`, exactly one B for the burst, stored bad word bit-identical to before (data and check bits), other beats of the burst stored correctly, one `ue` pulse per bad word of `EXP_UE_PULSE_CYCLES`, following clean burst `BRESP == EXP_NEXT_BURST_BRESP`. (c) word overwritten with a valid code word, OKAY, no `ue`. (d) memory unchanged (response and `ue` recorded only, unspecified).
- At level 0, `src == EXP_SRC_AT_L0`.

### SP-03 No false alarm without a fault
- Spec: 3, 4, 6.1, 6.3. Config: S1, S2, S1x, S2x, also FIFO depths 4 and 16, AR_QUEUE_DEPTH 0 and 4.
- Stimulus: long random traffic with partial writes, full and empty FIFO conditions (RREADY, BREADY, WVALID, AWVALID gaps, each at most `PARA_SAFE_TMO/4`), many pointer wraps, 4 KB region ends, reset in the middle of traffic.
- Pass: `src == 0` and `flt == 0` in every cycle; no `ce` or `ue` pulse; scoreboard clean.

### SP-04 Uncorrectable word on a read
- Spec: 5, 3, 6.3. Config: E32, E16, E8, E64, S1, S2. ALM class UE_READ.
- Stimulus: double flip in one code word; read as a single beat, inside a burst, two bad words in adjacent beats, with RREADY stalled.
- Pass: RRESP=SLVERR (2'b10) exactly on the bad beats, OKAY on all others; RID and RLAST correct; total `ue` high cycles equals number of bad words times `EXP_UE_PULSE_CYCLES`; stored word unchanged; level 0: `src == EXP_SRC_AT_L0`.

### SP-05 Every single-bit error is corrected
- Spec: 5, 3. Config: E8, E16, E32, E64, S1, S2.
- Stimulus: exhaustively flip each data and check bit of each code word of a word, one at a time, then read. Also one flip in each of two different code words.
- Pass: read data equals reference, RRESP=OKAY, `ce` pulses once for one cycle, no `ue`; `src == 0`; `flt == EXP_CE_SETS_FLT`.

### SP-06 Every double-bit error in a code word is flagged
- Spec: 5. Config: E8, E16, E32, E64.
- Stimulus: all pairs of positions (data and check) within one code word, on at least two data values and two addresses.
- Pass: RRESP=SLVERR and a `ue` pulse for every pair. Never OKAY.

### SP-07 Implicit scrub on partial write
- Spec: 4. Config: E32 (BYTE_WE 0 and 1), E16, E8 (BYTE_WE 0), S1, S2.
- Stimulus: one flip in each position of a touched code word (strobed byte, unstrobed byte, check bit), then a partial write, then backdoor read, then AXI read. With BYTE_WE=1 and GRAN=16 or 8 also put a flip in an untouched code word.
- Pass (`EXP_SBE_PARTIAL_SCRUBS`): touched code words hold the valid code word of the merged data; BRESP=OKAY; a `ce` pulse seen; later read gives no `ce`. Untouched code words (BYTE_WE=1) are bit-identical to before.

### SP-08 Address is part of the code word
- Spec: 5. Config: E32, E8, E64, S1.
- Stimulus: backdoor copy the stored word of address A to address B, read B. Word-index difference of exactly 1 bit (all 10), exactly 2 bits (all 45), and random 3 or more bits.
- Pass: 1 bit: RRESP=SLVERR and `ue`. 2 bits: not silent (SLVERR with `ue`, or a `ce` pulse). 3 or more: record only, never a FAIL.

### SP-09 Strobe handling and the definition of a partial beat
- Spec: 4, 2, 3. Config: Q0, R3, R2, E32, E16, E8, each with BYTE_WE 0 and 1 where legal.
- Stimulus: every wstrb value on a known word, including 0, alone and inside a burst; monitor SRAM port.
- Pass: wstrb=0: memory unchanged and `BRESP == EXP_WSTRB0_BRESP`. Only strobe groups holding a strobe bit are changed in the array. BYTE_WE=0: `o_sram_wstrb` is 1 bit and constant 1. A beat that is not partial (BYTE_WE=1 without ECC; BYTE_WE=1 with GRAN=8; all strobes set) causes no SRAM read access for that address.

### SP-10 RMW against concurrent reads, and the credit invariant
- Spec: 4. Config: R3, R2, S1, S2x with NUM_BANKS 1 and 2.
- Stimulus: saturating reads while partial writes run, same and different banks, RREADY stalled so the R FIFO fills.
- Pass: RMW reads never appear on the R channel (R beat count equals requested beats); no deadlock; `credit + R FIFO count + pending == 2**RPW` sampled every cycle (white box); no normal read issued in the cycle of `rmw_start`; no read of the bank in its forced RMW write cycle.

### SP-11 FIFO entry parity
- Spec: 6.1, 6.3. Config: S1, S2, S1x, S2x. ALM class FIFO_ENTRY.
- Stimulus: flip each bit position of an occupied entry, in every FIFO (AW, AR, W, R, B and the AR queue), then drain it.
- Pass: ALM.

### SP-12 FIFO pointers, flags and pointer shadows
- Spec: 6.1. Config: S1, S2. ALM classes FIFO_POINTER, FIFO_FLAG, FIFO_PTR_SHADOW (S2 only).
- Stimulus: flip each bit of read and write pointers, each empty and full flag, each shadow, with the FIFO empty, partly filled and full.
- Pass: ALM.

### SP-13 Head state and head-valid flag
- Spec: 6.1, 6.3. Config: S1, S2. ALM classes HEAD_STATE, HEAD_VALID, HEAD_VALID_COPY.
- Stimulus: flip every bit of address, ID, count, last and error state of AW and AR heads during a long burst; flip head-valid and its copy, both when valid and when idle.
- Pass: ALM. Report any head field whose flip gives `src == 0`.

### SP-14 State held between a read issue and its use
- Spec: 6.1, 6.3. Config: S1, S2, S1x, S2x (NUM_BANKS=2 for the return bank). ALM classes RET_TAG, RET_BANK, MERGE_REG, MERGE_COPY.
- Stimulus: flip returning ID, last, error flag, return bank, each bit of the merged word register and of its copy, and the RMW uncorrectable flag (both directions), in the cycle between issue and use.
- Pass: ALM. For the RMW uncorrectable flag require `src[3] == 1` and nothing outside bits 0 and 3 (and 6 at L2). If no second copy of the merged word exists, MERGE_COPY is NOT EXERCISED.

### SP-15 Burst error accumulator and RMW phase flags
- Spec: 4, 6.1, 6.3. Config: S1, S2. ALM classes UE_ACCUM, UE_ACCUM_COPY, RMW_PHASE, RMW_PHASE_COPY.
- Stimulus: flip each of the four during partial-write bursts, including an accumulator that already holds an error (1 to 0).
- Pass: ALM. In the 1 to 0 case a BRESP of OKAY is accepted only if `src[3] == 1` no later than the B handshake plus `EXP_FLT_MAX_LAG`.

### SP-16 Read-credit counter and its shadow
- Spec: 4, 6.1. Config: S1, S2. ALM classes CREDIT, CREDIT_SHADOW (S2 only).
- Stimulus: flip each bit of the counter and of the shadow, with the R FIFO empty, partly full and full.
- Pass: ALM.

### SP-17 Lockstep shadow of the control chain
- Spec: 6.1, 6.3. Config: S2, S2x. ALM classes SHADOW_HEAD, SHADOW_CTRL.
- Stimulus: flip state in each shadow block (both beat generators, arbiter, bank arbiter, RMW control) during contended read and write traffic; also force single main control signals to differ.
- Pass: ALM for shadow flips. Data and responses remain equal to the reference (the shadow drives no function).

### SP-18 Duplicated ECC encoder and decoder
- Spec: 6.1, 6.3. Config: S2, S2x. ALM classes ECC_ENC_COPY, ECC_DEC_COPY.
- Stimulus: force one output bit of the main, then of the second, encoder and decoder to the inverse for one cycle in which it is used (full write, RMW write, read, RMW read). Also one forced cycle in which the block is idle.
- Pass: ALM for used cycles. Idle cycle: record only.

### SP-19 Arbitration watchdog
- Spec: 6.1, 6.3, 2. Config: S1, S2 with SAFE_TMO 64 and 32. ALM class WATCHDOG.
- Stimulus: with a read request pending, then a write request pending, force the internal grant off for (a) `TMO - EXP_WD_QUIET_MARGIN`, (b) `TMO + EXP_WD_FIRE_MARGIN` cycles; (c) several (a) stalls separated by one cycle of progress; (d) long idle with no request, `4*TMO`.
- Pass: (a)(c)(d) `src[5] == 0`. (b) ALM. Record only, no verdict: behaviour under RREADY, BREADY or WVALID held longer than the limit.

### SP-20 Sticky monitor and reset
- Spec: 3, 6.1. Config: S1, S2.
- Stimulus: raise two different sources one after another, continue clean traffic for 1000 cycles, then reset, then clean traffic.
- Pass: bits accumulate and never clear without reset; `flt == 1` throughout and within `EXP_FLT_MAX_LAG` of the first bit; after reset `src == EXP_SRC_AFTER_RESET` and `flt == 0`, and both stay so.

### SP-21 Level 0 raises nothing
- Spec: 6.1, 6.3. Config: Q0, E32, E8.
- Stimulus: SBE, DBE, address swap and long stalls.
- Pass: `src == EXP_SRC_AT_L0` and `flt == 0` always; `ce` and `ue` still behave as in SP-04 and SP-05 when ECC is on.

### SP-22 Illegal safety configurations are reported
- Spec: 2. Config: LEVEL=1 and 2 with each of: ECC_EN=0; GRAN=64 with DATA_WD=64; DATA_WD=64 with GRAN=32. Controls: each legal S1/S2 build.
- Stimulus: elaborate and run to time 0 plus one cycle.
- Pass: an error message at time 0 for every illegal build; none for legal builds.

### SP-23 SRAM word format
- Spec: 3, 5. Config: E8, E16, E32, E64 with IDX_WD=10.
- Stimulus: write known words; inspect port width and stored values.
- Pass: word width equals `DATA_WD + (DATA_WD/GRAN) * EXP_CB_Gx`; low `DATA_WD` bits equal the written data; a write changes only its own address and bank.

### SP-24 Cycle counts and read throughput
- Spec: 2. Config: R3, R2, S1 (BYTE_WE=0), Q0 with RFIFO depth 4 and 8.
- Stimulus: long burst of partial beats with W data always valid and B ready; long read burst with RREADY always 1.
- Pass: steady-state 3 cycles per partial beat with RMW_FAST=0, 2 with RMW_FAST=1; read steady state 1 beat per cycle.

## Class coverage

| Class | Obligation | Class | Obligation |
|---|---|---|---|
| UE_READ | SP-04 | RET_TAG, RET_BANK | SP-14 |
| UE_RMW | SP-02 | MERGE_REG, MERGE_COPY | SP-14 |
| FIFO_ENTRY | SP-11 | UE_ACCUM, UE_ACCUM_COPY | SP-15 |
| FIFO_POINTER, FIFO_FLAG, FIFO_PTR_SHADOW | SP-12 | RMW_PHASE, RMW_PHASE_COPY | SP-15 |
| HEAD_STATE, HEAD_VALID, HEAD_VALID_COPY | SP-13 | CREDIT, CREDIT_SHADOW | SP-16 |
| SHADOW_HEAD, SHADOW_CTRL | SP-17 | ECC_ENC_COPY, ECC_DEC_COPY | SP-18 |
| WATCHDOG | SP-19 | | |
