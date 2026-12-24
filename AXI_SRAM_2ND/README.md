# AXI4 SRAM Controller

## Overview

This document describes the **AXI4 SRAM Controller**, a hardware IP block that provides an AXI4 interface to external/internal SRAM memory. The controller supports burst transfers and uses FIFO buffering to decouple AXI handshaking from SRAM access timing.

---

## Features

| Feature | Description |
|---------|-------------|
| **AXI Protocol** | AXI4 (Full) |
| **Read/Write Interface** | Independent read and write channels |
| **Burst Support** | INCR, WRAP, FIXED burst types |
| **Burst Length** | AXLEN = 0 (single) to 255 (256-beat burst) |
| **Data Width** | Configurable (`PARA_DATA_WD` bits) |
| **Address Width** | Configurable (`PARA_ADDR_WD` bits) |
| **ID Width** | Configurable (`PARA_ID_WD` bits) |
| **Buffering** | Synchronous FIFO-based for all AXI channels |
| **Arbitration** | Round-robin between read and write SRAM requests; per-bank when `PARA_NUM_BANKS` > 1 |
| **Narrow Transfers** | Supported — `AxSIZE` selects 1 to `PARA_DATA_WD/8` bytes/beat; address stride follows `2**AxSIZE` |
| **Byte Strobe** | Supported — `WSTRB` masks individual byte lanes on writes |
| **Error Response** | `BRESP`/`RRESP` return `SLVERR` when `AxSIZE` exceeds the bus width, `AxBURST` is the reserved value `2'b11`, or a WRAP start address is misaligned to `2**AxSIZE`. INCR and FIXED bursts may start unaligned |
| **SRAM Banking** | Optional multi-bank SRAM (`PARA_NUM_BANKS`, power of 2) with address-hash-based bank routing for read/write parallelism |

---

## Interface Signals

### AXI Write Address Channel (AW)
| Signal | Direction | Description |
|--------|-----------|-------------|
| `i_awaddr` | Input | Write address |
| `i_awvalid` | Input | Address valid |
| `o_awready` | Output | Address ready |
| `i_awburst` | Input | Burst type (00=FIXED, 01=INCR, 10=WRAP) |
| `i_awlen` | Input | Burst length (number of beats - 1) |
| `i_awid` | Input | Transaction ID |
| `i_awsize` | Input | Burst size — bytes/beat = `2**i_awsize`. Values above `log2(PARA_DATA_WD/8)` are flagged as an error (see Error Response). |

### AXI Write Data Channel (W)
| Signal | Direction | Description |
|--------|-----------|-------------|
| `i_wdata` | Input | Write data |
| `i_wstrb` | Input | Write strobe (`PARA_DATA_WD/8` bits) — one bit per byte lane; only asserted lanes are written to SRAM |
| `i_wvalid` | Input | Write data valid |
| `o_wready` | Output | Write data ready |
| `i_wlast` | Input | Last write data beat (present but not used internally) |

### AXI Write Response Channel (B)
| Signal | Direction | Description |
|--------|-----------|-------------|
| `o_bid` | Output | Write response ID |
| `o_bresp` | Output | Write response — `OKAY` (2'b00), or `SLVERR` (2'b10) if `AWSIZE` exceeded the bus width, `AWBURST` was `2'b11`, or a WRAP start address was misaligned to `2**AWSIZE` |
| `o_bvalid` | Output | Write response valid |
| `i_bready` | Input | Write response ready |

### AXI Read Address Channel (AR)
| Signal | Direction | Description |
|--------|-----------|-------------|
| `i_araddr` | Input | Read address |
| `i_arvalid` | Input | Address valid |
| `o_arready` | Output | Address ready |
| `i_arburst` | Input | Burst type |
| `i_arlen` | Input | Burst length |
| `i_arid` | Input | Transaction ID |
| `i_arsize` | Input | Burst size — bytes/beat = `2**i_arsize`. Same validity rule as `i_awsize`. |

