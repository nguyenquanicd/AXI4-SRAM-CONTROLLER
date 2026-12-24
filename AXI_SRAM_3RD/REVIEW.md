# AXI_SRAM_3RD - review of AXI_SRAM_2ND and optimized replacement

`AXI_SRAM_2ND` was left untouched. `AXI_SRAM_3RD/rtl` is a port-compatible rewrite of the
bridge core with less area and a higher throughput. The ports of `m_vlsi_axi4_sram` are the
same as in 2ND, so it is a drop-in replacement.

All numbers below were measured by the scripts in `verification/` (Icarus Verilog, yosys). They
are simulation and synthesis estimates, not signoff results; see "Limits" at the end.

## 1. Result

Single bank, FIFO depth 8, 32-bit data, 32-bit address, ID 4, LEN 8.

| Item | 2ND | 3RD default (`PARA_AR_QUEUE_DEPTH=4`) | 3RD `PARA_AR_QUEUE_DEPTH=0` |
|---|---|---|---|
| Flops | 1486 | 996 | 794 |
| Estimated area (GE) | 16573 | 9462 (-43 %) | 7727 (-53 %) |
| Same, FIFOs W2/R4/B2 | - | 5681 (-66 %) | 3946 (-76 %) |
| Write latency AWVALID to BVALID | 4 | 3 | 3 |
| Read latency ARVALID to RVALID | 5 | 5 | 4 |
| Write 256 x 1-beat (beats/cycle) | 0.332 | 0.988 | 0.988 |
| Write 64 x 16-beat | 0.887 | 0.997 | 0.997 |
| Read 256 x 1-beat | 0.332 | 0.981 | 0.985 |
| Read 64 x 16-beat | 0.499 | 0.995 | 0.996 |
| Read + write 32 x 16-beat, 1 bank | 0.995 total | 0.996 total | 0.996 total |
| Read + write 32 x 16-beat, 2 banks | 0.995 total | 1.981 total | 1.981 total |

Area is the yosys cell count (`synth -flatten`, `abc` with a 2-input gate library) weighted with
assumed gate-equivalent weights (flop 4.5 to 7.75, NAND 1.0, XOR 2.5, MUX 2.25). It is only
good for ratios.

## 2. Findings in 2ND

| ID | Finding | Evidence |
|---|---|---|
| F1 | Only one read beat may be in flight system-wide (`reg_rd_pending` gates the request), so sustained reads are limited to 0.5 beat/cycle. | 0.499 beat/cycle, R 64 x 16 and 4 x 256 |
| F2 | The AXFSM needs an IDLE cycle per burst: 1-beat bursts run at 0.33 beat/cycle, 16-beat writes lose a bubble per burst. | 0.332 and 0.887 beat/cycle |
| F3 | Every burst is expanded into one AW/AR FIFO entry per beat (38 bits x 8 entries per channel), plus three 32-bit adders, a 32-bit comparator and two 32-bit window registers per channel. | RTL, area table |
| F4 | All FIFO storage bits are reset flops (1479 of 1486 flops have a reset), which costs area and violates the resetless-payload rule SEQ-04. | yosys flop types |
| F5 | Multi-bank brings nothing: with one read in flight the second bank is never used. | 2 banks: 0.995 total, same as 1 bank |
| F6 | The failure that the 2ND README says "was never root-caused" has a root cause: `PARA_BANK_WD` is floored to 1, so with one bank the 1-bit hash can be 1 while only bank 0 exists. That access matches no bank (a lost write) and the read-data mux indexes outside the array (X read data). | Reproduced by forcing the multi-bank formula at `PARA_NUM_BANKS = 1` |
| F7 | `o_sram_addr` is forced to 0 when idle by an AND on 32 bits per bank (area and toggle power). | RTL |

## 3. What changed

* `m_vlsi_axbeat` replaces `m_vlsi_axfsm` and the AW/AR beat FIFOs. A burst is one command in head
  registers, the next beat is produced on demand, and the next AX command is accepted in the
  cycle the last beat is consumed, so back-to-back bursts have no bubble.
* The address adder works on the low `PARA_INC_WD` (12) bits only (AXI4 forbids crossing 4 KB).
  **Behavior difference:** a burst that crosses 4 KB (a protocol violation) wraps inside the
  4 KB page instead of carrying into the upper bits. Set `PARA_INC_WD = PARA_ADDR_WD` for the
  2ND behavior.
* Read flow control is a beat credit of the R FIFO (section 4), not a "read pending" gate.
* FIFO payload and read-pipeline payload are resetless; R/B outputs are masked with their valid
  so the master never sees X after reset.
* One-bank configurations have their own branch (bank select forced to 0), which removes F6.
* The SRAM address is not forced to 0 when idle.
* `PARA_WFIFO_DEPTH`, `PARA_RFIFO_DEPTH`, `PARA_BFIFO_DEPTH` size the three FIFOs separately.
  The R FIFO needs at least 4 entries for 1 beat/cycle reads.

## 4. Outstanding transactions

The read credit counter (`reg_rbeat_cred` in `m_vlsi_sram_fanout`) counts **R beats**, one
credit per R-FIFO entry. It protects buffer space, which is consumed one entry per beat. A
per-transaction count would have to reserve the whole burst (up to 256 beats) before the first
beat issues. The testbench checks the invariant

    reg_rbeat_cred + R-FIFO occupancy + beat in the SRAM read pipeline == R-FIFO entries

