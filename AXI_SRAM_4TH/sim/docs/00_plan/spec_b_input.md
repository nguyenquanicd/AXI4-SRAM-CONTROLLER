## 2. Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `PARA_DATA_WD`, `PARA_ADDR_WD`, `PARA_ID_WD`, `PARA_LEN_WD` | 32, 32, 4, 8 | AXI widths |
| `PARA_FIFO_DEPTH`, `PARA_W/R/BFIFO_DEPTH` | 8 | FIFO depths (power of 2); R FIFO needs ≥ 4 entries for 1 beat/cycle |
| `PARA_NUM_BANKS` | 1 | Parallel SRAM banks |
| `PARA_INC_WD` | 12 | Address bits that may change inside a burst (4 KB) |
| `PARA_AR_QUEUE_DEPTH` | 4 | AR transaction queue (0 = none) |
| **`PARA_SRAM_BYTE_WE`** | 1 | 1: macro has write strobes (one per byte, or one per ECC code word when ECC is on). **0: no strobe, a partial AXI write becomes RMW** |
| **`PARA_RMW_FAST`** | 0 | 0: merged word is registered, 3 cycles per partial beat (short paths). 1: merge-through, 2 cycles per partial beat; **ECC must be off** |
| `PARA_SRAM_IDX_WD` | 10 | Word-address bits the macro decodes (folded into the ECC) |
| **`PARA_ECC_EN`** | 0 | SEC-DED on every SRAM word (check bits stored next to the data) |
| **`PARA_ECC_GRAN`** | 32 | Data bits per code word (divides `PARA_DATA_WD`, multiple of 8). 8: byte code words, byte writes need no RMW when the macro has one strobe per code word |
| **`PARA_SAFETY_LEVEL`** | 0 | 0 = QM, 1 = ASIL-B mechanisms, 2 = ASIL-D mechanisms; levels 1 and 2 need `PARA_ECC_EN=1`, `PARA_ECC_GRAN ≤ 32` and `PARA_DATA_WD ≤ 32` (wider code words or 64-bit data exceed the 18-level path budget; the RTL reports an error at time 0 through `initial $error`) |
| `PARA_SAFE_TMO` | 64 | Arbitration watchdog limit in cycles (level ≥ 1) |

Derived: `LPARA_NG` code words per SRAM word; `LPARA_CB` check bits per code word (4/5/6/7/8/9 for GRAN+IDX ≤ 4/11/26/57/120/…); `LPARA_SDW = DATA_WD + NG·CB` SRAM word width; `LPARA_MGW` macro strobe groups (1 when `PARA_SRAM_BYTE_WE=0`, NG with ECC, else one per byte).

## 3. Ports added to 3RD

| Port | Dir | Description |
|---|---|---|
| `o_safe_ce` | out | One-cycle pulse: a single-bit SRAM error was corrected |
| `o_safe_ue` | out | One-cycle pulse: an uncorrectable word was read (SLVERR returned) |
| `o_safe_flt` | out | Registered, sticky until reset: a safety mechanism fired |
| `o_safe_src[7:0]` | out | Sticky source bits (table in 6.3) |
| `o_sram_*` | — | Word is `{check bits of code words NG-1..0, data}` (`LPARA_SDW` bits); `o_sram_wstrb` has `LPARA_MGW` bits (constant 1 when the macro has no strobe) |

There is no input to clear the sticky flag; add one when the IP is integrated.

## 4. Read-modify-write

A beat is **partial** when some macro strobe group has `0 < strobe bits < all bits`. With `PARA_SRAM_BYTE_WE=1` and no ECC nothing is partial (the macro takes the byte strobes). With `PARA_SRAM_BYTE_WE=0` a beat with some but not all strobes set is partial (a beat with `wstrb = 0` writes nothing); with ECC and byte code words (`GRAN=8`) a strobe bit covers a whole code word, so nothing is partial.

Phases (single-port macro, one bank shown):

| Cycle | Phase | Action |
|---|---|---|
| c0 | `rmw_start` | Read at the head address. Nothing is popped: the head AW beat and the W-FIFO head stay in place |
| c1 | `ph_rd` | The old word returns; ECC decode and correction; bytes with a strobe are replaced by W data. **FAST:** the merged word is written in this cycle |
| c2 | `ph_wr` | Registered mode: the merged word (`reg_m`) is written; head beat and W entry are consumed |

Rules:

* The RMW read (`rmw_start`) is not a read issue: it returns to the merge path, not to the R FIFO, and takes no read credit. The bank arbiter does not issue a normal read in the cycle of an `rmw_start` (the single port is busy) and the forced RMW write blocks a read of its bank, so the read-credit invariant `credit + R-FIFO count + pending == 2**RPW` holds.
* Only the macro strobe groups that contain a strobe bit are written back (`w_touch_g`). With `MGW=1` (no strobe) all groups are written.
* Single-bit errors in a touched word are corrected and written back (implicit scrub). There is no background scrub engine.
* A touched word that is **uncorrectable** is not written back (`reg_rmw_bad` → `w_wr_skip`), the macro keeps its content, `o_safe_ue` pulses and the burst gets **SLVERR** on its single B response (`reg_ue_acc` accumulates over the beats, cleared at the B push).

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
* **Read:** a corrected word returns normally with `o_safe_ce`; an uncorrectable word returns with `RRESP = SLVERR` and `o_safe_ue`.
* **Guaranteed by the unit test (section 9.2):** all single-bit errors corrected; all double-bit errors flagged `ue`; all single-bit address errors flagged `ue`+`aerr`. Triple errors are not guaranteed (about 34–43 % are flagged, the rest are silently miscorrected, as with any SEC-DED).
* **Integration:** the macro content must be valid code words before the first read (initialise by a write sweep or an SRAM BIST); an uninitialised word is **not** guaranteed to be reported (some random contents are valid or correctable words).

## 6. Functional safety

### 6.1 Levels

| Level | `PARA_SAFETY_LEVEL` | Mechanisms |
|---|---|---|
| QM | 0 | none (ECC optional) |
| ASIL-B | 1 | ECC; one parity bit per FIFO entry (late `err` bit as an inverted copy; the R entry uses one parity bit per 16 bits, the other FIFOs one per entry); AW/AR head-state parity (one bit per 4 low address bits plus one for the rest); FIFO pointer parity + flag-versus-pointer check (`PARA_CTL`); complementary copies of the burst UE accumulator `reg_ue_acc` and of the `hvalid` flag of both beat generators (registered mismatch); RMW phase check with complementary copies of `ph_rd` / `ph_wr`; return-path state check (`sram_ctrl`: parity of the read-return tag `{id, last, err}` and of the return bank, complementary copies of the RMW merge register `reg_m` and of `reg_rmw_bad`); read-credit invariant; arbitration watchdog (its inputs registered, limit `PARA_SAFE_TMO + 1` cycles) |
| ASIL-D | 2 | Level 1 **except** the pointer check, which is replaced by the pointer shadows; plus per-byte FIFO parity; lockstep shadow of the control chain (both beat generators, arbiter, bank arbiter, RMW control) with registered comparators of the heads and of 16 control outputs (head payload and bank selects are compared only while the head is valid: the payload flops have no reset); shadow credit counter; shadow FIFO pointers and flags; duplicated ECC decoder and encoder with registered compare |

All checkers feed `m_vlsi_safe_mon`, which keeps every source in a sticky register (reset only) and drives `o_safe_flt`.

### 6.2 What the shadows need in the back-end

The lockstep copies have the same inputs and the same logic as the main copy; any tool that merges identical logic would remove them. The RTL marks the shadow modules `(* keep_hierarchy, dont_touch *)` and the shadow flops `(* keep *)`. **The back-end flow must honour `dont_touch` on these instances** (and a floorplan should place them apart or delay them for common-cause coverage; this RTL does not add a time delay between main and shadow).

**Complement copies use an explicit inverter cell.** The checks of `ph_rd`/`ph_wr` (`m_vlsi_rmw_ctl`), of `reg_m`/`reg_rmw_bad` (`m_vlsi_sram_ctrl`) and the following four checks store the logical complement of a signal in a second flop: the burst UE accumulator (`g_ue_chk` in the top), the `hvalid` flag and the `err` flag of both beat generators (`m_vlsi_axbeat`), and the late `err` bit of the R-FIFO entry (`m_vlsi_fifo`, `g_late`). Written as `~x`, the complement is an inverter that synthesis folds into the flop (inverted-output flop or De Morgan into the cone) and, with identical logic, can even merge with the main flop. Each complement is therefore an instance of `VLSIT_CELL_INV` marked `(* keep_hierarchy = "yes", dont_touch = "true" *)`; its output is the only driver of the copy flop. **The back-end must keep these INV instances** (no removal, no push-through of the inversion into the flop). Each adds one gate level in front of the copy flop; the depth figures of section 7 include it (kept-hierarchy flow).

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
| 7 | ECC encoder/decoder copy mismatch | 2 |