### AXI Read Data Channel (R)
| Signal | Direction | Description |
|--------|-----------|-------------|
| `o_rid` | Output | Read response ID |
| `o_rdata` | Output | Read data |
| `o_rresp` | Output | Read response — `OKAY` (2'b00), or `SLVERR` (2'b10) if that beat's burst had an oversized ARSIZE, `ARBURST = 2'b11`, or a misaligned WRAP start address |
| `o_rvalid` | Output | Read data valid |
| `o_rlast` | Output | Last read data beat |
| `i_rready` | Input | Read data ready |

### SRAM Interface
One set of signals per bank (`PARA_NUM_BANKS`, default 1). Each is a `[PARA_NUM_BANKS-1:0]`-wide
packed array; with the default `PARA_NUM_BANKS = 1` this is bit-for-bit the same single-SRAM interface
as before, just wrapped in a 1-wide array dimension.

| Signal | Direction | Description |
|--------|-----------|-------------|
| `o_sram_addr` | Output | SRAM address per bank (byte address, un-hashed — see SRAM Banking) |
| `o_sram_wdata` | Output | SRAM write data per bank |
| `o_sram_wstrb` | Output | SRAM per-byte write strobe per bank (`PARA_DATA_WD/8` bits), passthrough of `i_wstrb` |
| `i_sram_rdata` | Input | SRAM read data per bank |
| `o_sram_we` | Output | SRAM write enable per bank (active high) |
| `o_sram_oe` | Output | SRAM output enable per bank (active high, asserted on read issue) |

---

## Architecture

**[Open the interactive architecture diagram](docs/architecture.html)** — a self-contained,
colorful HTML page (no build step, no CDN, open it directly in a browser) with searchable, hoverable
blocks and a notes panel describing each one. GitHub can't render interactive HTML inline, so there's no
static image embed here; clone the repo and open `docs/architecture.html` locally, or view it
through any static-file host. It covers the same ground this section used to show as three separate
static engineering schematics (top-level + AXFSM detail + `m_vlsi_sram_misc` detail) — those have been
retired in favor of the one interactive page, which stays in sync more easily and is easier to explore
than a static PNG.

The controller's top-level dataflow is unchanged since 1.3 (AxSIZE/WSTRB/error threading through the
existing signal paths, SRAM interface fanned out to N banks when `PARA_NUM_BANKS` > 1) — what changed in
1.6 is purely internal: `m_vlsi_sram_misc` is no longer one monolithic module but a thin wrapper around
three sub-modules (`m_vlsi_axi_fifopack`, `m_vlsi_bank_arb`, `m_vlsi_sram_fanout`; see the Module table
below), so the controller now has 7 sub-modules total instead of 4:

```
                    ┌─────────────────────────────────────────────────┐
                    │              m_vlsi_axi4_sram (Top)             │
                    │                                                 │
  AW ──────────────►│  u_axfsm_wr ──► u_awfifo ──┐                    │
  AR ──────────────►│  u_axfsm_rd ──► u_arfifo ──┤                    │
  W  ──────────────►│               u_wfifo  ────┤──► u_arbiter ──────│────► SRAM bank(s)
  B  ◄──────────────│               u_bfifo  ◄───┤                    │
  R  ◄──────────────│               u_rfifo  ◄───┘                    │
                    │         u_sram_misc (wrapper: u_axi_fifopack +  │
                    │         u_bank_arb + u_sram_fanout)             │
                    └─────────────────────────────────────────────────┘
```

```mermaid
graph LR
    subgraph AW_path["Write Address"]
        AWSIZE["i_awsize"] --> AXFSM_WR
        AW["AW: addr/len/burst/id"] --> AXFSM_WR["u_axfsm_wr"]
        AXFSM_WR -->|"addr, id, last, err"| AWFIFO["u_awfifo"]
    end
    subgraph W_path["Write Data"]
        W["W: wdata"] --> WFIFO["u_wfifo"]
        WSTRB["i_wstrb"] --> WFIFO
    end
    subgraph AR_path["Read Address"]
        ARSIZE["i_arsize"] --> AXFSM_RD
        AR["AR: addr/len/burst/id"] --> AXFSM_RD["u_axfsm_rd"]
        AXFSM_RD -->|"addr, id, last, err"| ARFIFO["u_arfifo"]
    end

    AWFIFO --> MISC["u_sram_misc\n(wrapper: fifopack +\nbank_arb + fanout)"]
    WFIFO --> MISC
    ARFIFO --> MISC
    ARBITER["u_arbiter\n(tie-break only\nwhen banks collide)"] <--> MISC

    MISC -->|"we/oe/addr/wdata/wstrb\nper bank"| BANK0["SRAM bank 0"]
    MISC -.->|"bank 1..N-1\n(PARA_NUM_BANKS>1)"| BANKN["SRAM bank N-1"]

    MISC --> BFIFO["u_bfifo"] --> B["B: bid/bresp"]
    MISC --> RFIFO["u_rfifo"] --> R["R: rid/rdata/rresp/rlast"]
