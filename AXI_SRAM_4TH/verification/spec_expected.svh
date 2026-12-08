// Expected values derived only from spec_extract.md (AXI4 to SRAM bridge behaviour specification).
// o_safe_src bits (spec 6.3): 0=01 UE, 1=02 FIFO, 2=04 head, 3=08 RMW/accum/return, 4=10 credit,
//                             5=20 watchdog, 6=40 lockstep (L2), 7=80 ECC copy (L2).

// ---- A. Alarm source expectations -------------------------------------------------------------

// UE_READ
localparam logic [7:0] EXP_UE_READ_MUST_L1 = 8'h01; // 6.3 bit0, 5 Read: uncorrectable word
localparam logic [7:0] EXP_UE_READ_ANY_L1  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_UE_READ_MAY_L1  = 8'h00; // 6.3: no other mechanism applies
localparam logic [7:0] EXP_UE_READ_MUST_L2 = 8'h01; // 6.3 bit0, 6.1 level 2 includes level 1
localparam logic [7:0] EXP_UE_READ_ANY_L2  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_UE_READ_MAY_L2  = 8'h00; // 6.1: stored error is common to both decoders

// UE_RMW
localparam logic [7:0] EXP_UE_RMW_MUST_L1 = 8'h01; // 4 last rule, 6.3 bit0
localparam logic [7:0] EXP_UE_RMW_ANY_L1  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_UE_RMW_MAY_L1  = 8'h00; // 6.3: no other mechanism applies
localparam logic [7:0] EXP_UE_RMW_MUST_L2 = 8'h01; // 4 last rule, 6.3 bit0
localparam logic [7:0] EXP_UE_RMW_ANY_L2  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_UE_RMW_MAY_L2  = 8'h00; // 6.1: stored error is common to both decoders

// FIFO_ENTRY
localparam logic [7:0] EXP_FIFO_ENTRY_MUST_L1 = 8'h02; // 6.1 parity per entry, 6.3 bit1
localparam logic [7:0] EXP_FIFO_ENTRY_ANY_L1  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_FIFO_ENTRY_MAY_L1  = 8'h24; // UNSPECIFIED knock-on: head parity, watchdog
localparam logic [7:0] EXP_FIFO_ENTRY_MUST_L2 = 8'h02; // 6.1 per-byte parity, 6.3 bit1
localparam logic [7:0] EXP_FIFO_ENTRY_ANY_L2  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_FIFO_ENTRY_MAY_L2  = 8'h24; // UNSPECIFIED knock-on: head parity, watchdog

// FIFO_POINTER
localparam logic [7:0] EXP_FIFO_POINTER_MUST_L1 = 8'h02; // 6.1 pointer parity, 6.3 bit1
localparam logic [7:0] EXP_FIFO_POINTER_ANY_L1  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_FIFO_POINTER_MAY_L1  = 8'h34; // UNSPECIFIED knock-on: head, credit, watchdog
localparam logic [7:0] EXP_FIFO_POINTER_MUST_L2 = 8'h00; // 6.1 pointer check replaced by shadows
localparam logic [7:0] EXP_FIFO_POINTER_ANY_L2  = 8'h42; // UNSPECIFIED whether shadows report on bit1 or bit6
localparam logic [7:0] EXP_FIFO_POINTER_MAY_L2  = 8'h34; // UNSPECIFIED knock-on: head, credit, watchdog

// FIFO_FLAG
localparam logic [7:0] EXP_FIFO_FLAG_MUST_L1 = 8'h02; // 6.1 flag-versus-pointer check, 6.3 bit1
localparam logic [7:0] EXP_FIFO_FLAG_ANY_L1  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_FIFO_FLAG_MAY_L1  = 8'h34; // UNSPECIFIED knock-on: head, credit, watchdog
localparam logic [7:0] EXP_FIFO_FLAG_MUST_L2 = 8'h00; // 6.1 shadow pointers and flags
localparam logic [7:0] EXP_FIFO_FLAG_ANY_L2  = 8'h42; // UNSPECIFIED whether shadows report on bit1 or bit6
localparam logic [7:0] EXP_FIFO_FLAG_MAY_L2  = 8'h34; // UNSPECIFIED knock-on: head, credit, watchdog

