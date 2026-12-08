# Test plan (written from sections 2 to 6 of the specification only)

Expected values: `expected.svh`. Basis and ambiguities: `basis.md` (A-numbers below refer to it).
"[J]" marks a criterion that is my judgement and is not stated by the specification.

## 1. Configurations

| Name | Level | ECC | GRAN | DATA | BYTE_WE | RMW_FAST | Banks |
|---|---|---|---|---|---|---|---|
| Q0 | 0 | 0 | - | 32 | 1 | 0 | 1 |
| Q1 | 0 | 0 | - | 32 | 0 | 0 | 1 and 2 |
| Q2 | 0 | 0 | - | 32 | 0 | 1 | 1 and 2 |
| Q3 | 0 | 1 | 32 | 32 | 1 | 0 | 1 |
| Q4 | 0 | 1 | 8 | 32 | 1 | 0 | 1 |
| Q5 | 0 | 1 | 8 | 32 | 0 | 0 | 2 (see A5) |
| Q6 | 0 | 1 | 16 | 32 | 1 | 0 | 2 (multi-group) |
| Q7 | 0 | 1 | 64 | 64 | 0 | 0 | 1 |
| S1a | 1 | 1 | 32 | 32 | 1 | 0 | 1 |
| S1b | 1 | 1 | 32 | 32 | 0 | 0 | 2 |
| S1c | 1 | 1 | 16 | 32 | 1 | 0 | 4 |
| S2a | 2 | 1 | 32 | 32 | 0 | 0 | 2 |
| S2b | 2 | 1 | 8 | 32 | 1 | 0 | 1 |
| S2c | 2 | 1 | 16 | 32 | 1 | 0 | 4 |

S1 = {S1a, S1b, S1c}, S2 = {S2a, S2b, S2c}. Also run one safety configuration with minimum FIFO depths (R FIFO 4), one with PARA_AR_QUEUE_DEPTH = 0, and two values of PARA_SAFE_TMO.

## 2. Method

### 2.1 Reference and monitors (all runs)
- Byte-accurate reference memory updated from accepted AXI writes; a beat covered by a SLVERR B response is excluded from the "must be written" set only for words the bench itself corrupted.
- AXI protocol checker; scoreboard for RDATA, RID, RLAST, BID, RRESP, BRESP, beat and response counts.
- SRAM model with backdoor access to data and check bits, able to flip chosen bits and to log every write (address, strobe, word).
- Independent encoder/decoder model used only for properties (single, double, address errors), not to copy the column choice of the design.
- Memory is initialised with valid code words by an AXI write sweep before any read (spec section 5, Integration).

### 2.2 How an upset-and-alarm check is performed
1. Reset. Check o_safe_src = EXP_SRC_AFTER_RESET and o_safe_flt = 0. Initialise memory.
2. Start seeded traffic that keeps the target state in use (mix of reads, full writes, partial writes, bursts, back-pressure).
3. Wait for the **liveness condition** of the class (table 2.3). Check in the same cycle that o_safe_src = 0 and o_safe_flt = 0. If not, the run is INVALID, not PASS.
4. At a falling clock edge, invert exactly one bit of the target. A flop is deposited (not held forced), so the design may overwrite it. A combinational net is forced for exactly one cycle. Read the target back and confirm it changed; otherwise the run is INVALID.
5. Continue traffic for a window of PARA_SAFE_TMO + 64 cycles [J], long enough to consume the upset entry (for FIFO entries: until the entry has been popped plus 8 cycles).
6. Judge at the end of the window, with allowed = MUST or ANY or MAY:
   - (src and MUST) = MUST;
   - if ANY is not 0, (src and ANY) is not 0;
   - (src and not allowed) = 0;
   - o_safe_flt is 1 no later than EXP_FLT_MAX_LAG cycles after the first src bit;
   - no src bit and not o_safe_flt ever falls again before reset (checked every cycle).
7. Record the latency from the upset to the first src bit. [J] It must be inside the window; report the maximum per class. A detection after the corrupted value has already left the IP is reported as a finding for review, not as a failure.
8. Reset and check that everything clears and the IP works again.

A bus hang or protocol error after the upset is not by itself a failure of this check (the spec defines no recovery); the bench must time out, record it and continue to step 6.

