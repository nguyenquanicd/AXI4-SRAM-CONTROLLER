# AXI_SRAM_4TH — design description

AXI4 to SRAM bridge with optional **read-modify-write (RMW)** for SRAM macros without write strobe, optional **SEC-DED ECC with address**, and **ASIL-B / ASIL-D style safety mechanisms**, selected by parameters.
Derived from `AXI_SRAM_3RD` (the baseline; on 2026-12-24 both got the same burst-error and bank-count fixes, F32 and F33). With the default parameters (`PARA_SRAM_BYTE_WE=1`, `PARA_ECC_EN=0`, `PARA_SAFETY_LEVEL=0`) the AXI/SRAM behaviour is that of 3RD; the only port change is four added alarm outputs.

> **Scope of the safety claims.** The ASIL-B / ASIL-D labels describe the *mechanisms* and a *measured fault-injection detection ratio* of this RTL. They are **not** an ISO 26262 certification, not an FMEDA signed off on silicon failure rates, and not a proof. Section 9 lists exactly what was measured and what was not.

Related documents: [BUG_FIX_REPORT.md](BUG_FIX_REPORT.md) (every defect found and fixed), [../README.md](../README.md) (overview and quick start), [../../AXI_SRAM_3RD/REVIEW.md](../../AXI_SRAM_3RD/REVIEW.md) (baseline).

Contents: 1 files · 2 parameters · 3 ports · 4 RMW · 5 ECC · 6 safety · 7 timing · 8 area and performance · 9 verification and evidence · 10 fixed points · 11 limits and open items · 12 how to run

---

## 1. Files

| File | Function |
|---|---|
| `rtl/m_vlsi_axi4_sram.sv` | Top: FIFOs, beat generators, arbiters, RMW control, SRAM controller, safety monitor, lockstep shadows |
| `rtl/m_vlsi_axbeat.sv` | AW / AR head-beat generator (flip-mask incrementer, registered `last`), head-state parity (`PARA_PARITY`) |
| `rtl/m_vlsi_fifo.sv` | FWFT FIFO, registered empty/full, optional entry parity, pointer parity + flag check (`PARA_CTL`) or lockstep pointers (`PARA_LOCK`) |
| `rtl/m_vlsi_axi_fifopack.sv` | Packs / unpacks the W, R, B and AR-queue entries (W flags `partial`/`any`, R entry `{id, err, data, last}`) |
| `rtl/m_vlsi_arbiter.sv` | Read/write arbiter (unchanged function) |
| `rtl/m_vlsi_bank_arb.sv` | Per-bank arbitration, RMW start / write-back slots (`o_rmw_start`, `o_wr_commit`) |
| `rtl/m_vlsi_rmw_ctl.sv` | RMW phase control (`ph_rd`, `ph_wr`), phase-state check `o_perr` (level ≥ 1: complementary copies of both flags) |
| `rtl/m_vlsi_sram_ctrl.sv` | Bank mux, ECC encode/decode per code word, RMW merge, strobe groups, ECC alarms, credit counter, duplicated ECC compare, return-path state check (level ≥ 1) |
| `rtl/m_vlsi_ecc_func.svh`, `m_vlsi_ecc_enc.sv`, `m_vlsi_ecc_dec.sv`, `m_vlsi_ecc_achk.sv` | Hsiao SEC-DED code, address contribution, encoder, decoder (every check/syndrome bit is one reduction XOR over a constant mask: balanced tree) |
| `rtl/VLSIT_CELL_INV.sv` | Explicit inverter cell (copied from `VLSIT_OPEN_IP_CORE/000_Common/rtl_cells`), used for every complement copy (section 6.2) |
| `rtl/m_vlsi_safe_mon.sv` | Credit invariant, watchdog, alarm aggregation (`o_safe_flt`, `o_safe_src`) |
| `rtl/filelist.f` | Compile order |
| `verification/` | Testbench, SRAM model, scripts, results (section 9, 12) |

## 2. Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `PARA_DATA_WD`, `PARA_ADDR_WD`, `PARA_ID_WD`, `PARA_LEN_WD` | 32, 32, 4, 8 | AXI widths |
| `PARA_FIFO_DEPTH`, `PARA_W/R/BFIFO_DEPTH` | 8 | FIFO depths (power of 2); R FIFO needs ≥ 4 entries for 1 beat/cycle |
| `PARA_NUM_BANKS` | 1 | Parallel SRAM banks, power of 2 (other values are an elaboration error) |
| `PARA_INC_WD` | 12 | Address bits that may change inside a burst (4 KB) |
| `PARA_AR_QUEUE_DEPTH` | 4 | AR transaction queue (0 = none) |
| **`PARA_SRAM_BYTE_WE`** | 1 | 1: macro has write strobes (one per byte, or one per ECC code word when ECC is on). **0: no strobe, a partial AXI write becomes RMW** |
| **`PARA_RMW_FAST`** | 0 | 0: merged word is registered, 3 cycles per partial beat (short paths). 1: merge-through, 2 cycles per partial beat; **ECC must be off** |
| `PARA_SRAM_IDX_WD` | 10 | Word-address bits the macro decodes (folded into the ECC) |
| **`PARA_ECC_EN`** | 0 | SEC-DED on every SRAM word (check bits stored next to the data) |
| **`PARA_ECC_GRAN`** | 32 | Data bits per code word (8, 16, 32 or 64; divides `PARA_DATA_WD`; `PARA_ECC_GRAN + PARA_SRAM_IDX_WD ≤ 128`, other values are an elaboration error). 8: byte code words, byte writes need no RMW when the macro has one strobe per code word |
| **`PARA_SAFETY_LEVEL`** | 0 | 0 = QM, 1 = ASIL-B mechanisms, 2 = ASIL-D mechanisms; levels 1 and 2 need `PARA_ECC_EN=1`, `PARA_ECC_GRAN ≤ 32` and `PARA_DATA_WD ≤ 32` (wider code words or 64-bit data exceed the 18-level path budget; the RTL reports an error at time 0 through `initial $error`) |
| `PARA_SAFE_TMO` | 64 | Arbitration watchdog limit in cycles (level ≥ 1) |

Derived: `LPARA_NG` code words per SRAM word; `LPARA_CB` check bits per code word (4/5/6/7/8/9 for GRAN+IDX ≤ 4/11/26/57/120/…); `LPARA_SDW = DATA_WD + NG·CB` SRAM word width; `LPARA_MGW` macro strobe groups (1 when `PARA_SRAM_BYTE_WE=0`, NG with ECC, else one per byte).

## 3. Ports added to 3RD

| Port | Dir | Description |
|---|---|---|
| `o_safe_ce` | out | One-cycle pulse: a single-bit SRAM error was corrected |
| `o_safe_ue` | out | One-cycle pulse: an uncorrectable word was read (SLVERR returned) |
| `o_safe_flt` | out | Registered, sticky until reset: a safety mechanism fired. Rises **one cycle after** the first bit of `o_safe_src` |
| `o_safe_src[7:0]` | out | Sticky source bits (table in 6.3) |
| `o_sram_*` | — | Word is `{check bits of code words NG-1..0, data}` (`LPARA_SDW` bits); `o_sram_wstrb` has `LPARA_MGW` bits (constant 1 when the macro has no strobe) |

There is no input to clear the sticky flag; add one when the IP is integrated.

### 3.1 Complete port list

Widths: `A` = `PARA_ADDR_WD`, `D` = `PARA_DATA_WD`, `I` = `PARA_ID_WD`, `L` = `PARA_LEN_WD`, `N` = `PARA_NUM_BANKS`. All ports are synchronous to `i_clk`, except the assertion of `i_rst_n`.