// FIFO_PTR_SHADOW
localparam logic [7:0] EXP_FIFO_PTR_SHADOW_MUST_L1 = 8'h00; // 6.1: no pointer shadow at level 1
localparam logic [7:0] EXP_FIFO_PTR_SHADOW_ANY_L1  = 8'h00; // 6.1: no pointer shadow at level 1
localparam logic [7:0] EXP_FIFO_PTR_SHADOW_MAY_L1  = 8'h00; // 6.1: no pointer shadow at level 1
localparam logic [7:0] EXP_FIFO_PTR_SHADOW_MUST_L2 = 8'h00; // 6.1 shadow FIFO pointers, bit not named
localparam logic [7:0] EXP_FIFO_PTR_SHADOW_ANY_L2  = 8'h42; // UNSPECIFIED whether bit1 or bit6
localparam logic [7:0] EXP_FIFO_PTR_SHADOW_MAY_L2  = 8'h00; // 6.1: shadow is a checker only

// HEAD_STATE
localparam logic [7:0] EXP_HEAD_STATE_MUST_L1 = 8'h04; // 6.1 head-state parity, 6.3 bit2
localparam logic [7:0] EXP_HEAD_STATE_ANY_L1  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_HEAD_STATE_MAY_L1  = 8'h28; // UNSPECIFIED knock-on: return tag, watchdog
localparam logic [7:0] EXP_HEAD_STATE_MUST_L2 = 8'h44; // 6.1 parity plus registered head comparators
localparam logic [7:0] EXP_HEAD_STATE_ANY_L2  = 8'h00; // 6.3: bits are specified
localparam logic [7:0] EXP_HEAD_STATE_MAY_L2  = 8'h28; // UNSPECIFIED knock-on: return tag, watchdog

// HEAD_VALID
localparam logic [7:0] EXP_HEAD_VALID_MUST_L1 = 8'h00; // 6.1 compared with copy, 6.3 names no bit
localparam logic [7:0] EXP_HEAD_VALID_ANY_L1  = 8'h0C; // UNSPECIFIED bit: head (2) or state-copy (3)
localparam logic [7:0] EXP_HEAD_VALID_MAY_L1  = 8'h32; // UNSPECIFIED knock-on: FIFO, credit, watchdog
localparam logic [7:0] EXP_HEAD_VALID_MUST_L2 = 8'h00; // 6.1 level 2 includes level 1, 6.3 names no bit
localparam logic [7:0] EXP_HEAD_VALID_ANY_L2  = 8'h0C; // UNSPECIFIED bit: head (2) or state-copy (3)
localparam logic [7:0] EXP_HEAD_VALID_MAY_L2  = 8'h72; // 6.1 lockstep, plus UNSPECIFIED knock-on

// HEAD_VALID_COPY
localparam logic [7:0] EXP_HEAD_VALID_COPY_MUST_L1 = 8'h00; // 6.1 compared with original, 6.3 names no bit
localparam logic [7:0] EXP_HEAD_VALID_COPY_ANY_L1  = 8'h0C; // UNSPECIFIED bit: head (2) or state-copy (3)
localparam logic [7:0] EXP_HEAD_VALID_COPY_MAY_L1  = 8'h00; // 6.1: copy is a checker only
localparam logic [7:0] EXP_HEAD_VALID_COPY_MUST_L2 = 8'h00; // 6.1 level 2 includes level 1, 6.3 names no bit
localparam logic [7:0] EXP_HEAD_VALID_COPY_ANY_L2  = 8'h0C; // UNSPECIFIED bit: head (2) or state-copy (3)
localparam logic [7:0] EXP_HEAD_VALID_COPY_MAY_L2  = 8'h40; // UNSPECIFIED whether lockstep sees it

// UE_ACCUM
localparam logic [7:0] EXP_UE_ACCUM_MUST_L1 = 8'h08; // 6.1 inverted copy, 6.3 bit3
localparam logic [7:0] EXP_UE_ACCUM_ANY_L1  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_UE_ACCUM_MAY_L1  = 8'h00; // 6.3: no other mechanism applies
localparam logic [7:0] EXP_UE_ACCUM_MUST_L2 = 8'h08; // 6.1 level 2 includes level 1, 6.3 bit3
localparam logic [7:0] EXP_UE_ACCUM_ANY_L2  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_UE_ACCUM_MAY_L2  = 8'h40; // 6.1 lockstep of RMW control may also see it