**Controls against vacuous passes**
- Every injection seed is also run without the injection: src must stay 0 for the whole run.
- A class passes only if at least one valid injection was done for every instance (each FIFO: AW, W, AR, R, B and the AR queue; both beat generators; each bank) and for every field. Report valid and invalid run counts per class and per instance.
- For wide state, walk every bit; for FIFO storage, every field and every parity bit of at least two entries.
- One upset per run. Two upsets in one parity group are not required to be detected.

### 2.3 Liveness conditions and targets

| Class | Target | Inject when |
|---|---|---|
| UE_READ | two bits of one code word flipped in the SRAM | before an AXI read of that word |
| UE_RMW | same | before a partial write touching that code word |
| FIFO_ENTRY | one bit of data, control, parity or late-err copy | entry occupied and not being popped in that cycle; hold the consumer to keep it occupied |
| FIFO_POINTER | read or write pointer bit | FIFO empty, partly full and full (three campaigns) |
| FIFO_FLAG | empty or full flag | same three occupancies |
| FIFO_PTR_SHADOW | shadow pointer or flag | same |
| HEAD_STATE | address, ID, count, last, err of AW or AR head | head valid, and held for at least 2 cycles by back-pressure; also a campaign with a 1-cycle head |
| HEAD_VALID, HEAD_VALID_COPY | flag or copy | both values (idle and active) |
| UE_ACCUM, UE_ACCUM_COPY | flop | idle, mid-burst, and the cycle of the B push |
| RMW_PHASE, RMW_PHASE_COPY | ph_rd, ph_wr or copy | idle, c0, c1, c2 |
| RET_TAG, RET_BANK | tag fields, parity, bank number | a read is pending return (RET_BANK needs 2 or more banks) |
| MERGE_REG, MERGE_COPY | reg_m or copy | between capture (c1) and write (c2); also reg_rmw_bad and its copy, same masks as MERGE_COPY / MERGE_REG |
| CREDIT, CREDIT_SHADOW | counter bit | idle, partly used, exhausted |
| SHADOW_HEAD | shadow generator state | shadow head valid (payload) or any time (valid flag) |
| SHADOW_CTRL | shadow arbiter or shadow RMW state | read/write contention in progress, so that the state can influence an output |
| ECC_ENC_COPY | one output bit of either encoder | a write is being issued |
| ECC_DEC_COPY | one output bit of either decoder | a read or RMW word is returning |
| WATCHDOG | grant or progress held blocked for N cycles | a request is pending; block at the arbitration decision so that credit and FIFOs stay consistent |

For SHADOW_* and FIFO_PTR_SHADOW: an upset that is provably masked (state not used before it is overwritten) is listed with the reason and reviewed, it is not silently dropped.

## 3. Obligations, ordered by risk

### O1. Bad data is never returned or written back as good
- Spec: section 5 "Read"; section 4 "A touched word that is uncorrectable is not written back ... o_safe_ue pulses and the burst gets SLVERR".
- Configurations: Q3 to Q7, S1, S2.
- Stimulus: all double-bit patterns on a sample of words (data/data, data/check, check/check). Read each as single beat, as first, middle and last beat of INCR, WRAP and FIXED bursts. Partial write to each, with every partial strobe pattern, UE beat first, middle, last and several in one burst; reads in flight at the same time; B back-pressure.
- Pass: the bad read beat has RRESP = SLVERR and the other beats OKAY [J]; o_safe_ue is high EXP_UE_PULSE_CYCLES per bad word read (count high cycles; back-to-back bad words give back-to-back cycles); partial write leaves data and check bits bit-identical (EXP_UE_PARTIAL_WRITES_WORD = 0); exactly one B with EXP_UE_PARTIAL_BRESP; good beats of the same burst are written [J]; the W entry and head are consumed and traffic continues; src per UE_READ / UE_RMW masks.

### O2. The burst error accumulator does not leak or get lost
- Spec: section 4 "reg_ue_acc accumulates over the beats, cleared at the B push".
- Configurations: Q3, Q6, S1a, S2a.
- Stimulus: bad burst immediately followed by a good burst (back to back, same and different ID); B FIFO full while the bad burst finishes.
- Pass: first B = SLVERR, following B = EXP_NEXT_BURST_BRESP.