| Port | Dir | Width | Description |
|---|---|---|---|
| `i_clk`, `i_rst_n` | in | 1, 1 | Clock; reset, active low (3.3) |
| `i_awaddr`, `i_awlen`, `i_awsize`, `i_awburst`, `i_awid`, `i_awvalid` | in | A, L, 3, 2, I, 1 | Write address channel |
| `o_awready` | out | 1 | Write address accepted |
| `i_wdata`, `i_wstrb`, `i_wlast`, `i_wvalid` | in | D, D/8, 1, 1 | Write data channel (`i_wlast` is not used, 3.2) |
| `o_wready` | out | 1 | Write data accepted |
| `o_bid`, `o_bresp`, `o_bvalid` | out | I, 2, 1 | Write response channel |
| `i_bready` | in | 1 | Write response accepted |
| `i_araddr`, `i_arlen`, `i_arsize`, `i_arburst`, `i_arid`, `i_arvalid` | in | A, L, 3, 2, I, 1 | Read address channel |
| `o_arready` | out | 1 | Read address accepted |
| `o_rid`, `o_rdata`, `o_rresp`, `o_rlast`, `o_rvalid` | out | I, D, 2, 1, 1 | Read data channel |
| `i_rready` | in | 1 | Read data accepted |
| `o_sram_addr` | out | N × A | Byte address per bank. The macro must use the word address `[log2(D/8) +: PARA_SRAM_IDX_WD]`; the byte bits below it can be non-zero |
| `o_sram_wdata`, `i_sram_rdata` | out, in | N × `LPARA_SDW` | Word per bank; read data one cycle after `o_sram_oe` |
| `o_sram_wstrb` | out | N × `LPARA_MGW` | Write strobe groups per bank |
| `o_sram_we`, `o_sram_oe` | out | N, N | Write / read enable per bank, never both in one cycle |
| `o_safe_ce`, `o_safe_ue`, `o_safe_flt`, `o_safe_src` | out | 1, 1, 1, 8 | Alarms (table above) |

`o_sram_addr`, `o_sram_wdata` and `o_sram_wstrb` have no defined value while `o_sram_we` and `o_sram_oe` are 0. This includes the time from reset to the first access, because the payload registers have no reset.

### 3.2 AXI behaviour

| Case | Behaviour |
|---|---|
| Unaligned start, INCR or FIXED | Accepted. Every beat uses the bus word of its aligned address; `WSTRB` selects the bytes of the first beat |
| Unaligned start, WRAP | Protocol violation: SLVERR on the burst, no SRAM write |
| `AxSIZE` wider than the bus | SLVERR on the burst, no SRAM write |
| `AxBURST = 2'b11` (reserved) | SLVERR on the burst, no SRAM write |
| INCR burst that crosses the window of `PARA_INC_WD` address bits (4 KB) | Protocol violation, **not detected**: the address wraps inside the window and the response is OKAY. `PARA_INC_WD = PARA_ADDR_WD` carries into the upper bits instead |
| `WLAST` | Not checked. The number of W beats comes from `AWLEN`; a master with a wrong `WLAST` or beat count shifts its data into the next burst |
| Exclusive and locked access | Not supported, no port |

Requirement IDs and the tests that cover them: [../sim/docs/00_plan/requirements.txt](../sim/docs/00_plan/requirements.txt) and [../sim/docs/00_plan/vplan.csv](../sim/docs/00_plan/vplan.csv).

### 3.3 Reset contract

* `i_rst_n` is active low. Control flops are asserted asynchronously; payload flops have no reset and are used only behind a valid flag.
* The IP has **no reset synchroniser**. The integrator must release `i_rst_n` synchronously to `i_clk` and meet recovery/removal.
* During reset `o_bvalid`, `o_rvalid`, `o_sram_we` and `o_sram_oe` are 0. `o_awready`, `o_wready` and `o_arready` can be 1, as AXI4 allows; the master must keep its VALID outputs low during reset.
* Reset does not clear the SRAM. With ECC, initialise the macro before the first read (section 5).
* Reset is the only way to clear `o_safe_src` and `o_safe_flt`.

### 3.4 Design for test

The RTL has one clock and one reset, both directly from ports, no clock gating, no generated clock or reset and no latch. It has **no** scan ports, test-mode input or memory BIST interface: scan insertion, the BIST of the SRAM macro and the BIST collar on `o_sram_*` belong to the integration. The `dont_touch` shadow instances and `VLSIT_CELL_INV` cells must be kept by scan insertion too. Test coverage was not measured.

## 4. Read-modify-write

A beat is **partial** when some macro strobe group has `0 < strobe bits < all bits`. With `PARA_SRAM_BYTE_WE=1` and no ECC nothing is partial (the macro takes the byte strobes). With `PARA_SRAM_BYTE_WE=0` a beat with some but not all strobes set is partial (a beat with `wstrb = 0` writes nothing); with ECC and byte code words (`GRAN=8`) a strobe bit covers a whole code word, so nothing is partial.

Phases (single-port macro, one bank shown):

| Cycle | Phase | Action |
|---|---|---|
| c0 | `rmw_start` | Read at the head address. Nothing is popped: the head AW beat and the W-FIFO head stay in place |
| c1 | `ph_rd` | The old word returns; ECC decode and correction; bytes with a strobe are replaced by W data. **FAST:** the merged word is written in this cycle |
| c2 | `ph_wr` | Registered mode: the merged word (`reg_m`) is written; head beat and W entry are consumed |

Rules:

* The RMW read (`rmw_start`) is not a read issue: it returns to the merge path, not to the R FIFO, and takes no read credit. The bank arbiter does not issue a normal read in the cycle of an `rmw_start` (the single port is busy) and a read of the bank that the forced RMW write uses does not request in that cycle (so the arbiter does not count it as served, F29), so the read-credit invariant `credit + R-FIFO count + pending == 2**RPW` holds.
* Only the macro strobe groups that contain a strobe bit are written back (`w_touch_g`). With `MGW=1` (no strobe) all groups are written.
* Single-bit errors in a touched word are corrected and written back (implicit scrub). There is no background scrub engine.
* A touched word that is **uncorrectable** is not written back (`reg_rmw_bad` → `w_wr_skip`), the macro keeps its content, `o_safe_ue` pulses and the burst gets **SLVERR** on its single B response (`reg_ue_acc` accumulates over the beats, cleared at the B push). **Unit:** the whole beat is skipped, including its error-free code words; the other beats of the burst are written.

Measured latency and throughput (testbench `perf` mode, QM, 32-bit):

| Case | Registered (`RMW_FAST=0`) | FAST (`RMW_FAST=1`) |
|---|---|---|
| single full write, AWVALID→BVALID | 3 cycles | 3 cycles |
| single partial write | 5 cycles | 4 cycles |
| partial-strobe stream | 0.332 beat/cycle | 0.497 beat/cycle |
| 16-beat bursts, reads + partial writes concurrently | 0.570 beat/cycle total | 0.665 beat/cycle total |
| full writes / reads | 0.988–0.997 beat/cycle | same |
| single read, ARVALID→RVALID | 5 cycles | 5 cycles |

A single-port macro needs one read and one write per partial beat, so **2 cycles per beat is the lower bound; FAST reaches it.** One partial beat per cycle would need a macro with a separate read port (1R1W). ECC and the safety levels do not change these figures (measured at level 2).

## 5. ECC