// UE_ACCUM_COPY
localparam logic [7:0] EXP_UE_ACCUM_COPY_MUST_L1 = 8'h08; // 6.1 inverted copy, 6.3 bit3
localparam logic [7:0] EXP_UE_ACCUM_COPY_ANY_L1  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_UE_ACCUM_COPY_MAY_L1  = 8'h00; // 6.1: copy is a checker only
localparam logic [7:0] EXP_UE_ACCUM_COPY_MUST_L2 = 8'h08; // 6.1 level 2 includes level 1, 6.3 bit3
localparam logic [7:0] EXP_UE_ACCUM_COPY_ANY_L2  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_UE_ACCUM_COPY_MAY_L2  = 8'h40; // UNSPECIFIED whether lockstep sees it

// RMW_PHASE
localparam logic [7:0] EXP_RMW_PHASE_MUST_L1 = 8'h08; // 6.1 phase state check, 6.3 bit3
localparam logic [7:0] EXP_RMW_PHASE_ANY_L1  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_RMW_PHASE_MAY_L1  = 8'h31; // UNSPECIFIED knock-on: UE, credit, watchdog
localparam logic [7:0] EXP_RMW_PHASE_MUST_L2 = 8'h08; // 6.1 level 2 includes level 1, 6.3 bit3
localparam logic [7:0] EXP_RMW_PHASE_ANY_L2  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_RMW_PHASE_MAY_L2  = 8'h71; // 6.1 lockstep, plus UNSPECIFIED knock-on

// RMW_PHASE_COPY
localparam logic [7:0] EXP_RMW_PHASE_COPY_MUST_L1 = 8'h08; // 6.1 inverted phase flags, 6.3 bit3
localparam logic [7:0] EXP_RMW_PHASE_COPY_ANY_L1  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_RMW_PHASE_COPY_MAY_L1  = 8'h00; // 6.1: copy is a checker only
localparam logic [7:0] EXP_RMW_PHASE_COPY_MUST_L2 = 8'h08; // 6.1 level 2 includes level 1, 6.3 bit3
localparam logic [7:0] EXP_RMW_PHASE_COPY_ANY_L2  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_RMW_PHASE_COPY_MAY_L2  = 8'h40; // UNSPECIFIED whether lockstep sees it

// RET_TAG
localparam logic [7:0] EXP_RET_TAG_MUST_L1 = 8'h08; // 6.1 issue-to-use state check, 6.3 bit3
localparam logic [7:0] EXP_RET_TAG_ANY_L1  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_RET_TAG_MAY_L1  = 8'h00; // 6.3: no other mechanism applies
localparam logic [7:0] EXP_RET_TAG_MUST_L2 = 8'h08; // 6.1 level 2 includes level 1, 6.3 bit3
localparam logic [7:0] EXP_RET_TAG_ANY_L2  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_RET_TAG_MAY_L2  = 8'h40; // UNSPECIFIED whether lockstep sees it

// RET_BANK
localparam logic [7:0] EXP_RET_BANK_MUST_L1 = 8'h08; // 6.1 return bank check, 6.3 bit3
localparam logic [7:0] EXP_RET_BANK_ANY_L1  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_RET_BANK_MAY_L1  = 8'h01; // UNSPECIFIED knock-on: wrong bank data may be UE
localparam logic [7:0] EXP_RET_BANK_MUST_L2 = 8'h08; // 6.1 level 2 includes level 1, 6.3 bit3
localparam logic [7:0] EXP_RET_BANK_ANY_L2  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_RET_BANK_MAY_L2  = 8'h41; // UNSPECIFIED knock-on: UE, lockstep

// MERGE_REG
localparam logic [7:0] EXP_MERGE_REG_MUST_L1 = 8'h08; // 6.1 merged word check, 6.3 bit3
localparam logic [7:0] EXP_MERGE_REG_ANY_L1  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_MERGE_REG_MAY_L1  = 8'h00; // 6.3: no other mechanism applies
localparam logic [7:0] EXP_MERGE_REG_MUST_L2 = 8'h08; // 6.1 level 2 includes level 1, 6.3 bit3
localparam logic [7:0] EXP_MERGE_REG_ANY_L2  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_MERGE_REG_MAY_L2  = 8'hC0; // UNSPECIFIED knock-on: lockstep, encoder compare