### O3. No false safety alarm in fault-free operation
- Spec: sections 3 and 6.1 (a sticky flag with no clear input, so one false alarm is permanent).
- Configurations: all S1, S2, with every FIFO depth variant.
- Stimulus: long random regression (at least 1e5 beats per configuration [J]): all burst types, lengths 1 to 256, narrow and unaligned transfers, all strobes including 0, random VALID/READY, 4 KB-edge addresses, concurrent reads and partial writes, reset in mid-traffic. Directed: RREADY low, BREADY low, and W data withheld after AW, each for 10 x PARA_SAFE_TMO [J]; long continuous one-direction traffic while the other direction waits.
- Pass: o_safe_src = 0, o_safe_flt = 0, o_safe_ue = 0, o_safe_ce = 0 throughout. Legal AXI back-pressure never sets bit 5 [J, A8].

### O4. A single upset in control or data-holding state raises the alarm (level 1 mechanisms)
- Spec: 6.1 level 1, 6.3.
- Configurations: S1 and S2.
- Stimulus: method 2.2 for FIFO_ENTRY, FIFO_POINTER, FIFO_FLAG, HEAD_STATE, HEAD_VALID, HEAD_VALID_COPY, and the err flag of both beat generators and its copy (judge with HEAD_STATE masks, see A2).
- Pass: masks of expected.svh and step 6.

### O5. A single upset in RMW and return-path state raises the alarm
- Spec: 6.1 "RMW phase check", "return-path state check", "complementary copies of reg_ue_acc"; 6.3 bit 3.
- Configurations: S1b, S2a (BYTE_WE = 0), S1c, S2b, S2c.
- Stimulus: method 2.2 for UE_ACCUM(_COPY), RMW_PHASE(_COPY), RET_TAG, RET_BANK, MERGE_REG, MERGE_COPY, reg_rmw_bad and copy. S2b has no partial beats (BYTE_WE = 1, GRAN = 8), so RMW classes are not applicable there.
- Pass: masks and step 6.

### O6. Credit invariant
- Spec: section 4 "credit + R-FIFO count + pending == 2**RPW"; 6.1; 6.3 bit 4.
- Configurations: S1, S2, plus an assertion in all Q runs.
- Stimulus: fault-free assertion every cycle, including rmw_start next to read issue and RREADY toggling; then CREDIT and CREDIT_SHADOW upsets.
- Pass: assertion never fails fault-free; masks for the upsets; an rmw_start takes no credit and no normal read is issued to that bank in the same cycle.

### O7. Lockstep, shadow pointers and duplicated ECC (level 2)
- Spec: 6.1 ASIL-D; 6.2; 6.3 bits 6 and 7.
- Configurations: S2.
- Stimulus: method 2.2 for SHADOW_HEAD, SHADOW_CTRL, FIFO_PTR_SHADOW, CREDIT_SHADOW, ECC_ENC_COPY, ECC_DEC_COPY (each copy separately). Also repeat every main-side control upset of O4 to O6 at level 2.
- Pass: masks and step 6. Comparators stay quiet in the first cycles after reset although payload flops have no reset (run with random flop initial values).

### O8. Arbitration watchdog
- Spec: 6.1 "limit PARA_SAFE_TMO + 1 cycles"; section 2.
- Configurations: S1a, S2a with PARA_SAFE_TMO = 16 [J] and 64.
- Stimulus: block progress with a pending request for PARA_SAFE_TMO - EXP_WD_QUIET_MARGIN cycles, release, repeat several times back to back (the counter must restart); then for PARA_SAFE_TMO + EXP_WD_FIRE_MARGIN cycles. Do it for read and write requests, per bank.
- Pass: short stalls give no alarm; the long stall sets the WATCHDOG masks; observe for 8 further cycles for the registered path.

### O9. Alarm collection
- Spec: section 3 ("sticky until reset"), 6.1 last paragraph.
- Configurations: S1a, S2a.
- Stimulus: two faults of different sources in one run, in the same cycle and far apart; then reset.
- Pass: bits accumulate, none drops, flt stays high; after reset src = EXP_SRC_AFTER_RESET and flt = 0.

