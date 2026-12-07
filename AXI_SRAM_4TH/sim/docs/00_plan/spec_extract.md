# AXI4 to SRAM bridge: behaviour specification (extract)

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

Rules:

* The RMW read (`rmw_start`) is not a read issue: it returns to the merge path, not to the R FIFO, and takes no read credit. The bank arbiter does not issue a normal read in the cycle of an `rmw_start` (the single port is busy) and the forced RMW write blocks a read of its bank, so the read-credit invariant `credit + R-FIFO count + pending == 2**RPW` holds.
* Only the macro strobe groups that contain a strobe bit are written back. With `MGW=1` (no strobe) all groups are written.
* Single-bit errors in a touched word are corrected and written back (implicit scrub). There is no background scrub engine.
* A touched word that is **uncorrectable** is not written back, the macro keeps its content, `o_safe_ue` pulses and the burst gets **SLVERR** on its single B response (the error of any beat of the burst is remembered until that B response).

## 5. ECC

* **Code:** Hsiao odd-weight-column SEC-DED. One code word per `PARA_ECC_GRAN` data bits; the SRAM word is `{chk[NG-1], …, chk[0], data}`.
* **Address in ECC:** the word index `addr[BYTE_LSB +: IDX_WD]` is part of the code word (columns for the address bits), so a read from an address that differs in **one or two** word-index bits gives a non-zero syndrome. Larger address differences are not guaranteed: there are fewer check bits (6–8) than index bits (10), so some differences give a zero or a correctable-looking syndrome.
* **Syndrome classes (decoder):** `sbe` = syndrome of a valid single-bit position (data or check bit), corrected; `ue` = non-zero syndrome that is not a single-bit class; `aerr` ⊂ `ue` = syndrome of a single wrong address bit. `sbe` and `ue` are constant truth tables indexed by the syndrome (a mux tree, one level per syndrome bit).
* **Read:** a corrected word returns normally with `o_safe_ce`; an uncorrectable word returns with `RRESP = SLVERR` and `o_safe_ue`.
* **Guaranteed:** all single-bit errors corrected; all double-bit errors flagged `ue`; all single-bit address errors flagged `ue`+`aerr`. Triple errors are not guaranteed.
* **Integration:** the macro content must be valid code words before the first read (initialise by a write sweep or an SRAM BIST); an uninitialised word is **not** guaranteed to be reported (some random contents are valid or correctable words).

### 6.1 Levels

| Level | `PARA_SAFETY_LEVEL` | Mechanisms |
|---|---|---|
| QM | 0 | none (ECC optional) |
| ASIL-B | 1 | ECC; one parity bit per FIFO entry (the R entry uses one parity bit per 16 bits, the other FIFOs one per entry); AW/AR head-state parity (one bit per 4 low address bits plus one for the rest); FIFO pointer parity + flag-versus-pointer check; a second, inverted copy of the burst uncorrectable-error accumulator and of the head-valid flag of both beat generators, compared against the original; check of the read-modify-write phase state, with inverted copies of the phase flags; check of the state held between a read issue and its use (the ID, last flag and error flag of the returning read beat, the bank it returns from, the merged word of a read-modify-write and its uncorrectable flag); read-credit invariant; arbitration watchdog (limit `PARA_SAFE_TMO` cycles without progress while a request is pending) |
| ASIL-D | 2 | Level 1 **except** the pointer check, which is replaced by the pointer shadows; plus per-byte FIFO parity; lockstep shadow of the control chain (both beat generators, arbiter, bank arbiter, RMW control) with registered comparators of the heads and of 16 control outputs; shadow credit counter; shadow FIFO pointers and flags; duplicated ECC decoder and encoder with registered compare |

A safety monitor keeps every source in a sticky register (reset only) and drives `o_safe_flt`.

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