// MERGE_COPY
localparam logic [7:0] EXP_MERGE_COPY_MUST_L1 = 8'h00; // 6.1 UNSPECIFIED that a second copy exists
localparam logic [7:0] EXP_MERGE_COPY_ANY_L1  = 8'h08; // 6.3 bit3 merge register check, if a copy exists
localparam logic [7:0] EXP_MERGE_COPY_MAY_L1  = 8'h00; // 6.1: copy is a checker only
localparam logic [7:0] EXP_MERGE_COPY_MUST_L2 = 8'h00; // 6.1 UNSPECIFIED that a second copy exists
localparam logic [7:0] EXP_MERGE_COPY_ANY_L2  = 8'h88; // UNSPECIFIED: merge check (3) or encoder compare (7)
localparam logic [7:0] EXP_MERGE_COPY_MAY_L2  = 8'h40; // UNSPECIFIED whether lockstep sees it

// CREDIT
localparam logic [7:0] EXP_CREDIT_MUST_L1 = 8'h10; // 4 invariant, 6.3 bit4
localparam logic [7:0] EXP_CREDIT_ANY_L1  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_CREDIT_MAY_L1  = 8'h22; // UNSPECIFIED knock-on: FIFO overflow, watchdog
localparam logic [7:0] EXP_CREDIT_MUST_L2 = 8'h10; // 6.1 level 2 includes level 1, 6.3 bit4
localparam logic [7:0] EXP_CREDIT_ANY_L2  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_CREDIT_MAY_L2  = 8'h62; // 6.1 shadow credit, plus UNSPECIFIED knock-on

// CREDIT_SHADOW
localparam logic [7:0] EXP_CREDIT_SHADOW_MUST_L1 = 8'h00; // 6.1: no shadow credit at level 1
localparam logic [7:0] EXP_CREDIT_SHADOW_ANY_L1  = 8'h00; // 6.1: no shadow credit at level 1
localparam logic [7:0] EXP_CREDIT_SHADOW_MAY_L1  = 8'h00; // 6.1: no shadow credit at level 1
localparam logic [7:0] EXP_CREDIT_SHADOW_MUST_L2 = 8'h00; // 6.1 shadow credit counter, bit not named
localparam logic [7:0] EXP_CREDIT_SHADOW_ANY_L2  = 8'h50; // UNSPECIFIED whether bit4 or bit6
localparam logic [7:0] EXP_CREDIT_SHADOW_MAY_L2  = 8'h00; // 6.1: shadow is a checker only

// SHADOW_HEAD
localparam logic [7:0] EXP_SHADOW_HEAD_MUST_L1 = 8'h00; // 6.1: no lockstep at level 1
localparam logic [7:0] EXP_SHADOW_HEAD_ANY_L1  = 8'h00; // 6.1: no lockstep at level 1
localparam logic [7:0] EXP_SHADOW_HEAD_MAY_L1  = 8'h00; // 6.1: no lockstep at level 1
localparam logic [7:0] EXP_SHADOW_HEAD_MUST_L2 = 8'h40; // 6.1 head comparators, 6.3 bit6
localparam logic [7:0] EXP_SHADOW_HEAD_ANY_L2  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_SHADOW_HEAD_MAY_L2  = 8'h0C; // UNSPECIFIED whether shadow has own checks

// SHADOW_CTRL
localparam logic [7:0] EXP_SHADOW_CTRL_MUST_L1 = 8'h00; // 6.1: no lockstep at level 1
localparam logic [7:0] EXP_SHADOW_CTRL_ANY_L1  = 8'h00; // 6.1: no lockstep at level 1
localparam logic [7:0] EXP_SHADOW_CTRL_MAY_L1  = 8'h00; // 6.1: no lockstep at level 1
localparam logic [7:0] EXP_SHADOW_CTRL_MUST_L2 = 8'h40; // 6.1 control output comparators, 6.3 bit6
localparam logic [7:0] EXP_SHADOW_CTRL_ANY_L2  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_SHADOW_CTRL_MAY_L2  = 8'h08; // UNSPECIFIED whether shadow has own checks

// ECC_ENC_COPY
localparam logic [7:0] EXP_ECC_ENC_COPY_MUST_L1 = 8'h00; // 6.1: single encoder at level 1
localparam logic [7:0] EXP_ECC_ENC_COPY_ANY_L1  = 8'h00; // 6.1: single encoder at level 1
localparam logic [7:0] EXP_ECC_ENC_COPY_MAY_L1  = 8'h00; // 6.1: single encoder at level 1
localparam logic [7:0] EXP_ECC_ENC_COPY_MUST_L2 = 8'h80; // 6.1 duplicated encoder, 6.3 bit7
localparam logic [7:0] EXP_ECC_ENC_COPY_ANY_L2  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_ECC_ENC_COPY_MAY_L2  = 8'h01; // 5: a later read of a badly encoded word may be UE