* **Code:** Hsiao odd-weight-column SEC-DED; check bits `CB` from the closed form in `m_vlsi_ecc_func.svh`. One code word per `PARA_ECC_GRAN` data bits; the SRAM word is `{chk[NG-1], …, chk[0], data}`.
* **Address in ECC:** the word index `addr[BYTE_LSB +: IDX_WD]` is part of the code word (columns for the address bits), so a read from an address that differs in **one or two** word-index bits gives a non-zero syndrome. Larger address differences are not guaranteed: there are fewer check bits (6–8) than index bits (10), so some differences give a zero or a correctable-looking syndrome. The address contribution `achk` is computed once per access (`m_vlsi_ecc_achk`) and registered at issue (`reg_ret_achk`), which keeps the address XOR tree out of the read-return path.
* **Syndrome classes (decoder):** `sbe` = syndrome of a valid single-bit position (data or check bit), corrected; `ue` = non-zero syndrome that is not a single-bit class; `aerr` ⊂ `ue` = syndrome of a single wrong address bit. `sbe` and `ue` are constant truth tables indexed by the syndrome (a mux tree, one level per syndrome bit).
* **Read:** a corrected word returns normally with `o_safe_ce`; an uncorrectable word returns with `RRESP = SLVERR` and `o_safe_ue`. **Unit:** the whole SRAM word. An uncorrectable code word gives SLVERR on the beat even when a narrow read does not ask for its bytes.
* **Guaranteed by the unit test (section 9.2):** all single-bit errors corrected; all double-bit errors flagged `ue`; all single-bit address errors flagged `ue`+`aerr`. Triple errors are not guaranteed (about 34–43 % are flagged, the rest are silently miscorrected, as with any SEC-DED).
* **Integration:** the macro content must be valid code words before the first read (initialise by a write sweep or an SRAM BIST); an uninitialised word is **not** guaranteed to be reported (some random contents are valid or correctable words).

## 6. Functional safety

### 6.1 Levels

| Level | `PARA_SAFETY_LEVEL` | Mechanisms |
|---|---|---|
| QM | 0 | none (ECC optional) |
| ASIL-B | 1 | ECC; one parity bit per FIFO entry (late `err` bit as an inverted copy; the R entry uses one parity bit per 16 bits, the other FIFOs one per entry); AW/AR head-state parity (one bit per 4 low address bits plus one for the rest); FIFO pointer parity + flag-versus-pointer check (`PARA_CTL`); complementary copies of the burst UE accumulator `reg_ue_acc` and of the `hvalid` flag of both beat generators (registered mismatch); RMW phase check with complementary copies of `ph_rd` / `ph_wr`; return-path state check (`sram_ctrl`: parity of the read-return tag `{id, last, err}` and of the return bank, complementary copies of the RMW merge register `reg_m` and of `reg_rmw_bad`); read-credit invariant; arbitration watchdog (its inputs registered, limit `PARA_SAFE_TMO + 1` cycles) |
| ASIL-D | 2 | Level 1 **except** the pointer check, which is replaced by the pointer shadows; plus per-byte FIFO parity; lockstep shadow of the control chain (both beat generators, arbiter, bank arbiter, RMW control) with registered comparators of both heads (valid, address, ID, remaining-beat count, last, error) and of 16 control outputs (head payload and bank selects are compared only while the head is valid: the payload flops have no reset); shadow credit counter; shadow FIFO pointers and flags; duplicated ECC decoder and encoder with registered compare |

All checkers feed `m_vlsi_safe_mon`, which keeps every source in a sticky register (reset only) and drives `o_safe_flt`.

### 6.2 What the shadows need in the back-end

The lockstep copies have the same inputs and the same logic as the main copy; any tool that merges identical logic would remove them. The RTL marks the shadow modules `(* keep_hierarchy, dont_touch *)` and the shadow flops `(* keep *)`. **The back-end flow must honour `dont_touch` on these instances** (and a floorplan should place them apart or delay them for common-cause coverage; this RTL does not add a time delay between main and shadow).

**Complement copies use an explicit inverter cell.** The checks of `ph_rd`/`ph_wr` (`m_vlsi_rmw_ctl`), of `reg_m`/`reg_rmw_bad` (`m_vlsi_sram_ctrl`), of the use flags of the ECC copy compares (`reg_dec_use`, `reg_enc_use`, same module) and the following four checks store the logical complement of a signal in a second flop: the burst UE accumulator (`g_ue_chk` in the top), the `hvalid` flag and the `err` flag of both beat generators (`m_vlsi_axbeat`), and the late `err` bit of the R-FIFO entry (`m_vlsi_fifo`, `g_late`). Written as `~x`, the complement is an inverter that synthesis folds into the flop (inverted-output flop or De Morgan into the cone) and, with identical logic, can even merge with the main flop. Each complement is therefore an instance of `VLSIT_CELL_INV` marked `(* keep_hierarchy = "yes", dont_touch = "true" *)`; its output is the only driver of the copy flop. **The back-end must keep these INV instances** (no removal, no push-through of the inversion into the flop). Each adds one gate level in front of the copy flop; the depth figures of section 7 include it (kept-hierarchy flow).

### 6.3 `o_safe_src` map

| Bit | Source | Level |
|---|---|---|
| 0 | uncorrectable ECC error | ≥ 1 |
| 1 | FIFO entry parity / FIFO pointer check | ≥ 1 |
| 2 | AW/AR head-state parity | ≥ 1 |
| 3 | RMW phase state illegal or differs from its copy / UE accumulator complement broken / read-return tag, return bank, RMW merge register or RMW uncorrectable flag check failed | ≥ 1 |
| 4 | read-credit invariant violated | ≥ 1 |
| 5 | arbitration watchdog | ≥ 1 |
| 6 | control lockstep mismatch | 2 |
| 7 | ECC encoder/decoder copy mismatch, or a use flag of these compares differs from its copy | 2 |

## 7. Timing: logic-depth method and results

**Requirement:** no path longer than 18 logic levels.

**Method (proxy, not STA):** yosys `synth -flatten -noshare`, then `abc -g AND,NAND,OR,NOR,XOR,XNOR,ANDNOT,ORNOT,MUX` (2-input gates, a MUX counts as one level), then `ltp -noff` (longest topological path, flop to flop or port). `abc -D` has no effect in this gate mode, so the mapping is abc's own and varies by about ±1–2 levels between netlist revisions; the figures below are for the final RTL only.

| Configuration | Longest path, flat | Longest path, kept hierarchy | Flops | 2-input gates (incl. mux) | Total cells (flat) |
|---|---|---|---|---|---|
| default (BYTE_WE=1, no ECC, QM) | **14** | 14 | 996 | 1428 | 2424 |
| BYTE_WE=0 (RMW registered) | **17** | 15 | 1046 | 1527 | 2573 |
| BYTE_WE=0, RMW_FAST=1 | **15** | 15 | 1013 | 1495 | 2508 |
| BYTE_WE=0, ECC GRAN=32 | **16** | 16 | 1057 | 1898 | 2955 |
| BYTE_WE=1, ECC GRAN=8 | **14** | 16 | 1004 | 1887 | 2891 |
| BYTE_WE=1, ECC GRAN=16 | **16** | 17 | 1048 | 1941 | 2989 |
| 2 banks, BYTE_WE=0, ECC GRAN=32 | **17** | 18 | 1058 | 1990 | 3048 |
| 64-bit data, BYTE_WE=0, ECC GRAN=64 | **18** | 17 | 1633 | 2753 | 4386 |
| 64-bit data, BYTE_WE=1, ECC GRAN=8 | **17** | 17 | 1548 | 2902 | 4450 |
| ASIL-B, BYTE_WE=0, ECC GRAN=32 | **17** | 17 | 1190 | 2822 | 4012 |
| ASIL-D, BYTE_WE=0, ECC GRAN=32 | **16** | 17 | 1425 | 3528 | 4953 |
| ASIL-B, BYTE_WE=1, ECC GRAN=8 | **16** | 16 | 1100 | 2713 | 3813 |
| ASIL-D, BYTE_WE=1, ECC GRAN=8 | **16** | 17 | 1327 | 3363 | 4690 |
| ASIL-D, BYTE_WE=1, ECC GRAN=16 | **17** | 17 | 1424 | 3564 | 4988 |
| ASIL-B, 2 banks, BYTE_WE=0, ECC GRAN=32 | **19** | 17 | 1194 | 2917 | 4111 |
| ASIL-D, 2 banks, BYTE_WE=0, ECC GRAN=32 | **19** | 17 | 1432 | 3644 | 5076 |