### O10. Single-bit errors are corrected
- Spec: section 5 "Read"; section 4 implicit scrub.
- Configurations: Q3 to Q7, S1, S2.
- Stimulus: every single data and check bit position of every code word; read it; partial write to it; two code words of one SRAM word with one error each.
- Pass: correct RDATA, RRESP OKAY, one o_safe_ce cycle per erroneous word read; a read does not repair the memory (no background scrub); a partial write touching the code word leaves a clean, correct code word (EXP_SBE_PARTIAL_SCRUBS); src stays 0 and flt is EXP_CE_SETS_FLT.

### O11. Read-modify-write data correctness
- Spec: section 4 definition of partial, phases and rules.
- Configurations: Q1, Q2, Q5, Q6, S1b, S1c, S2a (and Q0, Q4 as no-RMW references).
- Stimulus: all 2**(DATA/8) strobe values; back-to-back partial writes to the same word; read of a word during its RMW (same and other bank); narrow bursts; FIXED bursts with changing strobes.
- Pass: memory equals the reference; only touched strobe groups are written (all groups when MGW = 1); wstrb = 0 writes nothing (EXP_WSTRB0_CHANGES_MEM) and answers EXP_WSTRB0_BRESP; no RMW read in Q0 and Q4; the head and W entry are not popped at c0 or c1 (registered mode); o_sram_wstrb is constant 1 when BYTE_WE = 0 and a write is never signalled for a wstrb = 0 beat.
- Corner (A6): Q6 with one group fully strobed and one partly strobed; put an uncorrectable word in the full group, in the partial group and in an untouched group. Required for the partial group: SLVERR and no write. Other two cases: record behaviour; [J] no corrupted code word may be stored as valid.

### O12. Code and address protection (unit level)
- Spec: section 5 "Address in ECC", "Syndrome classes", "Guaranteed by the unit test"; section 2 derived LPARA_CB.
- Configurations: GRAN 8, 16, 32, 64 with IDX_WD 10; also IDX_WD at the CB boundaries.
- Stimulus: exhaustive single-bit, exhaustive double-bit, all pairs of word indexes differing in 1 and 2 bits (random data); a sample of 3 or more bits.
- Pass: CB equals EXP_CB_Gxx and SRAM word width = DATA + NG x CB; singles corrected; doubles ue; 1-bit address difference gives ue and aerr; 2-bit difference gives a non-zero syndrome; 3 or more: statistics only (EXP_ADDR_DIFF3_GUARANTEED = 0); aerr implies ue.

### O13. Address protection at IP level
- Spec: section 5 "Address in ECC".
- Configurations: Q3, S1a, S2a.
- Stimulus: SRAM model returns the word of an index differing in one bit (decoder fault model), on a normal read and on an RMW read.
- Pass: behaves as an uncorrectable word (as O1).

### O14. Level 0 and safety outputs
- Spec: 6.1 QM "none"; 6.3 level column.
- Configurations: Q0 to Q7.
- Stimulus: the O1 and O10 stimuli.
- Pass: src = EXP_SRC_AT_L0, flt = 0 always [J]; with ECC, ce and ue pulses and SLVERR still work; without ECC, ce and ue stay 0.

### O15. Parameter guard and interface
- Spec: section 2 PARA_SAFETY_LEVEL, section 3.
- Stimulus: elaborate level 1 and 2 with ECC_EN = 0, with GRAN = 64, with DATA = 64; elaborate all legal configurations; RMW_FAST = 1 with ECC on.
- Pass: the three illegal safety cases report an error at time 0; legal ones do not; RMW_FAST with ECC is rejected [J, A12]; port widths and word layout {check NG-1..0, data} match.

### O16. Shadows and inverters survive implementation
- Spec: 6.2.
- Stimulus: inspect the synthesized netlist (S1a, S2a).
- Pass: every shadow instance and every VLSIT_CELL_INV instance exists, main and shadow flops are not merged, each INV output is the only driver of its copy flop. [J] Repeat a sample of upsets at gate level.

### O17. Latency and throughput
- Spec: section 4 table.
- Configurations: Q1, Q2 (32-bit), and S2a for the registered column.
- Pass: single-transaction latencies exactly as tabulated; streams within 0.01 beat/cycle [J].