```

| Module | Purpose |
|--------|---------|
| `m_vlsi_axi4_sram` | Top-level: instantiates and wires all sub-modules |
| `m_vlsi_axfsm` | AXI Address FSM — handles AW/AR handshaking, burst address generation (INCR/WRAP/FIXED) sized by AxSIZE, alignment/oversize error detection, pushes address+ID+last+err into FIFOs |
| `m_vlsi_fifo` | Parameterized synchronous FIFO with extra-MSB full/empty detection |
| `m_vlsi_arbiter` | Round-robin arbiter; now only breaks ties when a pending write and read hash to the same SRAM bank (always the case when `PARA_NUM_BANKS = 1`) |
| `m_vlsi_sram_misc` | Structural wrapper only — instantiates the three sub-modules below with the same external port list it always had, so nothing upstream needed to change |
| `m_vlsi_axi_fifopack` | AW/AR/W FIFO input packing + field unpack, R/B FIFO input packing, AXI R/B channel output unpack (pure combinational) |
| `m_vlsi_bank_arb` | Request generation, address-to-bank hash (XOR), grant/issue decision, FIFO push/pop control — the module's decision core |
| `m_vlsi_sram_fanout` | Per-bank SRAM control/data fan-out + the one-cycle read pipeline register that remembers which bank a pending read landed on |

---

## Design Description

### 1. AXFSM (AXI Address Finite State Machine)

*Click `u_axfsm_wr` / `u_axfsm_rd` in the [architecture diagram](docs/architecture.html) for the
beat counter, the address-calculation mux (FIXED/INCR/WRAP), and the AxSIZE alignment/error path
described below.*

Two independent AXFSM instances handle the AW and AR channels. Each FSM has two states:

| State | Description |
|-------|-------------|
| `S_IDLE` | Waiting for AXVALID & AXREADY handshake. Accepts a new address transaction. |
| `S_ADDR` | Emitting burst beats. Pushes one address per cycle into the corresponding FIFO (AWFIFO or ARFIFO) as long as the FIFO is not full. |

**Handshake:** AXREADY is asserted combinationally when the FSM is in `S_IDLE` and the downstream FIFO is not full.

**Address Calculation:**
- On handshake, the FSM loads `i_axaddr`, `i_axlen`, `i_axburst`, `i_axid`, and `i_axsize` into registers.
- The beat counter is initialized to `i_axlen + 1`.
- Each time a beat is pushed to the FIFO, the counter decrements and the address is updated using the
  registered transfer size (`size_bytes = 2**reg_axsize`, not a fixed `PARA_DATA_WD/8`):

| Burst Type | Address Update |
|------------|---------------|
| FIXED (00) | Address unchanged |
| INCR (01) | `addr = addr + size_bytes` |
| WRAP (10) | `addr = addr + size_bytes`, unless that lands exactly on the burst's upper wrap boundary (`wrap_lower + size_bytes*burst_len`, `wrap_lower = start_addr & ~(size_bytes*burst_len - 1)`), in which case the address wraps back to `wrap_lower` instead |

**Last Beat:** `o_last` is asserted when the beat counter equals 1 (the final beat of the burst).

**Alignment / Oversize Error:** Computed once at the handshake and held for the whole burst:
- `i_axsize > log2(PARA_DATA_WD/8)` — the master requested more bytes/beat than the bus can carry, or
- `i_axburst == 2'b11` — reserved burst type, or
- WRAP with `i_axaddr & (size_bytes - 1) != 0` — AXI4 requires an aligned start address for WRAP.

INCR and FIXED may start unaligned (AXI4). The address advances by `size_bytes`, so every beat stays in
the bus word of its aligned address, and `WSTRB` selects the bytes of the first beat. The low
`log2(PARA_DATA_WD/8)` bits of `o_sram_addr` are then not zero; the SRAM must use the word address only.

The result (`o_err`) is pushed into AW/ARFIFO alongside `addr`/`id`/`last` and turned into `SLVERR` by
`m_vlsi_sram_misc` (see section 5) instead of silently corrupting or accepting the transfer.

```mermaid
stateDiagram-v2
    [*] --> S_IDLE
    S_IDLE --> S_ADDR: hs (AXVALID & AXREADY)\ncapture addr/len/burst/id/axsize\nreg_cnt_addr <= axlen+1\nreg_err <= oversize | reserved burst | misaligned WRAP
    S_ADDR --> S_ADDR: beat_fire (FIFO not full & !cnt_done)\npush {addr,id,last,err}\naddr = addr_calc (INCR: +=size_bytes; WRAP: +=size_bytes, wrapping at the window boundary)\ncnt_addr--
    S_ADDR --> S_IDLE: cnt_addr_done (last beat pushed)
    note right of S_ADDR
        o_last asserted when
        reg_cnt_addr == 1
    end note
```

### 2. FIFO Buffers

All FIFOs share the same depth, derived from `PARA_FIFO_DEPTH`:

| FIFO | Data Width | Purpose |
|------|------------|---------|
| **AWFIFO** | `PARA_ADDR_WD + PARA_ID_WD + 2` | Buffers write address commands: `{last, err, id, addr}` |
| **WFIFO** | `PARA_DATA_WD + PARA_DATA_WD/8` | Buffers write data + WSTRB: `{wstrb, wdata}` |
| **ARFIFO** | `PARA_ADDR_WD + PARA_ID_WD + 2` | Buffers read address commands: `{last, err, id, addr}` |
| **RFIFO** | `PARA_DATA_WD + PARA_ID_WD + 2 + 1` | Buffers read data responses (data + ID + RRESP + last flag) |
| **BFIFO** | `PARA_ID_WD + 2` | Buffers write responses (ID + BRESP) |

The `err` bit (one per AW/AR FIFO entry) is the alignment/oversize error latched by the AXFSM (see
section 1) — it doesn't change FIFO depth or arbitration, only what `m_vlsi_sram_misc` drives onto
`BRESP`/`RRESP` for that entry.

**FIFO full/empty detection:** Uses an extra MSB on the read/write pointers. Full is detected when MSBs differ but lower bits match; empty is detected when pointers are equal.

**Benefits:**
- Decouples AXI handshake from SRAM timing
- Allows back-to-back transfers without stalling
- READY generation is based on FIFO occupancy

### 3. Arbiter

A round-robin arbiter manages SRAM access between read and write paths:

- `arb_toggle` flips after each granted operation (write or read).
- When both requests are present, the toggle determines which wins.
- When only one request is present, that request wins immediately.