**Over the budget:** the two 2-bank safety configurations measure **19** in the flat flow (17 in the kept-hierarchy flow). The same ASIL-D configuration measured 18 flat before the return-path and phase-flag checks were added. The flat path runs from the credit counter through arbitration to the AR-queue full flag. It was not re-optimised: the proxy moves by ±2 between netlists, so this has to be settled by STA with the target library (open item, section 11). All other rows are at 18 or below. Configurations not measured: `NB>2`, other `PARA_SRAM_IDX_WD`, `PARA_AR_QUEUE_DEPTH=0`.

**Shadow copies and INV cells in context.** The flat flow merges identical copies and folds the explicit `VLSIT_CELL_INV` cells (section 6.2) into the logic, so the lockstep and duplicated-ECC paths and the extra INV level are not seen there. The second flow keeps these instances as separate modules (`read_slang --keep-hierarchy`; `ltp` per module); the "kept hierarchy" column above is the longest path over all modules. The proxy is noisy: an edit that only added width casts (identical logic) once moved a shadow decoder from 14 to 16, so read every entry as ±2.

**Beat count in the lockstep compare (F28).** Adding it widens each head comparator by `PARA_LEN_WD` bits. Proxy before → after at level 2: flat 16 → 16 (1 bank, BYTE_WE=0, GRAN=32), 19 → 18 (2 banks), 16 → 16 (BYTE_WE=1, GRAN=8); kept hierarchy: top 9 → 9, longest submodule 16 → 16; flat cells + 7 to + 46. No depth cost is visible in this proxy.

**64-bit data at levels 1 and 2 is rejected (F18).** The critical path there is `i_sram_rdata` → primary decoder → OR of the code-word UE flags → OR with `reg_ret_err` → R-FIFO late bit (+ INV copy). With the explicit INV cell the kept-hierarchy proxy measured 18 (`GRAN=32`) and 19–20 (`GRAN=8`) over several runs, against 16 in the flat flow: no margin on the budget and no way to confirm it with this proxy. Instead of leaving it unconfirmed, `PARA_SAFETY_LEVEL > 0` now requires `PARA_DATA_WD ≤ 32`. 64-bit data at level 0 stays allowed (flat 17–18).

The duplicated decoder is compared on the corrected data and the sbe/ue classes: the two outputs are XORed and every difference bit is registered before the OR, so the compare path is the decoder plus one XOR. A registered use flag masks the result after the flop (F34), outside this path; a complementary copy checks each flag (F36). Decoder alone with 64-bit code words is 17–18 levels, which is why levels 1 and 2 accept `PARA_ECC_GRAN ≤ 32` only: flat `ltp` for 64-bit data with `GRAN=64` measured 19 (ASIL-B) and 20 (ASIL-D); with `GRAN=32` (two code words) 16–17 flat and 18 in the kept-hierarchy flow. Levels 1 and 2 are therefore limited to 32-bit data and `GRAN ≤ 32` (F8, F18). At level 0 `GRAN=64` is allowed (flat 18).

Main structural changes that bring the depth down (all functionally verified):

| Change | Effect |
|---|---|
| Incrementer by flip mask `fm` (`INCR: i ≥ size`, `FIXED: 0`, `WRAP: len<<size`) with a Sklansky prefix instead of an adder and comparator | AW/AR next-address path 24 → ≤ 16 |
| `last` flag and FIFO empty/full flags are flops | control chain (FIFO flag → arbiter → head advance → AR queue pop) 16–19 → ≤ 16 |
| `achk` registered at issue; no bank mux for `NB=1`; registered RMW UE report | ECC read path 20–23 → ≤ 17 |
| Decoder classes as constant tables indexed by the syndrome, UE as its own table | decoder 20 → 17 (GRAN=8, 64-bit); removes the `nz & ~sbe` levels |
| Syndrome / check-bit trees as one reduction XOR over a constant mask (balanced) instead of a serial `^` chain | ASIL-D 32-bit top 18 → 16 (kept flow); within the ±2 noise of the proxy, the guarantee of a balanced tree is what counts |
| Head-state parity per 4 address bits; late `err` bits (R-FIFO entry, AW/AR head burst error check) stored as inverted copies outside the parity; R-entry parity per 16 bits at level 1 | parity paths 19–21 → ≤ 18; with the explicit INV cell (+1 level) ASIL-B/D were 19, back to 17 |
| Watchdog inputs (`req`, `progress`) registered in `safe_mon`; `o_safe_flt` taken from the sticky source register (`|reg_src`) instead of `|(reg_src | w_raw)` | arbitration chain → `o_safe_flt` 19 → ≤ 17 (seen in the hierarchical flow); `o_safe_flt` rises one cycle later than the source bit |

## 8. Area and performance

Flat yosys estimate, same flow as section 7 (flops and 2-input-gate count, **relative figures only**; no library, no placement):

Relative to the default configuration (2424 cells): BYTE_WE=0 registered RMW +6 %; ECC GRAN=32 (with RMW) +22 %; ASIL-B (RMW + ECC) +36 % over ECC alone; ASIL-D +23 % over ASIL-B. The flat flow keeps the FIFO storage as flops (no SRAM macro for the FIFOs), which dominates the totals; the added ECC check bits live in the SRAM macro and are not counted here.

Throughput and latency: section 4. The safety levels add no cycles: every latency and throughput line of `verification/results/perf_asilD.log` (ASIL-D, ECC GRAN=32, BYTE_WE=0) equals `perf_qm_b0.log` (QM, no ECC, BYTE_WE=0).

## 9. Verification and evidence

This section is an overview. **The single verification report, with every campaign and result, is [../sim/docs/verification_report.md](../sim/docs/verification_report.md).**

> **Correction (2026-12-07).** The fault-injection figures first published for this IP (`155/155`, `148/148`, "silent 0" at levels 1 and 2) were **false**: three testbench defects hid failures (F21–F23), and the RTL then had five unprotected registers (F19) and two unprotected phase flags (F20). The figures below replace them. The old logs (`results/sfault_final_*.log`) are kept as history and must not be used. Record: [../sim/INTEGRITY_HOLD.md](../sim/INTEGRITY_HOLD.md). The repository owner reviewed the verification and lifted the hold on 2026-12-26.

Tools: Icarus Verilog 14 devel (regression, mutants), Verilator 5.053 devel (coverage, fault campaigns, random power-up, lint), yosys (proxy figures). **Not run:** a commercial simulator (VCS/Questa), UVM/VIP, gate-level or post-layout simulation, STA, CDC/RDC tools (one clock, one reset), formal equivalence against 3RD. Full account: [../sim/docs/verification_report.md](../sim/docs/verification_report.md).

### 9.1 Testbench

`verification/tb_axi_sram4.sv` + `m_vlsi_sram4_iv.sv` (SRAM model with strobe groups, ECC words, address-fault injection). Self-checking scoreboard on the AXI side (data, responses, ordering, IDs), the SRAM side (address and strobe of every access, and the **data stored in the memory** after each completed run), X checks, stall stability checks and the read-credit invariant (white-box). Modes:

| Mode | Content |
|---|---|
| `rand` | random bursts (INCR/FIXED/WRAP, sizes, strobes, back-pressure) in several phases |
| `perf` | latency and throughput scenarios of section 4 |
| `fault` | single/double-bit faults in the SRAM words, address fault; exact counting of `o_safe_ce`/`o_safe_ue`; scrub, skip-on-UE and multi-beat RMW bursts over faulty words |
| `safety` | directed tests of the arbitration watchdog and of the ECC copy compare (use `force`) |
| `sfault` | single-bit upsets in RTL state (section 9.4) |
| `rstphase` | reset applied in each phase of a read-modify-write, then new traffic |
| `spec` | obligations of the specification-derived test plan (section 9.7; `tb_spec_tests.svh`) |

### 9.2 Regression (`run_regress4.sh`, Icarus)

| Run | Result | Checks | Errors | RMW beats | CE / UE pulses |
|---|---|---|---|---|---|
| arq0_a0: rand, level QM, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=0 GRAN=32, no AR queue | PASS | 144174 | 0 | 1815 | 0 / 0 |
| arq0_a2: rand, level D, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32, no AR queue | PASS | 118255 | 0 | 3003 | 0 / 0 |
| asilB_e32: rand, level B, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 123273 | 0 | 2127 | 0 / 0 |
| asilB_e32_f: fault, level B, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 180987 | 0 | 4093 | 4485 / 3296 |
| asilB_e8: rand, level B, NB=1 FD=8 BYTE_WE=1 RMW_FAST=0 ECC=1 GRAN=8 | PASS | 132511 | 0 | 0 | 0 / 0 |
| asilB_e8_f: fault, level B, NB=1 FD=8 BYTE_WE=1 RMW_FAST=0 ECC=1 GRAN=8 | PASS | 197943 | 0 | 0 | 4198 / 2509 |
| asilD_e32: rand, level D, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 143352 | 0 | 1421 | 0 / 0 |
| asilD_e32_f: fault, level D, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 173353 | 0 | 4177 | 4515 / 3407 |
| asilD_e8: rand, level D, NB=1 FD=8 BYTE_WE=1 RMW_FAST=0 ECC=1 GRAN=8 | PASS | 143975 | 0 | 0 | 0 / 0 |
| asilD_e8_f: fault, level D, NB=1 FD=8 BYTE_WE=1 RMW_FAST=0 ECC=1 GRAN=8 | PASS | 162190 | 0 | 0 | 4120 / 2507 |
| asilD_fd2: rand, level D, NB=1 FD=2 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 134589 | 0 | 2473 | 0 / 0 |
| asilD_nb2: rand, level D, NB=2 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 159816 | 0 | 2312 | 0 / 0 |
| b0: rand, level QM, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=0 GRAN=32 | PASS | 95325 | 0 | 1331 | 0 / 0 |
| b0_nb2: rand, level QM, NB=2 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=0 GRAN=32 | PASS | 144436 | 0 | 2302 | 0 / 0 |
| b0f: rand, level QM, NB=1 FD=8 BYTE_WE=0 RMW_FAST=1 ECC=0 GRAN=32 | PASS | 135806 | 0 | 1992 | 0 / 0 |
| e16: rand, level QM, NB=1 FD=8 BYTE_WE=1 RMW_FAST=0 ECC=1 GRAN=16 | PASS | 125354 | 0 | 1959 | 0 / 0 |
| e32: rand, level QM, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 168553 | 0 | 1227 | 0 / 0 |
| e32_f: fault, level QM, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 158831 | 0 | 4094 | 4504 / 3189 |
| e32_nb2: rand, level QM, NB=2 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 118150 | 0 | 2010 | 0 / 0 |
| e8: rand, level QM, NB=1 FD=8 BYTE_WE=1 RMW_FAST=0 ECC=1 GRAN=8 | PASS | 134989 | 0 | 0 | 0 / 0 |
| e8_f: fault, level QM, NB=1 FD=8 BYTE_WE=1 RMW_FAST=0 ECC=1 GRAN=8 | PASS | 162643 | 0 | 0 | 3975 / 2585 |
| fd4_a1: rand, level B, NB=1 FD=4 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 185730 | 0 | 2774 | 0 / 0 |
| nb4_a2: rand, level D, NB=4 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 101985 | 0 | 1821 | 0 / 0 |
| perf_b0: perf, level QM, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=0 GRAN=32 | PASS | 82451 | 0 | 1281 | 0 / 0 |
| perf_b0f: perf, level QM, NB=1 FD=8 BYTE_WE=0 RMW_FAST=1 ECC=0 GRAN=32 | PASS | 79932 | 0 | 1281 | 0 / 0 |
| qm_def: rand, level QM, NB=1 FD=8 BYTE_WE=1 RMW_FAST=0 ECC=0 GRAN=32 | PASS | 127921 | 0 | 0 | 0 / 0 |
| rp_a2: rstphase, level D, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 92836 | 0 | 2436 | 0 / 0 |
| rp_fast: rstphase, level QM, NB=1 FD=8 BYTE_WE=0 RMW_FAST=1 ECC=0 GRAN=32 | PASS | 68890 | 0 | 2205 | 0 / 0 |
| rp_qm: rstphase, level QM, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=0 GRAN=32 | PASS | 91820 | 0 | 2184 | 0 / 0 |
| safety_a1: safety, level B, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 235 | 0 | 0 | 0 / 0 |
| safety_a2: safety, level D, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 397 | 0 | 0 | 0 / 0 |
| safety_t17: safety, level D, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32, SAFE_TMO=17 | PASS | 289 | 0 | 0 | 0 / 0 |
| safety_t200: safety, level D, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32, SAFE_TMO=200 | PASS | 705 | 0 | 0 | 0 / 0 |
| sfi_a2: sfault, level D, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 833589 | 0 | 20633 | 10 / 2 |
| sfi_arq0: sfault, level D, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32, no AR queue | PASS | 758058 | 0 | 18121 | 12 / 3 |
| trace_ecc_l0: rand, level QM, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 114823 | 0 | 2217 | 0 / 0 |
| trace_ecc_l1: rand, level B, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 114823 | 0 | 2217 | 0 / 0 |
| trace_ecc_l2: rand, level D, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=1 GRAN=32 | PASS | 114823 | 0 | 2217 | 0 / 0 |
| trace_noecc: rand, level QM, NB=1 FD=8 BYTE_WE=0 RMW_FAST=0 ECC=0 GRAN=32 | PASS | 114823 | 0 | 2217 | 0 / 0 |

39 of 39 runs PASS.

Cycle equivalence: the handshake and SRAM-access trace of one seed is compared between the builds without ECC and with ECC at levels 0, 1 and 2 (`trace_*`): PASS, 26633 trace lines.

ECC unit tests: `tb_ecc.sv` (188 600 checks: single, double and single-address-bit errors of six D/A pairs) and `tb_ecc_func.sv` (121 192 checks: properties of the code matrix for 8 to 64 data bits and 1 to 16 address bits), both without errors.

Random power-up (`pu_*` runs of `run_cov4.sh`: every uninitialised flop starts at a random value; QM, level 1, level 2 with 1 and 2 banks, FIFO depth 2): 6 of 6 PASS, no alarm.

### 9.3 Mutation test (`verification/run_mutants4.sh`)