on every cycle (`CHECK_CRED`).

The credit is not an AXI outstanding limit. The number of AR transactions accepted before the
first RLAST is therefore derived, and with no AR queue it depends on the burst length. The write
side already counts transactions (the B FIFO has one entry per burst). Measured maximum number
of outstanding transactions with a master that takes R data 10 % of the time:

| `PARA_AR_QUEUE_DEPTH` | 1-beat bursts | 16-beat bursts |
|---|---|---|
| 2ND (AR FIFO of 8 beats) | 16 | 2 |
| 0 | 9 | 2 |
| 2 | 11 | 4 |
| 4 (default) | 13 | 6 |
| 8 | 17 | 10 |
| 16 | not measured (formula: 18) | not measured (formula: 18) |

`PARA_AR_QUEUE_DEPTH > 0` puts a queue of AR descriptors (one entry per burst, about 49 bits)
in front of the AR beat generator; the capacity is the depth + 2, independent of the burst
length. It costs one cycle of read latency (4 to 5) and about +1700 GE at depth 4. Throughput
does not depend on it: reads already run at 0.995 beat/cycle with 2 bursts outstanding because
the SRAM latency is one cycle.

## 5. Verification

Self-checking Icarus testbench (`verification/tb_axi_sram.sv`): AXI master with random valid
gaps and random READY back-pressure, scoreboard on data/ID/RESP/RLAST, stability checks of
B/R while stalled, X checks, a full-width SRAM address monitor (every write and read beat is
compared with its expected word address), the read-credit invariant, unaligned INCR/FIXED bursts (accepted), misaligned WRAP / oversize / reserved-type bursts
(SLVERR, no write), WRAP/FIXED/INCR with narrow sizes, reset in the middle of traffic, and
performance scenarios.

* Regression: `new` NB = 1, 2, 4 with 3 seeds, FIFO depth 2/4/16, W2/R4/B2 and W4/R4/B4, INC_WD = 32,
  AR queue depth 0/2/8/16 - all PASS, 0 errors. 2ND passes the same testbench (NB = 1, 2, 4, 2 seeds).
* Mutation test: 20 injected RTL bugs (wrap mask, alignment check, burst length, upper address
  bits, WRAP as INCR, SLVERR write, credit limit, B FIFO full check, bank-0 read data, FIFO full,
  BID, AX ready, hash, RLAST, X masking, SLVERR, credit init, reset value, AR queue overflow,
  AR queue pop). All 20 are caught. Two of them (B FIFO full check, FIFO full) are only caught
  with FIFO depth 2; one (B FIFO full) was missed by the first random seed and needed the
  performance scenario, so the harness runs random seeds 7, 8, 9 and the performance mode.
* Verilator lint: only unused-signal and unconnected-pin warnings.
* VLSIT `vlsit_rtl_check.py`: remaining failures are FIL-01, FIL-05, FIL-06, NAM-TBL, PAR-01,
  PAR-02, TYP-02 (file naming, typed parameters, `input wire`). 2ND fails the same rules and
  more (ARI-04, COM-07, FIL-04, P20 as well).

## 6. Recommended configurations

| Need | Setting |
|---|---|
| Smallest area, 1 beat/cycle reads | `PARA_WFIFO_DEPTH=2, PARA_RFIFO_DEPTH=4, PARA_BFIFO_DEPTH=2, PARA_AR_QUEUE_DEPTH=0` |
| A master that issues many short reads and needs them accepted early | `PARA_AR_QUEUE_DEPTH` = wanted number - 2 |
| Same behavior on a 4 KB crossing as 2ND | `PARA_INC_WD = PARA_ADDR_WD` |

## 7. Limits

* **Changes of 2026-12-24.** Unaligned INCR/FIXED bursts are accepted as AXI4 allows (they returned SLVERR).
  SLVERR covers an oversized AxSIZE, the reserved AxBURST 2'b11 (it was written as WRAP with OKAY) and a
  misaligned WRAP start. `PARA_NUM_BANKS` that is not a power of 2 is an elaboration error (3 banks lost
  2 of 8 test words with OKAY). WLAST is not checked. Regression with the updated testbench:
  `verification/run_regress_vl.sh` (Verilator), 16 `rand` runs and the `perf` run PASS. Mutation test
  (`verification/run_mutants_vl.sh`): 20 of 20 mutants killed, 4 of 4 controls pass; M15 needs the bench check `CHECK_RDATA_IDLE`, because Verilator has no unknown values.
* No VCS/VIP run: the 51 tests of 2ND were not executed on 3RD.
* Area is a yosys estimate with assumed weights and timing is not signoff: `ltp` is a
  topological depth, not STA. No synthesis with a real library was done.
* AWREADY/ARREADY depend combinationally on internal arbitration (not on the master's valid).
* The 4 KB crossing and `PARA_INC_WD` behavior differ from 2ND as described in section 3.
* `AXI_SRAM_4TH` (RMW, ECC, ASIL options) is derived from this version; this version is its verified baseline and is unchanged.