| Condition | Result |
|-----------|--------|
| Write only | Write granted |
| Read only | Read granted |
| Both, toggle=0 | Write granted |
| Both, toggle=1 | Read granted |

This ensures fair access and prevents starvation.

**With `PARA_NUM_BANKS` > 1**, this arbiter's decision is only *consulted* when the pending write's and
pending read's target banks hash to the same value (`bank_conflict`, see section 8) — otherwise both
proceed in the same cycle to their independent banks without needing arbitration at all. With the
default `PARA_NUM_BANKS = 1`, every bank hash is 0, so `bank_conflict` reduces to "both requested" and
this table's behavior is unchanged from before.

### 4. AXI ID Handling

The AXI ID (`PARA_ID_WD` bits) is preserved end-to-end from the address channel to the corresponding response channel, as required by the AXI4 specification:

**Write path (AW → B):**
1. `i_awid` is captured by `u_axfsm_wr` on the AW handshake and stored in `reg_id`
2. The ID is packed into AWFIFO alongside the address, last flag, and error flag: `{last, err, id, addr}`
3. When the last beat is processed, the ID and err are extracted from AWFIFO and pushed to BFIFO:
   `{id, (err ? SLVERR : OKAY)}`
4. BFIFO outputs `o_bid` and `o_bresp`

**Read path (AR → R):**
1. `i_arid` is captured by `u_axfsm_rd` on the AR handshake and stored in `reg_id`
2. The ID is packed into ARFIFO alongside the address, last flag, and error flag: `{last, err, id, addr}`
3. When a read is issued to SRAM, the ID, last, and err are captured from ARFIFO into `reg_rd_id_d`,
   `reg_rd_last_d`, `reg_rd_err_d` (plus `reg_rd_bank_d`, see section 8)
4. On the next cycle, the SRAM read data is pushed to RFIFO with the captured ID/err:
   `{id, (err ? SLVERR : OKAY), rdata, last}`
5. RFIFO outputs `o_rid`, `o_rdata`, `o_rresp`, and `o_rlast`

**Note:** The controller does not reorder transactions. IDs are returned in the same order they were received on the address channel.

### 5. SRAM Interface & Datapath (`m_vlsi_sram_misc`)

*Click `u_axi_fifopack` / `u_bank_arb` / `u_sram_fanout` in the
[architecture diagram](docs/architecture.html) for how `m_vlsi_sram_misc`'s three sub-modules
divide up FIFO field pack/unpack, request generation + the bank-hash/grant branch, per-bank SRAM
fan-out, and the err→SLVERR response muxes.*

**Write path:**
- A write is granted (`w_wr_issue`) when AWFIFO/WFIFO both have entries, BFIFO has room for the
  eventual BRESP if this is a burst's last beat, and — only if this write's target bank collides with
  a pending read's target bank — the arbiter has picked write (see section 8).
- On grant, the AWFIFO and WFIFO are popped simultaneously.
- SRAM address comes from AWFIFO; write data and WSTRB come from WFIFO (`{wstrb, wdata}`).
- `o_sram_we` is asserted, on the bank selected by the address hash, for the write cycle **unless the
  entry's `err` bit is set** — a SLVERR beat still pops AWFIFO/WFIFO and still posts BRESP=SLVERR
  normally, it just performs no SRAM write (see Alignment / Oversize Error below). `o_sram_wstrb`
  carries WSTRB through unchanged — masking which byte lanes a non-error write actually writes.
- When the `last` flag from AWFIFO is set, a BRESP entry (ID + `OKAY`/`SLVERR` per the entry's `err`
  bit) is pushed to BFIFO.

**Read path:**
- A read is granted (`w_rd_issue`) when ARFIFO has an entry, RFIFO has room, no read is already
  pending, and — only on a bank collision with a pending write — the arbiter has picked read.
- `o_sram_oe` is asserted, on the bank selected by the address hash, during the read-issue cycle.
- A `reg_rd_pending` register captures the read ID, last flag, error flag, and target bank; on the next
  cycle the SRAM read data (`i_sram_rdata` from the captured bank) is pushed to RFIFO.
- Only one read can be in-flight at a time system-wide (`~reg_rd_pending` gates the read request), even
  with multiple banks — see Constraints and Limitations.

**AXI Response:**
- R channel: `o_rvalid = ~rfifo_empty`. Data, ID, RRESP (`OKAY` or `SLVERR`), and `o_rlast` come from
  RFIFO.
- B channel: `o_bvalid = ~bfifo_empty`. ID and BRESP (`OKAY` or `SLVERR`) come from BFIFO.

**WREADY:** `o_wready = ~wfifo_full`. WFIFO push occurs when `i_wvalid & o_wready`.

### 6. Narrow Transfer Support

`AxSIZE` (`i_awsize`/`i_arsize`) selects `2**AxSIZE` bytes per beat, from 1 byte up to the full bus
width (`PARA_DATA_WD/8`). The AXFSM (section 1) uses this size — not a fixed `PARA_DATA_WD/8` — for the
INCR/WRAP address stride and the WRAP mask, and validates it (burst error check, section 1) at the
handshake. `m_vlsi_sram_misc` doesn't need to know the size directly: it always presents a full
`PARA_DATA_WD`-wide word to the SRAM, and `WSTRB` (section below) is what actually narrows a write down
to the requested byte lane(s). Reads always return the full word; only the byte lane(s) at the
requested address are meaningful to the master, per the AXI4 narrow-transfer model.

