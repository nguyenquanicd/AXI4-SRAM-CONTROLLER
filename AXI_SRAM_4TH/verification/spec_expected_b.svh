localparam logic [7:0] EXP_UE_READ_MUST_L1 = 8'h01;
localparam logic [7:0] EXP_UE_READ_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_UE_READ_MAY_L1  = 8'h00;
localparam logic [7:0] EXP_UE_READ_MUST_L2 = 8'h01;
localparam logic [7:0] EXP_UE_READ_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_UE_READ_MAY_L2  = 8'h00;

localparam logic [7:0] EXP_UE_RMW_MUST_L1 = 8'h01;
localparam logic [7:0] EXP_UE_RMW_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_UE_RMW_MAY_L1  = 8'h00;
localparam logic [7:0] EXP_UE_RMW_MUST_L2 = 8'h01;
localparam logic [7:0] EXP_UE_RMW_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_UE_RMW_MAY_L2  = 8'h00;

localparam logic [7:0] EXP_FIFO_ENTRY_MUST_L1 = 8'h02;
localparam logic [7:0] EXP_FIFO_ENTRY_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_FIFO_ENTRY_MAY_L1  = 8'h24;
localparam logic [7:0] EXP_FIFO_ENTRY_MUST_L2 = 8'h02;
localparam logic [7:0] EXP_FIFO_ENTRY_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_FIFO_ENTRY_MAY_L2  = 8'h24;

localparam logic [7:0] EXP_FIFO_POINTER_MUST_L1 = 8'h02;
localparam logic [7:0] EXP_FIFO_POINTER_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_FIFO_POINTER_MAY_L1  = 8'h3C;
localparam logic [7:0] EXP_FIFO_POINTER_MUST_L2 = 8'h00;
localparam logic [7:0] EXP_FIFO_POINTER_ANY_L2  = 8'h42;
localparam logic [7:0] EXP_FIFO_POINTER_MAY_L2  = 8'h3C;

localparam logic [7:0] EXP_FIFO_FLAG_MUST_L1 = 8'h02;
localparam logic [7:0] EXP_FIFO_FLAG_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_FIFO_FLAG_MAY_L1  = 8'h3C;
localparam logic [7:0] EXP_FIFO_FLAG_MUST_L2 = 8'h00;
localparam logic [7:0] EXP_FIFO_FLAG_ANY_L2  = 8'h42;
localparam logic [7:0] EXP_FIFO_FLAG_MAY_L2  = 8'h3C;

localparam logic [7:0] EXP_FIFO_PTR_SHADOW_MUST_L1 = 8'h00;
localparam logic [7:0] EXP_FIFO_PTR_SHADOW_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_FIFO_PTR_SHADOW_MAY_L1  = 8'h00;
localparam logic [7:0] EXP_FIFO_PTR_SHADOW_MUST_L2 = 8'h00;
localparam logic [7:0] EXP_FIFO_PTR_SHADOW_ANY_L2  = 8'h42;
localparam logic [7:0] EXP_FIFO_PTR_SHADOW_MAY_L2  = 8'h00;

localparam logic [7:0] EXP_HEAD_STATE_MUST_L1 = 8'h04;
localparam logic [7:0] EXP_HEAD_STATE_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_HEAD_STATE_MAY_L1  = 8'h28;
localparam logic [7:0] EXP_HEAD_STATE_MUST_L2 = 8'h44;
localparam logic [7:0] EXP_HEAD_STATE_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_HEAD_STATE_MAY_L2  = 8'h28;

localparam logic [7:0] EXP_HEAD_VALID_MUST_L1 = 8'h00;
localparam logic [7:0] EXP_HEAD_VALID_ANY_L1  = 8'h0C;
localparam logic [7:0] EXP_HEAD_VALID_MAY_L1  = 8'h22;
localparam logic [7:0] EXP_HEAD_VALID_MUST_L2 = 8'h40;
localparam logic [7:0] EXP_HEAD_VALID_ANY_L2  = 8'h0C;
localparam logic [7:0] EXP_HEAD_VALID_MAY_L2  = 8'h22;