// ECC_DEC_COPY
localparam logic [7:0] EXP_ECC_DEC_COPY_MUST_L1 = 8'h00; // 6.1: single decoder at level 1
localparam logic [7:0] EXP_ECC_DEC_COPY_ANY_L1  = 8'h00; // 6.1: single decoder at level 1
localparam logic [7:0] EXP_ECC_DEC_COPY_MAY_L1  = 8'h00; // 6.1: single decoder at level 1
localparam logic [7:0] EXP_ECC_DEC_COPY_MUST_L2 = 8'h80; // 6.1 duplicated decoder, 6.3 bit7
localparam logic [7:0] EXP_ECC_DEC_COPY_ANY_L2  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_ECC_DEC_COPY_MAY_L2  = 8'h41; // UNSPECIFIED knock-on of forced output: UE, lockstep

// WATCHDOG
localparam logic [7:0] EXP_WATCHDOG_MUST_L1 = 8'h20; // 6.1 arbitration watchdog, 6.3 bit5
localparam logic [7:0] EXP_WATCHDOG_ANY_L1  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_WATCHDOG_MAY_L1  = 8'h00; // 6.3: a pure stall breaks no other check
localparam logic [7:0] EXP_WATCHDOG_MUST_L2 = 8'h20; // 6.1 level 2 includes level 1, 6.3 bit5
localparam logic [7:0] EXP_WATCHDOG_ANY_L2  = 8'h00; // 6.3: bit is specified
localparam logic [7:0] EXP_WATCHDOG_MAY_L2  = 8'h40; // 6.1: a forced stall in one chain trips lockstep

// ---- B. Other values --------------------------------------------------------------------------

localparam int         EXP_FLT_MAX_LAG     = 2;     // 3, 6.1: flt is registered; UNSPECIFIED exact lag
localparam logic [7:0] EXP_SRC_AT_L0       = 8'h00; // 6.1 level 0 has no mechanisms, 6.3 all bits need level 1+
localparam logic [7:0] EXP_SRC_AFTER_RESET = 8'h00; // 3, 6.1: sticky until reset
localparam int         EXP_UE_PULSE_CYCLES = 1;     // 3: one-cycle pulse
localparam int         EXP_CE_SETS_FLT     = 0;     // 3, 6.3: no source bit for a corrected error
localparam int         EXP_WD_QUIET_MARGIN = 8;     // 6.1: UNSPECIFIED counting tolerance
localparam int         EXP_WD_FIRE_MARGIN  = 8;     // 6.1: UNSPECIFIED counting tolerance

localparam int         EXP_CB_G8           = 6;     // 5: Hsiao with 10 address bits, spec range 6-8
localparam int         EXP_CB_G16          = 6;     // 5: Hsiao minimum, 16+10+6 = 32 odd-weight columns
localparam int         EXP_CB_G32          = 7;     // 5: Hsiao minimum for 32 data bits
localparam int         EXP_CB_G64          = 8;     // 5: Hsiao minimum for 64 data bits

localparam logic [1:0] EXP_WSTRB0_BRESP           = 2'b00; // 4: UNSPECIFIED response, OKAY for a clean burst
localparam int         EXP_WSTRB0_CHANGES_MEM     = 0;     // 4: a beat with wstrb = 0 writes nothing
localparam logic [1:0] EXP_UE_PARTIAL_BRESP       = 2'b10; // 4: SLVERR on the single B response
localparam int         EXP_UE_PARTIAL_WRITES_WORD = 0;     // 4: macro keeps its content
localparam logic [1:0] EXP_NEXT_BURST_BRESP       = 2'b00; // 4: error is remembered only until that B response
localparam int         EXP_SBE_PARTIAL_SCRUBS     = 1;     // 4: corrected and written back
localparam int         EXP_ADDR_DIFF1_MUST_UE     = 1;     // 5 Guaranteed: single address bit error is ue
localparam int         EXP_ADDR_DIFF2_MUST_NONZERO = 1;    // 5 Address in ECC: non-zero syndrome
localparam int         EXP_ADDR_DIFF3_GUARANTEED  = 0;     // 5 Address in ECC: larger differences not guaranteed