**WRAP windowing (fixed):** earlier revisions computed the WRAP next-address as `(addr + size_bytes) &
~(size_bytes - 1)`, which re-aligns each beat to a `size_bytes` boundary but is arithmetically identical
to INCR — a WRAP burst never actually wrapped, it just kept incrementing past its window (e.g. a 4-beat,
32-bit WRAP starting at `0x88` should visit `0x88, 0x8C, 0x80, 0x84`; the old formula produced
`0x88, 0x8C, 0x90, 0x94`, silently overwriting whatever was at `0x90`/`0x94`). The AXFSM now latches the
burst's true wrap window at the handshake (`reg_wrap_lower = i_axaddr & ~(size_bytes*burst_len - 1)`,
`reg_wrap_mask = size_bytes*burst_len - 1`, both from the *incoming* `i_axaddr`/`i_axlen`/`i_axsize`,
same as the alignment/oversize check) and `addr_calc` wraps back to `reg_wrap_lower` exactly when the
next INCR-style step would land on the window's upper boundary — see the Burst Type table above. This
bug predated this revision (the previous fixed-`PARA_BYTE_COUNT` formula had the same property for
full-width transfers) and was unrelated to narrow-transfer support; it surfaced because extending the
formula for narrow sizes made the simplification more visible, and was fixed alongside this revision's
other changes once found. `sim/vcs/env/axi_svt_basic_env.sv`'s testbench reference model (`next_addr()`)
had the identical bug and was fixed the same way — see that file and `sim/vcs/README.md`'s
`wrap_window_spec_check_axi_sram_test` entry.

### 7. Write Strobe (WSTRB)

`i_wstrb` (`PARA_DATA_WD/8` bits, one per byte lane) travels alongside `i_wdata` through WFIFO
(`{wstrb, wdata}`) and comes out the other side as `o_sram_wstrb`, asserted only while `o_sram_we` is
asserted for that bank. The controller itself does no byte-masking logic — it's a pure passthrough to
the SRAM, which is expected to implement per-byte write enables (as most on-chip SRAM macros do). Bytes
not selected by `WSTRB` are left unmodified by the write.

### 8. SRAM Banking (`PARA_NUM_BANKS`)

Optional multi-bank SRAM for read/write access parallelism. `PARA_NUM_BANKS` (power of 2, default 1)
sets the number of independent SRAM banks; the SRAM interface (section "SRAM Interface" above) becomes
a `PARA_NUM_BANKS`-wide array of otherwise-identical single-bank interfaces.

**Bank selection (hash):** for a byte address, `bank_sel = addr[BYTE_LSB +: BANK_WD] ^
addr[ADDR_WD-1 -: BANK_WD]` — the index bits directly above the byte offset, XORed with the top address
bits, so address strides equal to the bank count don't pin every access onto a single bank. Computed
independently for the current AWFIFO head (write) and ARFIFO head (read) every cycle — since each FIFO
entry is a single beat, a burst whose beats span multiple banks is routed correctly beat-by-beat with
no extra logic.

```mermaid
graph LR
    AWH["AWFIFO head addr"] --> LOWW["addr[BYTE_LSB +: BANK_WD]"]
    AWH --> HIGHW["addr[ADDR_WD-1 -: BANK_WD]"]
    LOWW --> XORW["XOR"]
    HIGHW --> XORW
    XORW --> BSW["bank_sel_wr"]

    ARH["ARFIFO head addr"] --> LOWR["addr[BYTE_LSB +: BANK_WD]"]
    ARH --> HIGHR["addr[ADDR_WD-1 -: BANK_WD]"]
    LOWR --> XORR["XOR"]
    HIGHR --> XORR
    XORR --> BSR["bank_sel_rd"]

    BSW --> CMP{"bank_sel_wr\n== bank_sel_rd?"}
    BSR --> CMP
    CMP -->|"yes: bank_conflict"| ARB["m_vlsi_arbiter\n(toggle-based tie-break)"]
    CMP -->|"no"| BOTH["write AND read granted\nsame cycle, different banks"]
    ARB --> ONE["only one of write/read\ngranted this cycle"]
```

**Capacity model:** each bank receives the *full, un-hashed* byte address (`o_sram_addr[k]` = the
original address, not a reduced/compacted offset) — the hash only decides *which* bank a given address
routes to, it does not partition the address space for capacity. This means banking here is purely for
*access parallelism* (an address always resolves to exactly one bank, deterministically), not capacity
multiplication; each bank must independently be large enough to hold the full addressable range if the
external memory is sized that way.

**Concurrency:** a pending write and a pending read only arbitrate (mutually exclude) when they hash to
the *same* bank; otherwise both are granted in the same cycle since the banks are physically
independent (see sections 3 and 5). The single-outstanding-read limitation (section 5 / Constraints) is
unchanged and still applies system-wide, not per-bank — two reads to two different banks still can't be
in flight simultaneously in this revision.