| Mutant | Verdict | Run that caught it |
|---|---|---|
| m01_merge_strobe_inverted | KILLED | rand 3 -DBWE=0 -DECC=0 |
| m02_ecc_no_correction | KILLED | fault 3 -DBWE=0 -DECC=1 -DGRAN=32 |
| m03_ue_flags_clean_word | KILLED | rand 3 -DBWE=0 -DECC=1 -DGRAN=32 |
| m04_ue_acc_never_set | KILLED | fault 3 -DBWE=0 -DECC=1 -DGRAN=32 |
| m05_fifo_empty_stuck_low | KILLED | rand 3 -DBWE=0 -DECC=0 |
| m06_rmw_no_write_skip | KILLED | fault 3 -DBWE=0 -DECC=1 -DGRAN=32 |
| m07_credit_check_false_alarm | KILLED | rand 3 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1 |
| m08_encoder_ignores_address | KILLED | fault 3 -DBWE=0 -DECC=1 -DGRAN=32 |
| m09_ue_not_reported | KILLED | fault 3 -DBWE=0 -DECC=1 -DGRAN=32 |
| m10_fifo_full_stuck_low | KILLED | rand 3 -DBWE=0 -DECC=0 |
| m11_shadow_decoder_wrong_addr | KILLED | rand 3 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2 |
| m12_lockstep_shadow_stalled | KILLED | rand 3 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2 |
| m13_hvalid_copy_wrong_set | KILLED | rand 3 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1 |
| m14_fifo_ptr_parity_wrong | KILLED | rand 3 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1 |
| m15_return_tag_check_removed | KILLED | sfault 32 +SFLO=32 +SFHI=33 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1 |
| m16_rmw_copy_compare_removed | KILLED | sfault 24 +SFLO=46 +SFHI=46 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1 |
| m17_return_bank_check_removed | KILLED | sfault 80 +SFLO=45 +SFHI=45 -DBWE=0 -DECC=1 -DGRAN=32 -DNB=2 -DASIL=1 |
| m18_return_alarm_not_connected | KILLED | sfault 32 +SFLO=32 +SFHI=33 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1 |
| m19_rmw_phase_copy_removed | KILLED | sfault 48 +SFLO=25 +SFHI=26 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=1 |
| m20_lockstep_compare_unqualified | KILLED | rand 3 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2 |
| m21_arq0_checker_bits_floating | KILLED | rand 3 -DBWE=0 -DECC=1 -DGRAN=32 -DASIL=2 -DARQ0 |

The table is the run before F36; `m22`, `m23` and control `c8` were added with F36 (results: bug fix report, F36).

21 of 21 mutants killed. 4 of 4 control runs (unchanged RTL under the targeted fault campaigns) pass, so those kills come from the removed check.

### 9.4 Fault-injection campaign (`sfault`)

Method: one single-bit upset (a flop or one FIFO storage bit) at one of 47 enumerated sites (49 at level 2 since F34: the use flags of the ECC copy compares; the table below is the 47-site campaign, the current figures are in section 7 of the bug fix report) and a random cycle 3–90 after the start of a concurrent read/write run (random bursts, partial strobes included), applied at the falling edge; up to 32 upsets per site (fewer when a site is not in use in a configuration). *Dangerous* = a wrong response, data, SRAM address or strobe, wrong stored data, or a hang. *Detected* = an alarm (`o_safe_flt`, an `o_safe_src` bit, or `o_safe_ue`) after the injection. *Silent* = dangerous and not detected. An alarm before the injection fails the run (none occurred).

| Campaign | Injections | Dangerous | Detected | Silent | Detection of dangerous |
|---|---|---|---|---|---|
| level 0 (QM), BYTE_WE=0 GRAN=32 | 1502 | 1138 | 18 | 1120 | 1.6 % |
| level 1, BYTE_WE=0 GRAN=32 | 1502 | 1138 | 1138 | 0 | 100.0 % |
| level 1, BYTE_WE=1 GRAN=8 | 1440 | 1082 | 1082 | 0 | 100.0 % |
| level 1, 2 banks, BYTE_WE=0 GRAN=32 | 1503 | 1147 | 1147 | 0 | 100.0 % |
| level 2, BYTE_WE=0 GRAN=32 | 1502 | 1138 | 1138 | 0 | 100.0 % |
| level 2, BYTE_WE=1 GRAN=8 | 1440 | 1080 | 1080 | 0 | 100.0 % |
| level 2, 2 banks, BYTE_WE=0 GRAN=32 | 1501 | 1129 | 1129 | 0 | 100.0 % |

Per-site tables: `results/cov/sf_*.sites.txt`.

**Check of the check:** the same testbench on the RTL as merged in PR #1 (`fe5a9ee`) reports 160 silent upsets at level 1 and 147 at level 2 (and the level-2 false alarm F26 in 27 cases); tables in `../sim/runs/qual_20261207/`.

### 9.5 What this does and does not show

* The ratio is over **single-point, single-bit upsets of the 47 enumerated state sites, sampled per site** (not weighted by flop count or failure rate). The sites are chosen by hand and are **not every flop**: checker flops, parity and complement copies and the shadow copies are not among them (section 9.7 flips many of the copies and shadows, not all). 0 silent in about 3 300 dangerous injections per level bounds the silent fraction of **this population** at about 0.1 % (95 %, rule of three); it says nothing about state outside the list. The campaign was written by the same author as the checks it measures.
* *Detected* is not *detected before the error left the interface*: **detection latency and the fault-tolerant time interval were not analysed.**
* Not modelled: transient faults on combinational nodes, multiple-point faults, common-cause faults between main and shadow, faults of the checkers themselves (latent-fault metric), clock/reset faults, faults in the SRAM macro periphery beyond what ECC covers.
* No SPFM, LFM or PMHF value is derived. ISO 26262 targets for orientation: SPFM ≥ 90 % (ASIL-B) / ≥ 99 % (ASIL-D); LFM ≥ 60 % / ≥ 90 %; PMHF < 100 FIT / < 10 FIT. Computing them needs failure rates, a cell-level safety analysis of the final netlist, latent-fault analysis and the system context.

### 9.6 Code coverage (`run_cov4.sh`, Verilator)

Union by RTL source point over all configurations and instances; nothing excluded.

| Metric | Without the runs that inject or force faults | All runs |
|---|---|---|
| Line | **99.0 %** (97 of 98) | 100 % (98 of 98) |
| Branch | **98.2 %** (108 of 110) | 100 % (110 of 110) |
| Toggle | **95.7 %** (8577 of 8958) | 97.9 % (8771 of 8958) |

The one line and two branches missed without forcing are the watchdog time-out in `m_vlsi_safe_mon.sv`. Line coverage is above 90 % because of `tb_ecc_func.sv`, which executes the code-matrix functions that the RTL only runs at elaboration; without it line coverage is 88.8 %. Functional coverage was not measured.

### 9.7 Specification-derived campaign (`run_spec.sh`, Verilator)

A second agent, which read only a behaviour extract of sections 2 to 6 of this document, wrote 24 obligations and the expected alarm source of each fault class ([../sim/docs/00_plan/spec_testplan.md](../sim/docs/00_plan/spec_testplan.md), `verification/spec_expected.svh`, included unchanged). The stimulus and the binding to internal state were coded by the author who knows the RTL. 26 build configurations.

* **All 24 obligations PASS**, including the random-traffic runs (23 of 23, 6591 to 6890 bursts each).
* SP-13 and SP-17 first **failed** at level 2: an upset of the beat counter on the last beat was not reported by lockstep (fixed, F28), and 5 of 180 upsets of the shadow arbiter toggle that was never used again were not reported (now counted as not exercised).
* A second agent that read sections 2 to 6 verbatim wrote a second set of expected values (`verification/spec_expected_b.svh`, `EXPSET=b`). Same stimulus, identical result. Its test plan was not used for stimulus.
* No upset of this campaign gave a wrong result without an alarm.

Where its stimulus is narrower than the plan, and the full table: [../sim/docs/verification_report.md](../sim/docs/verification_report.md) sections 4.0 and 4.3.

## 10. Fixed points (bugs found and corrected, including in the testbench)

Detailed per-fix account (symptom, root cause, files, evidence) and the list of what was not fixed: [BUG_FIX_REPORT.md](BUG_FIX_REPORT.md).

