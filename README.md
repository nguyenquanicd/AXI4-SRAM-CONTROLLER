# AXI4 SRAM Controller Specification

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
| **Data Width** | Configurable (`DATA_WD` bits) |
| **Address Width** | Configurable (`ADDR_WD` bits) |
| **Buffering** | FIFO-based for all AXI channels |
| **Byte Strobe** | **Not supported** — all transfers are full-width |

---

## Interface Signals

### AXI Write Address Channel (AW)
| Signal | Direction | Description |
|--------|-----------|-------------|
| `AWADDR` | Input | Write address |
| `AWVALID` | Input | Address valid |
| `AWREADY` | Output | Address ready |
| `AWBURST` | Input | Burst type (00=FIXED, 01=INCR, 10=WRAP) |
| `AWLEN` | Input | Burst length (number of beats - 1) |
| `AWSIZE` | Input | **Fixed**: `(DATA_WD/8) - 1` (full data width) |

### AXI Write Data Channel (W)
| Signal | Direction | Description |
|--------|-----------|-------------|
| `WDATA` | Input | Write data |
| `WVALID` | Input | Write data valid |
| `WREADY` | Output | Write data ready |
| `WLAST` | Input | Last write data beat |
| `WSTRB` | Input | **Not supported** (tied to all 1s internally) |

### AXI Write Response Channel (B)
| Signal | Direction | Description |
|--------|-----------|-------------|
| `BRESP` | Output | Write response (00=OKAY) |
| `BVALID` | Output | Write response valid |
| `BREADY` | Input | Write response ready |

### AXI Read Address Channel (AR)
| Signal | Direction | Description |
|--------|-----------|-------------|
| `ARADDR` | Input | Read address |
| `ARVALID` | Input | Address valid |
| `ARREADY` | Output | Address ready |
| `ARBURST` | Input | Burst type |
| `ARLEN` | Input | Burst length |
| `ARSIZE` | Input | **Fixed**: `(DATA_WD/8) - 1` (full data width) |

### AXI Read Data Channel (R)
| Signal | Direction | Description |
|--------|-----------|-------------|
| `RDATA` | Output | Read data |
| `RRESP` | Output | Read response (00=OKAY) |
| `RVALID` | Output | Read data valid |
| `RREADY` | Input | Read data ready |

### SRAM Interface
| Signal | Direction | Description |
|--------|-----------|-------------|
| `sram_addr` | Output | SRAM address |
| `sram_wdata` | Output | SRAM write data |
| `sram_rdata` | Input | SRAM read data |
| `sram_we` | Output | SRAM write enable |
| `sram_oe` | Output | SRAM output enable |

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                           AXI4 SRAM Controller                               │
│                                                                             │
│   AW Channel          Write Path              SRAM              Read Path   │
│  ┌─────────┐        ┌─────────────┐         ┌──────┐         ┌─────────────┐│
│  │ AWADDR  │───────▶│   AXFSM     │────────▶│      │────────▶│   AXFSM     ││
│  │ AWVALID │        │             │         │      │         │             ││
│  │ AWREADY │◀───────│             │         │      │         │             ││
│  │ AWBURST │        │   AWFIFO    │         │      │         │   ARFIFO    ││
│  │ AWLEN   │───────▶│   WFIFO     │─┬──────▶│ SRAM │◀────────│             ││
│  ─────────┘        └───────────── │       │      │         └─────────────┘│
│                                     │       │      │                        │
│   W Channel                         │       │      │         R Channel      │
│  ┌─────────┐        ─────────────┐ │       │      │        ┌─────────────┐ │
│  │ WDATA   │───────▶│   WFIFO     │─┘       │      │◀───────│   RFIFO     │ │
│  │ WVALID  │        │             │         │      │        │             │ │
│  │ WREADY  │◀───────│             │         │      │        │             │ │
│  │ WLAST   │───────▶│             │         │      │        │   RDATA     │ │
│  └─────────┘        └─────────────┘         │      │        │   RRESP     │ │
│                                             │      │        │   RVALID    │ │
│   B Channel                          Arbiter│      │        │   RREADY    │ │
│  ┌─────────┐        ┌─────────────┐         │      │        └─────────────┘ │
│  │ BRESP   │◀───────│   BFIFO     │◀────────│      │                        │
│  │ BVALID  │◀───────│             │         │      │                        │
│  │ BREADY  │───────▶│             │         │      │                        │
│  └─────────┘        └─────────────┘         └──────┘                        │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Design Description

### 1. AXFSM (AXI Finite State Machine)

The controller uses two independent AXFSM blocks for write and read address channels:

- **Write AXFSM**: Processes AW channel requests, generates internal addresses for bursts
- **Read AXFSM**: Processes AR channel requests, generates internal addresses for bursts