localparam logic [7:0] EXP_HEAD_VALID_COPY_MUST_L1 = 8'h00;
localparam logic [7:0] EXP_HEAD_VALID_COPY_ANY_L1  = 8'h0C;
localparam logic [7:0] EXP_HEAD_VALID_COPY_MAY_L1  = 8'h00;
localparam logic [7:0] EXP_HEAD_VALID_COPY_MUST_L2 = 8'h00;
localparam logic [7:0] EXP_HEAD_VALID_COPY_ANY_L2  = 8'h0C;
localparam logic [7:0] EXP_HEAD_VALID_COPY_MAY_L2  = 8'h00;

localparam logic [7:0] EXP_UE_ACCUM_MUST_L1 = 8'h08;
localparam logic [7:0] EXP_UE_ACCUM_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_UE_ACCUM_MAY_L1  = 8'h00;
localparam logic [7:0] EXP_UE_ACCUM_MUST_L2 = 8'h08;
localparam logic [7:0] EXP_UE_ACCUM_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_UE_ACCUM_MAY_L2  = 8'h40;

localparam logic [7:0] EXP_UE_ACCUM_COPY_MUST_L1 = 8'h08;
localparam logic [7:0] EXP_UE_ACCUM_COPY_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_UE_ACCUM_COPY_MAY_L1  = 8'h00;
localparam logic [7:0] EXP_UE_ACCUM_COPY_MUST_L2 = 8'h08;
localparam logic [7:0] EXP_UE_ACCUM_COPY_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_UE_ACCUM_COPY_MAY_L2  = 8'h00;

localparam logic [7:0] EXP_RMW_PHASE_MUST_L1 = 8'h08;
localparam logic [7:0] EXP_RMW_PHASE_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_RMW_PHASE_MAY_L1  = 8'h33;
localparam logic [7:0] EXP_RMW_PHASE_MUST_L2 = 8'h48;
localparam logic [7:0] EXP_RMW_PHASE_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_RMW_PHASE_MAY_L2  = 8'h33;

localparam logic [7:0] EXP_RMW_PHASE_COPY_MUST_L1 = 8'h08;
localparam logic [7:0] EXP_RMW_PHASE_COPY_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_RMW_PHASE_COPY_MAY_L1  = 8'h00;
localparam logic [7:0] EXP_RMW_PHASE_COPY_MUST_L2 = 8'h08;
localparam logic [7:0] EXP_RMW_PHASE_COPY_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_RMW_PHASE_COPY_MAY_L2  = 8'h00;

localparam logic [7:0] EXP_RET_TAG_MUST_L1 = 8'h08;
localparam logic [7:0] EXP_RET_TAG_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_RET_TAG_MAY_L1  = 8'h02;
localparam logic [7:0] EXP_RET_TAG_MUST_L2 = 8'h08;
localparam logic [7:0] EXP_RET_TAG_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_RET_TAG_MAY_L2  = 8'h42;

localparam logic [7:0] EXP_RET_BANK_MUST_L1 = 8'h08;
localparam logic [7:0] EXP_RET_BANK_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_RET_BANK_MAY_L1  = 8'h03;
localparam logic [7:0] EXP_RET_BANK_MUST_L2 = 8'h08;
localparam logic [7:0] EXP_RET_BANK_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_RET_BANK_MAY_L2  = 8'h43;

localparam logic [7:0] EXP_MERGE_REG_MUST_L1 = 8'h08;
localparam logic [7:0] EXP_MERGE_REG_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_MERGE_REG_MAY_L1  = 8'h00;
localparam logic [7:0] EXP_MERGE_REG_MUST_L2 = 8'h08;
localparam logic [7:0] EXP_MERGE_REG_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_MERGE_REG_MAY_L2  = 8'h00;

localparam logic [7:0] EXP_MERGE_COPY_MUST_L1 = 8'h08;
localparam logic [7:0] EXP_MERGE_COPY_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_MERGE_COPY_MAY_L1  = 8'h00;
localparam logic [7:0] EXP_MERGE_COPY_MUST_L2 = 8'h08;
localparam logic [7:0] EXP_MERGE_COPY_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_MERGE_COPY_MAY_L2  = 8'h00;

localparam logic [7:0] EXP_CREDIT_MUST_L1 = 8'h10;
localparam logic [7:0] EXP_CREDIT_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_CREDIT_MAY_L1  = 8'h22;
localparam logic [7:0] EXP_CREDIT_MUST_L2 = 8'h10;
localparam logic [7:0] EXP_CREDIT_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_CREDIT_MAY_L2  = 8'h62;