**`PARA_NUM_BANKS = 1` (default):** implemented as its own `generate` branch in `m_vlsi_sram_misc` that
reuses the pre-bank-hashing grant expressions verbatim, rather than a single parameterized formula that
happens to reduce to the same thing at `PARA_NUM_BANKS = 1`. An earlier single-formula version was
hand-proven algebraically equivalent at `PARA_NUM_BANKS = 1` but caused real, repeatable data corruption
in 4 directed tests (`alternating_rw_burst_len`, `id_reuse_pending`, `read_modify_write_hazard`,
`zero_delay_flood`) under simulation — the discrepancy was never root-caused, only bisected away by
duplicating the original code path exactly. The full ~50-test regression suite (default
`PARA_NUM_BANKS = 1` throughout) passes end-to-end against this `generate`-split version.
`PARA_NUM_BANKS > 1` uses the bank-hash-aware branch described above. It now has directed test coverage
— `sim/vcs/tests/ts.multibank_concurrency_check_{2,4}banks_axi_sram_test.sv`, run via `make
run_multibank` (each bank count needs its own compile via the DUT wrapper's `generate for`
bank-instantiation loop and `-pvalue+axi_dut_sv_wrapper.PARA_NUM_BANKS=N`, see
`sim/vcs/env/axi_dut_sv_wrapper.sv`) — checking that a concurrent write+read to two *different* banks
and to the *same* bank (forcing the arbiter tie-break) both complete with correct data. **Confirmed
passing** at both `PARA_NUM_BANKS=2` and `PARA_NUM_BANKS=4` (2026-09-26, `make run_multibank`) — see
`sim/vcs/README.md` Current Validation Status.

---

## Operational Behavior

### Write Transaction

1. Master asserts `i_awvalid` with address, `i_awlen`, `i_awburst`, `i_awid`, `i_awsize`
2. Controller asserts `o_awready` if FSM is idle and AWFIFO has space
3. FSM transitions to `S_ADDR`, checks `i_awsize`, `i_awburst` and the WRAP alignment
   (latching `err` for the burst), and begins pushing burst addresses into AWFIFO at a `2**i_awsize`
   stride
4. Master asserts `i_wvalid` with write data and `i_wstrb`
5. Controller asserts `o_wready` if WFIFO has space
6. Write is granted when both AWFIFO and WFIFO are non-empty; if the next AWFIFO entry is a burst's
   last beat, the grant is also held off while BFIFO is full (so a completed write always has room to
   post its BRESP); if a pending read targets the same SRAM bank, the round-robin arbiter breaks the tie
7. On each write grant, one entry is popped from AWFIFO and WFIFO; if the entry's `err` bit is clear,
   data is written to the selected SRAM bank with `WSTRB`-masked byte lanes — if `err` is set, the pop
   and response bookkeeping still happen but the SRAM write is suppressed
8. When the last beat's address is processed, a BRESP entry (`OKAY` or `SLVERR` per the burst's latched
   `err`) is pushed to BFIFO
9. Controller asserts `o_bvalid` with the BRESP from step 8
10. Master asserts `i_bready` to complete transaction

```mermaid
sequenceDiagram
    participant M as Master
    participant FSM as u_axfsm_wr
    participant AWF as AWFIFO
    participant WF as WFIFO
    participant MISC as u_sram_misc
    participant SRAM as SRAM bank[k]
    participant BF as BFIFO

    M->>FSM: AWVALID, awaddr/len/burst/id/awsize
    FSM-->>M: AWREADY (idle & AWFIFO not full)
    FSM->>FSM: check awsize, awburst, WRAP alignment -> latch err
    loop each beat
        FSM->>AWF: push {last, err, id, addr}
    end
    M->>WF: WVALID, wdata/wstrb
    WF-->>M: WREADY (not full)
    MISC->>AWF: pop (grant, gated by BFIFO room on last beat)
    MISC->>WF: pop
    alt err clear
        MISC->>SRAM: we, addr, wdata, wstrb (bank = hash(addr))
    else err set
        Note over MISC,SRAM: we suppressed -- no SRAM write
    end
    alt last beat
        MISC->>BF: push {id, err ? SLVERR : OKAY}
    end
    BF-->>M: BVALID / bid / bresp
    M->>BF: BREADY
```

### Read Transaction

1. Master asserts `i_arvalid` with address, `i_arlen`, `i_arburst`, `i_arid`, `i_arsize`
2. Controller asserts `o_arready` if FSM is idle and ARFIFO has space
3. FSM transitions to `S_ADDR`, checks `i_arsize`, `i_arburst` and the WRAP alignment
   (latching `err` for the burst), and begins pushing burst addresses into ARFIFO at a `2**i_arsize`
   stride
4. Read is granted when ARFIFO is non-empty, RFIFO is not full, and no read is pending; if a pending
   write targets the same SRAM bank, the round-robin arbiter breaks the tie
5. On read grant, the address is popped from ARFIFO, the selected SRAM bank is accessed, and
   `reg_rd_pending` (with id/last/err/bank) is set