| # | Where | Problem | Fix | Found by |
|---|---|---|---|---|
| F1 | RMW + ECC, `sram_ctrl` | The RMW write-back strobe also rewrote **untouched** ECC code words: a bad word elsewhere in the SRAM word was silently re-encoded and its error hidden | Macro strobe only for groups with a strobe bit (`w_touch_g`, `w_stb[g]`) | fault test |
| F2 | RMW + ECC | An RMW over an **uncorrectable** word wrote the merged word back (turning a detected error into valid-looking data) | Skip the write-back (`reg_rmw_bad` → `w_wr_skip`), SLVERR on the burst via the registered flag | fault test |
| F3 | RMW / read credit | The RMW read must not be counted as a read issue (R-FIFO credit, return to the R FIFO) and must not collide with a normal read on the single port | `rmw_start` is separate from `rd_issue`; `bank_arb` blocks reads in the `rmw_start` cycle and in the forced write cycle; the credit invariant is checked in the TB (`CHECK_CRED`) | TB credit monitor |
| F4 | ECC | `f_ecc_r` (check-bit count) was a loop too slow to elaborate in Verilator | Closed form | simulation |
| F5 | Timing | Several paths were 19–24 levels (adder in `axbeat`, FIFO flag compare, ECC read path, parity after the late `err`) | Section 7 table | `ltp` |
| F6 | `ue_acc` | The UE accumulator (decides BRESP) had no protection: 4/4 injections dangerous and silent at levels 0, 1 and 2 in the first campaign | Complementary copy, registered mismatch on source bit 3 (level ≥ 1) | `sfault` |
| F7 | FIFO control | At level 1 pointer, flag and `hvalid`-type upsets were silent (detection 77 % of dangerous) | `PARA_CTL`: pointer parity + flag check; per-4-bit address parity (detection 99.4 %, the last residual closed by F13) | `sfault` |
| F8 | ECC compare / wide groups | The duplicated-decoder compare was decoder + XOR + wide OR (> 18 levels at GRAN=32, invisible in the flat flow); with `GRAN=64` the decode path itself is 19–20 levels at levels 1/2 | Registered difference bits before the OR; `PARA_SAFETY_LEVEL > 0` requires `PARA_ECC_GRAN ≤ 32` | in-context measurement with the kept-hierarchy flow |
| F9 | Testbench | Fault mode had no multi-beat RMW bursts: mutant `m04` survived | Step 4b | mutation test |
| F10 | Testbench | `tb_ecc*.sv` still used the old decoder port; stale files | New `tb_ecc.sv` with `achk`/`enc`/`dec`; old files removed | review |
| F11 | RTL (FAST mode) | `reg_m` (declared `logic`, written by `always_ff` in one generate branch and by a continuous `assign` in the other) is an Icarus elaboration error in merge-through mode | `always_comb reg_m = '0` in that generate branch (Icarus prints a harmless "no sensitivities" warning) | regression |
| F12 | Testbench | Credit-invariant and ECC-alarm checks fire by design under `sfault` | Disabled while `sfault_en`; timeout/abort made non-fatal there | `sfault` bring-up |
| F13 | Level 1 residual | `hvalid` of the read beat generator: 1 of 155 dangerous injections silent at level 1 | Complementary `hvalid` copy with registered mismatch in `m_vlsi_axbeat` (both generators) | `sfault` |
| F14 | Timing | Arbitration chain → watchdog → `o_safe_flt` was 19 levels in the hierarchical flow | Watchdog inputs registered | kept-hierarchy `ltp` |
| F15 | Safety / synthesis | The complement copies (`ue_acc`, `hvalid`, `err`, R-FIFO late bit) were written `~x`: synthesis may fold or merge the inversion, which silently removes the copy | Each complement is an explicit `VLSIT_CELL_INV` instance (`keep_hierarchy`, `dont_touch`); back-end must keep it (section 6.2) | review of the user's requirement |
| F16 | Timing | ASIL-B/D rose to 19 levels with the INV cell (+1) in front of the copy flop | R-entry parity per 16 bits at level 1, `o_safe_flt` from `reg_src`; syndrome / check-bit trees as balanced reduction XORs | `ltp` (flat and kept) |
| F17 | Testbench | Mutants `m08` (encoder address term) and `m13` (hvalid copy) reported `MUTATION NOT APPLIED` after the RTL text changed | Mutation patterns updated to the new text; a mutant that cannot be applied is shown as `MUTATION NOT APPLIED` and does not count as killed | `run_mutants4.sh` output |
| F18 | Timing / scope | 64-bit data at ASIL-D (decode + UE OR + INV copy of the R-FIFO late bit) measured 18–20 levels in the kept-hierarchy proxy, unconfirmable within the 18-level budget | `PARA_SAFETY_LEVEL > 0` requires `PARA_DATA_WD ≤ 32` (`g_bad_safe_wd`, error at time 0, checked by instantiating the top with 64-bit data and level 1: the message is printed); the 64-bit ASIL rows were removed from sections 7 and 8 | Stop-hook review of the open item |
| F19 | Safety, level ≥ 1 (escaped to `main`, PR #1) | Five return-path registers had **no check at any level**: `reg_ret_id`, `reg_ret_last`, `reg_ret_err` (RID / RLAST / RRESP), the RMW merge register `reg_m` and `reg_rmw_bad`; one upset gave a wrong response or wrong SRAM data with no alarm | Tag parity, return-bank parity, complement copies of `reg_m` / `reg_rmw_bad` → `o_ret_perr` → `o_safe_src[3]` | fault injection after F21–F23 |
| F20 | Safety, level 1 | RMW phase flags `ph_rd` / `ph_wr`: silent upsets at level 1 (level 2 saw them through lockstep) | Complement copies in `m_vlsi_rmw_ctl` | fault injection |
| F21 | Testbench (false PASS) | Upsets were applied at the rising edge and raced with the DUT flops; a rewritten flop lost the flip, counted as harmless | Inject at the falling edge, in a cycle in which the register is in use | second review |
| F22 | Testbench (false PASS) | The SRAM write data was never compared, so corrupted data written to the memory was not "dangerous" | SRAM data bits compared with the reference memory after every completed run | second review |
| F23 | Testbench (false PASS) | The detection flag was set and cleared on the same rising edge; the sticky alarm of one case was counted for the following cases | One process owns the flag, sampling at the falling edge; an alarm before an injection fails the run | mutants `m16` / `m17` survived |
| F24 | Testbench gap | The arbitration watchdog (`o_safe_src[5]`) and the ECC copy compare (`o_safe_src[7]`) were never raised by any run | Directed tests with `force` (mode `safety`; force record in the verification report) | toggle coverage |
| F25 | SRAM model | Zero-width part-select with ECC off rejected by Verilator | Select width kept ≥ 1 | Verilator build |
| F26 | Safety, level 2 (escaped to `main`, PR #1) | The lockstep compare included the head payload and bank selects of an **invalid** head. These flops have no reset, so main and shadow power up with unrelated values: `o_safe_src[6]` / `o_safe_flt` set on the first cycle after reset (4 of 4 random power-up seeds), a false safety fault | Compare them only while the head is valid; regression now runs random power-up (`pu_*` in `run_cov4.sh`) and rejects an unknown source bit 6..0 | alarm-before-injection check of the repaired campaign |
| F27 | Safety, level ≥ 1 with `PARA_AR_QUEUE_DEPTH=0` (in `main` until PR #2) | The error nets of the AR queue checker had no driver when the queue is not built: `o_safe_src[1]`, `[6]` and `o_safe_flt` were unknown in simulation, and their value in a netlist would be the synthesis tool's choice | Tie both nets to 0 in that generate branch | specification-derived campaign configuration without the AR queue; verilator `UNDRIVEN` lint |
| F28 | Safety, level 2 (in `main` until PR #3) | The lockstep compare did not include the remaining-beat counter of the beat generators: an upset of that counter in either copy while the head was on its last beat was not reported by lockstep (main copy: head parity reported it; shadow copy: no alarm). No wrong result observed | New output `o_hcnt` of `m_vlsi_axbeat`, compared with the head payload while the head is valid | specification-derived campaign, SP-13 and SP-17 |
| F29 | Arbitration, RMW FAST mode | A read cancelled by the forced RMW write of its bank still requested the arbiter, which counted it as served: a stream of partial writes starved a read until it ended (495 cycles with 256 beats, 2031 with 1024) | The cancelled read does not request (`o_req_read`, `m_vlsi_bank_arb`); latency in the same test 5 cycles | review F-001 |
| F30 | 8-bit data | `o_wr_any` was tied to 1 when no W flags are stored: a beat with `WSTRB = 0` overwrote the byte with OKAY | Flag taken from the stored strobe (`m_vlsi_axi_fifopack`) | review F-002 |
| F31 | ECC, `GRAN = 128` | The code matrix has at most 128 columns, so the address bits had no column: a word read from a wrong address returned OKAY | Elaboration error (`g_bad_gran_max`) | review F-004 |
| F32 | Banks | With 3 banks the bank select could name a bank that does not exist: 2 of 8 test words lost with OKAY | Elaboration error (`g_bad_banks`) | review F-005 |
| F33 | AXI | Unaligned INCR/FIXED bursts, legal in AXI4, returned SLVERR; `AxBURST = 2'b11` was written as WRAP with OKAY | New burst error rule (3.2) | review F-006 |
| F34 | Safety, level 2, 4-state simulation | The ECC copy compares ran in every cycle, also on data that nobody used: an unknown value stuck in `o_safe_src[7]` | Registered use flags mask the compares (`reg_dec_use`, `reg_enc_use`) | review F-007 |
| F35 | Lint, 16-bit data without ECC | Strobe slice sized by `PARA_ECC_GRAN` went out of range (`SELRANGE`); no functional error | Slice only with ECC on | review F-013 |
| F36 | Safety, level 2, latent fault | The use flags of F34 had no check: a flag stuck at 0 switched its ECC copy compare off without an alarm | Complementary copy of each flag (explicit INV), a difference sets `o_safe_src[7]` | `sfault` sites 47 and 48, `safety` checks `USE*`, mutants `m22`, `m23` |

## 11. Limits and open items

1. Indicative only (section 9.5): no certification evidence, no FMEDA on failure rates, no detection-latency / FTTI analysis.
2. Depth figures are a yosys/abc proxy, not STA; they vary ±2 levels with the netlist. A real library flow must be re-checked, especially at ASIL-D with `dont_touch` shadows. **The 2-bank safety configurations measure 19 levels in the flat flow (budget 18, section 7): open until STA.**
3. The depth of the shadow paths was measured with the kept-hierarchy flow (section 7), still a yosys proxy; a library flow with `dont_touch` shadows must repeat it.
4. Levels 1 and 2: no silent injection in the campaigns of sections 9.4 and 9.7. An upset of state that is never used again may go unreported (section 9.7). State outside the injected sites, multi-point faults and checker faults may still escape (section 9.5). Level 0 has no protection (1.6 % of dangerous upsets detected, by ECC).
5. The sticky flag has no clear input. The watchdog and credit checks are not periodically self-tested (no latent-fault coverage).
6. `PARA_ECC_GRAN > 64`, `PARA_ECC_GRAN + PARA_SRAM_IDX_WD > 128` and a `PARA_NUM_BANKS` that is not a power of 2 are elaboration errors (`$error` in a generate block). `PARA_RMW_FAST=1` with ECC, `PARA_SAFETY_LEVEL>0` without ECC and `PARA_SAFETY_LEVEL>0` with `PARA_ECC_GRAN>32` and `PARA_SAFETY_LEVEL>0` with `PARA_DATA_WD>32` are rejected by an `initial $error` guard at time 0 (simulators stop or report it; a synthesis flow that ignores `initial` will not), so they are not usable configurations.
7. A partial-write stream cannot exceed 1 beat per 2 cycles on a single-port macro; 1R1W macro would be needed.
8. WRAP bursts with an illegal length (not 2, 4, 8 or 16 beats) behave differently from 3RD (the flip mask derives from `len`); legal AXI4 bursts are identical.
9. Not exercised at system level: `PARA_DATA_WD` other than 32 and 64 (64-bit data is allowed at level 0 only), `NB>4`, `PARA_FIFO_DEPTH=2` at level 1, `PARA_SRAM_IDX_WD` other than 10 (the unit test covers other D/A pairs).
10. `AXI_SRAM_3RD/verification/run_regress.sh` was re-run unchanged on 2026-12-05: 16 `rand` runs and the `perf` run PASS (before the changes of 2026-12-24). It does not cover the 4TH options; use `verification/run_regress4.sh` for those.
11. At level 2 in a 4-state simulator `o_safe_src[7]` (and `o_safe_flt`) become unknown, and stay unknown until reset, when a word that was never written is read. Before F34 this also happened without any access. Initialise the SRAM first (section 5). F34 was checked with a 4-state simulation (yosys `sim`) and with 2-state random power-up runs.
12. Safety verdict: the repository owner reviewed the verification and lifted the integrity hold on 2026-12-26 (`../sim/INTEGRITY_HOLD.md`). This is not a sign-off: STA, CDC / RDC and gate-level checks have not been run.

## 12. How to run

Tools (Windows): oss-cad-suite at `C:\Tools\oss-cad-suite` (`iverilog`, `vvp`, `verilator_bin`, `yosys` + slang plugin). From Git Bash:

```sh
cd verification
./run4.sh <tag> <rand|perf|fault|safety|sfault> <rounds> <seed> -DBWE=0 -DRMWF=0 -DECC=1 -DGRAN=32 -DNB=1 -DFD=8 -DASIL=0
./run_spec.sh            # specification-derived campaign (Verilator), results/spec/summary.txt
EXPSET=b ./run_spec.sh   # same stimulus, second set of expected values, results/spec_b/summary.txt
./run_regress4.sh        # 39 runs and a cycle comparison (Icarus), summary in results/regress.txt
./run_regress4_vl.sh     # the same runs with Verilator, builds in parallel, results/vl/regress.txt
./run_mutants4.sh        # mutation test with control runs (Icarus), results/mutants.txt
./run_cov4.sh            # coverage and fault-injection campaigns (Verilator, needs a C++ compiler), results/cov/
```

Resource use: run one script at a time. Defaults are 2 compile jobs (`BUILD_JOBS`), 1 regression run and 2 mutants at a time (`JOBS`). Each script deletes its builds, raw coverage data and the logs of passing runs; `KEEP=1` keeps them (needed for `cov_merge.py --gaps`).

For `sfault`, `ROUNDS` is the total number of upsets (1568 = 49 sites × 32; sites 47 and 48 are skipped below level 2); `+SFLO=a +SFHI=b` restrict them to sites a..b.

ECC tests: `iverilog -g2012 -I ../rtl ../rtl/m_vlsi_ecc_achk.sv ../rtl/m_vlsi_ecc_enc.sv ../rtl/m_vlsi_ecc_dec.sv tb_ecc.sv -o ecc.vvp && vvp ecc.vvp` (encoder / decoder behaviour) and `iverilog -g2012 -I ../rtl tb_ecc_func.sv -o eccf.vvp && vvp eccf.vvp` (properties of the code matrix).
Lint: `verilator_bin --lint-only -Wall -f rtl/filelist.f --top-module m_vlsi_axi4_sram -GPARA_ECC_EN=1 -GPARA_SAFETY_LEVEL=2` (remaining warnings: unused signals of disabled options and `PINCONNECTEMPTY` on the unused `o_count`/`o_full` outputs; run with `-Wno-UNUSEDSIGNAL` to see only the latter). The unit test takes about 8 minutes.