**States:**
| State | Description |
|-------|-------------|
| `S_IDLE` | Waiting for AXVALID & AXREADY handshake |
| `S_WADDR` | Processing write/read address, calculating next address |

**Address Calculation:**
- The AXFSM calculates subsequent addresses based on `AXLEN` and `AXBURST` type
- Supports INCR (increment), WRAP (wrap-around), and FIXED burst patterns
- Address increment is based on `AXSIZE` (fixed to full data width)

### 2. FIFO Buffers

| FIFO | Purpose |
|------|---------|
| **AWFIFO** | Buffers write address commands |
| **WFIFO** | Buffers write data |
| **ARFIFO** | Buffers read address commands |
| **RFIFO** | Buffers read data responses |
| **BFIFO** | Buffers write response (BRESP) |

**Benefits:**
- Decouples AXI handshake from SRAM timing
- Allows back-to-back transfers without stalling
- Provides `READY` generation based on FIFO occupancy

### 3. Arbiter

The arbiter manages SRAM access between read and write paths:
- Prioritizes one channel when both request simultaneously
- Ensures atomic access to SRAM
- Generates address and write-enable multiplexing

### 4. SRAM Interface

- Single-cycle or multi-cycle SRAM access supported
- Output enable (`oe`) controlled by read operations
- Write enable (`we`) controlled by write operations

---

## Fixed Parameters

### AXSIZE

The `AWSIZE` and `ARSIZE` signals are **fixed** at:

```
AXSIZE = (DATA_WD / 8) - 1
```

This means:
| DATA_WD (bits) | AXSIZE Value | Transfer Size |
|----------------|--------------|---------------|
| 32 | 3 (0b011) | 4 bytes |
| 64 | 7 (0b111) | 8 bytes |
| 128 | 15 (0b1111) | 16 bytes |
| 256 | 31 (0b11111) | 32 bytes |

**Implication:** All transfers must be full data-width. Partial transfers (sub-word) are not supported.

### WSTRB (Write Strobe)

The `WSTRB` signal is **not supported**. All write transfers are **full-width writes**.

- Internal handling: `WSTRB` is treated as all 1s (all bytes enabled)
- Customers must ensure write data is aligned and complete
- No byte-level masking is performed on writes

---

## Operational Behavior

### Write Transaction

1. Master asserts `AWVALID` with address, `AWLEN`, `AWBURST`
2. Controller asserts `AWREADY` if AWFIFO has space
3. Master asserts `WVALID` with write data
4. Controller asserts `WREADY` if WFIFO has space
5. Data is written to SRAM via arbiter
6. Controller asserts `BVALID` with OKAY response
7. Master asserts `BREADY` to complete transaction

### Read Transaction

1. Master asserts `ARVALID` with address, `ARLEN`, `ARBURST`
2. Controller asserts `ARREADY` if ARFIFO has space
3. Controller reads data from SRAM
4. Controller asserts `RVALID` with read data
5. Master asserts `RREADY` to accept data
6. Steps 4-5 repeat for each beat in the burst

---

## Constraints and Limitations

| Constraint | Description |
|------------|-------------|
| **No partial writes** | `WSTRB` not supported; all writes are full-width |
| **Fixed transfer size** | `AXSIZE` fixed to `(DATA_WD/8) - 1` |
| **Alignment** | Addresses must be aligned to `DATA_WD` boundary |
| **No register slice** | Direct FIFO coupling; timing depends on SRAM |
| **No exclusive access** | Exclusive monitor not implemented |
| **No locking** | Locked transfers not supported |

---

## Configuration Parameters

| Parameter | Type | Description |
|-----------|------|-------------|
| `DATA_WD` | Integer | Data width in bits (32, 64, 128, 256, ...) |
| `ADDR_WD` | Integer | Address width in bits |
| `AW_DEPTH` | Integer | AWFIFO depth (power of 2) |
| `W_DEPTH` | Integer | WFIFO depth (power of 2) |
| `AR_DEPTH` | Integer | ARFIFO depth (power of 2) |
| `R_DEPTH` | Integer | RFIFO depth (power of 2) |
| `B_DEPTH` | Integer | BFIFO depth (power of 2) |

---

## Compliance

| AXI Feature | Supported |
|-------------|-----------|
| Burst transfers | ✅ |
| Single transfers | ✅ |
| INCR burst | ✅ |
| WRAP burst | ✅ |
| FIXED burst | ✅ |
| Narrow transfers | ❌ |
| Byte strobes |  |
| Exclusive access | ❌ |
| Locked transfers | ❌ |

---

## Revision History

| Version | Date | Description |
|---------|------|-------------|
| 1.0 | 2026-04-02 | Initial specification |

---

## Contact

For questions or support, please contact the IP provider.