6. On the next cycle, SRAM read data from the captured bank is pushed to RFIFO with RRESP (`OKAY` or
   `SLVERR` per the burst's latched `err`), `reg_rd_pending` is cleared
7. Controller asserts `o_rvalid` with read data and RRESP from RFIFO
8. Master asserts `i_rready` to accept data
9. Steps 7-8 repeat for each beat in the burst

```mermaid
sequenceDiagram
    participant M as Master
    participant FSM as u_axfsm_rd
    participant ARF as ARFIFO
    participant MISC as u_sram_misc
    participant SRAM as SRAM bank[k]
    participant RF as RFIFO

    M->>FSM: ARVALID, araddr/len/burst/id/arsize
    FSM-->>M: ARREADY (idle & ARFIFO not full)
    FSM->>FSM: check arsize, arburst, WRAP alignment -> latch err
    loop each beat
        FSM->>ARF: push {last, err, id, addr}
    end
    MISC->>ARF: pop (grant: ARFIFO ne, RFIFO not full, no read pending)
    MISC->>SRAM: oe, addr (bank = hash(addr))
    MISC->>MISC: reg_rd_pending <= 1\ncapture id/last/err/bank
    Note over MISC,SRAM: next cycle, SRAM read completes
    MISC->>RF: push {id, err ? SLVERR : OKAY, rdata, last}
    RF-->>M: RVALID / rid / rdata / rresp / rlast
    M->>RF: RREADY
```

---

## Constraints and Limitations

| Constraint | Description |
|------------|-------------|
| **No exclusive access** | Exclusive monitor not implemented |
| **No locking** | Locked transfers not supported |
| **Single read in-flight** | Only one SRAM read can be pending at a time (`reg_rd_pending`), system-wide — not per-bank even when `PARA_NUM_BANKS` > 1 |
| **Read throughput capped at 0.5 beat/cycle** | Direct consequence of the single-read-in-flight design: `reg_rd_pending` is set the cycle a read issues and only clears the *following* cycle (when its data is pushed to RFIFO), so `o_req_read` (gated by `~reg_rd_pending`) can grant at most once every 2 cycles even under continuous back-to-back read requests with RFIFO never full. Sustained read-only traffic is therefore bounded to half the SRAM's cycle rate, independent of `PARA_NUM_BANKS`. |
| **Only one error condition detected** | `SLVERR` is generated solely for an oversized AxSIZE, the reserved AxBURST `2'b11` or a misaligned WRAP start address. No other error sources (e.g. address decode, ECC) are modeled — a valid, aligned access is always `OKAY` |
| **SLVERR writes perform no SRAM write** | A write burst whose latched `err` bit is set still pops AWFIFO/WFIFO and posts BRESP=SLVERR normally, but `o_sram_we` is suppressed for that beat — the SRAM contents are left unmodified rather than written with a misaligned/oversized request. |
| **Bank hashing doesn't add capacity** | With `PARA_NUM_BANKS` > 1, each bank receives the full un-hashed address (access-parallelism only); it does not partition/multiply total addressable capacity — see Design Description section 8 |
| **i_wlast unused** | The WLAST input is present in the port list but not used internally; last-beat tracking is done by the AXFSM |

---

## Configuration Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `PARA_DATA_WD` | Integer | 32 | Data width in bits |
| `PARA_ADDR_WD` | Integer | 32 | Address width in bits |
| `PARA_ID_WD` | Integer | 4 | AXI ID width in bits |
| `PARA_LEN_WD` | Integer | 8 | Burst length field width (supports up to 256 beats) |
| `PARA_FIFO_DEPTH` | Integer | 8 | All FIFO depths (power of 2). All 5 FIFOs share the same depth. |
| `PARA_NUM_BANKS` | Integer | 1 | Number of parallel SRAM banks (power of 2; any other value is an elaboration error). 1 = original single-SRAM behavior; see Design Description section 8. |

---

## Compliance

| AXI Feature | Supported |
|-------------|-----------|
| Burst transfers | ✅ |
| Single transfers | ✅ |
| INCR burst | ✅ |
| WRAP burst | ✅ |
| FIXED burst | ✅ |
| Narrow transfers | ✅ |
| Byte strobes | ✅ |
| Error response (SLVERR on misalignment/oversize) | ✅ |
| Exclusive access | ❌ |
| Locked transfers | ❌ |
| DECERR / other error sources | ❌ |

---

## Revision History

| Version | Date | Description |
|---------|------|-------------|
| 1.0 | 2026-04-02 | Initial specification |
| 1.1 | 2026-04-11 | Updated to match actual RTL implementation: corrected parameters, FIFO structure, arbiter behavior, read path model |
| 1.2 | 2026-09-19 | Bug fix: `m_vlsi_axfsm` beat counter widened by 1 bit — 256-beat bursts (`AWLEN`/`ARLEN` = 255) were silently dropped due to 8-bit counter overflow (255+1 wrapped to 0). Bug fix: `m_vlsi_sram_misc` write grant (`o_req_write`) now also checks BFIFO occupancy on a burst's last beat, preventing BRESP loss when BFIFO is full |
| 1.3 | 2026-09-19 | Feature: narrow transfer support (`i_awsize`/`i_arsize`, address stride follows `2**AxSIZE`); write strobe support (`i_wstrb`/`o_sram_wstrb`, byte-lane masked writes); address alignment/oversize checking with `SLVERR` response (previously hardwired `OKAY`); optional multi-bank SRAM (`PARA_NUM_BANKS`) with address-hash-based bank routing, allowing a same-cycle write+read to different banks. AW/ARFIFO widened by 1 bit (`err`), WFIFO widened by `PARA_DATA_WD/8` bits (`wstrb`), SRAM interface ports became `[PARA_NUM_BANKS-1:0]`-wide arrays (bit-identical to the prior single-SRAM interface at the default `PARA_NUM_BANKS=1`). Full ~50-test regression suite passes at the default `PARA_NUM_BANKS=1`; the `PARA_NUM_BANKS>1` bank-hash path is implemented but not yet covered by any test (see SRAM Banking section) |
| 1.4 | 2026-09-24 | Bug fix: `m_vlsi_axfsm` WRAP burst addressing now computes the true AXI4 wrap-boundary window (`addr_calc` wraps to `reg_wrap_lower` when the next step would land on the window's upper boundary) instead of behaving identically to INCR (a WRAP burst previously ran past its window instead of wrapping, e.g. a 4-beat/32-bit WRAP at `0x88` wrote `0x88,0x8C,0x90,0x94` instead of `0x88,0x8C,0x80,0x84`, silently corrupting adjacent memory). `sim/vcs/env/axi_svt_basic_env.sv`'s testbench reference model (`next_addr()`) had the identical bug — masked because every existing WRAP test either checked beat data against write order rather than absolute address, or used the same buggy model for both the write and the read-back check — and was fixed the same way; a new regression test (`wrap_window_spec_check_axi_sram_test`) directly verifies the spec-correct wrap addresses and that the previously-overwritten addresses are left untouched. **Confirmed**: full 51-test `run_all_1`-`run_all_5` suite passes with this fix, including the new test (2026-09-26) |
| 1.5 | 2026-09-26 | Bug fix: `m_vlsi_sram_misc` now suppresses `o_sram_we` when a write beat's latched `err` bit is set — a SLVERR write previously still wrote the SRAM with the misaligned/oversized request's data; it now still pops AWFIFO/WFIFO and posts BRESP=SLVERR normally but performs no memory side effect. Test infra: added directed `PARA_NUM_BANKS>1` coverage (`multibank_concurrency_check_{2,4}banks_axi_sram_test`, `make run_multibank`, each bank count built separately via a new `NUM_BANKS` Makefile var); added a `sim/vcs/Makefile` guard that fails fast with a clear message if `VIP_AMBA_HOME`/`VIP_SVT_HOME`/`VIP_COMMON_HOME` are exported but empty (previously a silent, confusing build break); documented why `reset_mid_burst_axi_sram_test` stays out of the default regression groups (VIP master stops issuing after a reset lands mid-write). Documentation: recorded the pre-existing "read throughput capped at 0.5 beat/cycle" characteristic of the single-read-in-flight design (Constraints and Limitations) — not a behavior change. **Confirmed**: full 51-test `run_all_1`-`run_all_5` suite passes with this fix (2026-09-26), including the extended `misaligned_addr_slverr_axi_sram_test` (now also checks the SRAM write was suppressed) and the new `multibank_concurrency_check_{2,4}banks_axi_sram_test` (`make run_multibank`) |
| 1.6 | 2026-09-26 | Refactor: split the monolithic `m_vlsi_sram_misc` body into three sub-modules for maintainability — `m_vlsi_axi_fifopack` (FIFO packing/unpacking), `m_vlsi_bank_arb` (request gen, bank-hash, grant/issue, FIFO push/pop control), `m_vlsi_sram_fanout` (per-bank SRAM fan-out + read pipeline register). `m_vlsi_sram_misc` itself is now a thin structural wrapper instantiating those three with an unchanged external port list, so `m_vlsi_axi4_sram.sv`'s instantiation needed no edit. All expressions were moved verbatim (no rewrites), keeping the `PARA_NUM_BANKS<=1` grant-logic branch exactly as originally written per the risk noted in `m_vlsi_bank_arb`'s own comments. No behavior/timing change — pure internal restructuring. **Confirmed**: full 51-test `run_all` suite passes (2026-09-26), and both `run_multibank` configs (`PARA_NUM_BANKS=2`, `PARA_NUM_BANKS=4`) pass, confirming the split's inter-module wiring is correct in both the single-bank and multi-bank generate branches |
| 1.7 | 2026-12-24 | Behaviour change: unaligned INCR/FIXED bursts are accepted (AXI4); `SLVERR` now covers oversized AxSIZE, reserved AxBURST `2'b11` (it was written as WRAP with `OKAY`) and a misaligned WRAP start. A `PARA_NUM_BANKS` that is not a power of 2 is an elaboration error (it dropped accesses silently). `misaligned_addr_slverr_axi_sram_test` now uses a WRAP burst; it was not re-run (no VCS/VIP available) |

---

## Contact

For questions or support, please contact the IP provider.