localparam logic [7:0] EXP_CREDIT_SHADOW_MUST_L1 = 8'h00;
localparam logic [7:0] EXP_CREDIT_SHADOW_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_CREDIT_SHADOW_MAY_L1  = 8'h00;
localparam logic [7:0] EXP_CREDIT_SHADOW_MUST_L2 = 8'h00;
localparam logic [7:0] EXP_CREDIT_SHADOW_ANY_L2  = 8'h50;
localparam logic [7:0] EXP_CREDIT_SHADOW_MAY_L2  = 8'h00;

localparam logic [7:0] EXP_SHADOW_HEAD_MUST_L1 = 8'h00;
localparam logic [7:0] EXP_SHADOW_HEAD_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_SHADOW_HEAD_MAY_L1  = 8'h00;
localparam logic [7:0] EXP_SHADOW_HEAD_MUST_L2 = 8'h40;
localparam logic [7:0] EXP_SHADOW_HEAD_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_SHADOW_HEAD_MAY_L2  = 8'h0C;

localparam logic [7:0] EXP_SHADOW_CTRL_MUST_L1 = 8'h00;
localparam logic [7:0] EXP_SHADOW_CTRL_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_SHADOW_CTRL_MAY_L1  = 8'h00;
localparam logic [7:0] EXP_SHADOW_CTRL_MUST_L2 = 8'h40;
localparam logic [7:0] EXP_SHADOW_CTRL_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_SHADOW_CTRL_MAY_L2  = 8'h18;

localparam logic [7:0] EXP_ECC_ENC_COPY_MUST_L1 = 8'h00;
localparam logic [7:0] EXP_ECC_ENC_COPY_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_ECC_ENC_COPY_MAY_L1  = 8'h00;
localparam logic [7:0] EXP_ECC_ENC_COPY_MUST_L2 = 8'h80;
localparam logic [7:0] EXP_ECC_ENC_COPY_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_ECC_ENC_COPY_MAY_L2  = 8'h01;

localparam logic [7:0] EXP_ECC_DEC_COPY_MUST_L1 = 8'h00;
localparam logic [7:0] EXP_ECC_DEC_COPY_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_ECC_DEC_COPY_MAY_L1  = 8'h00;
localparam logic [7:0] EXP_ECC_DEC_COPY_MUST_L2 = 8'h80;
localparam logic [7:0] EXP_ECC_DEC_COPY_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_ECC_DEC_COPY_MAY_L2  = 8'h01;

localparam logic [7:0] EXP_WATCHDOG_MUST_L1 = 8'h20;
localparam logic [7:0] EXP_WATCHDOG_ANY_L1  = 8'h00;
localparam logic [7:0] EXP_WATCHDOG_MAY_L1  = 8'h00;
localparam logic [7:0] EXP_WATCHDOG_MUST_L2 = 8'h20;
localparam logic [7:0] EXP_WATCHDOG_ANY_L2  = 8'h00;
localparam logic [7:0] EXP_WATCHDOG_MAY_L2  = 8'h40;

localparam int EXP_FLT_MAX_LAG       = 1;
localparam int EXP_UE_PULSE_CYCLES   = 1;
localparam int EXP_CE_SETS_FLT       = 0;
localparam int EXP_WD_QUIET_MARGIN   = 2;
localparam int EXP_WD_FIRE_MARGIN    = 4;
localparam int EXP_CB_G8             = 6;
localparam int EXP_CB_G16            = 6;
localparam int EXP_CB_G32            = 7;
localparam int EXP_CB_G64            = 8;
localparam int EXP_WSTRB0_CHANGES_MEM     = 0;
localparam int EXP_UE_PARTIAL_WRITES_WORD = 0;
localparam int EXP_SBE_PARTIAL_SCRUBS     = 1;
localparam int EXP_ADDR_DIFF1_MUST_UE      = 1;
localparam int EXP_ADDR_DIFF2_MUST_NONZERO = 1;
localparam int EXP_ADDR_DIFF3_GUARANTEED   = 0;

localparam logic [7:0] EXP_SRC_AT_L0       = 8'h00;
localparam logic [7:0] EXP_SRC_AFTER_RESET = 8'h00;

localparam logic [1:0] EXP_WSTRB0_BRESP     = 2'b00;
localparam logic [1:0] EXP_UE_PARTIAL_BRESP = 2'b10;
localparam logic [1:0] EXP_NEXT_BURST_BRESP = 2'b00;
