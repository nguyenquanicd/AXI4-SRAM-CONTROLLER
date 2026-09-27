`ifndef GUARD_CUST_AXI_SYSTEM_CONFIGURATION_SV
`define GUARD_CUST_AXI_SYSTEM_CONFIGURATION_SV

class cust_svt_axi_system_configuration extends svt_axi_system_configuration;
  localparam int MODE_BASIC         = 0;
  localparam int MODE_BURST_INCR    = 1;
  localparam int MODE_BURST_FIXED   = 2;
  localparam int MODE_BURST_WRAP    = 3;
  localparam int MODE_BACKPRESSURE  = 4;
  localparam int MODE_RW_CONTENTION = 5;
  localparam int MODE_STRESS_RANDOM_MIX       = 6;
  localparam int MODE_LONG_BACKPRESSURE_SOAK  = 7;
  localparam int MODE_ARBITER_FAIRNESS_SOAK   = 8;
  localparam int MODE_RESET_RECOVERY_STRESS   = 9;
  localparam int MODE_BOUNDARY_WRAP_MASK_SWEEP = 10;
  localparam int MODE_ID_REORDER_GUARD        = 11;
  localparam int MODE_AW_W_SKEW_EXTREME       = 12;
  localparam int MODE_SAME_ADDRESS_RW_HAZARD  = 13;
  localparam int MODE_RESET_MID_BURST         = 14;
  localparam int MODE_AR_CHANNEL_BACK_TO_BACK = 15;
  localparam int MODE_FIFO_NEAR_FULL_STRESS   = 16;
  localparam int MODE_ID_WRAPAROUND_STRESS    = 17;
  localparam int MODE_MIXED_BURST_TYPE_RANDOM = 18;
  localparam int MODE_READ_AFTER_WRITE_LATENCY_SWEEP = 19;
  localparam int MODE_ADDRESS_ALIASING_MASK_STRESS   = 20;
  localparam int MODE_LONG_RUN_SEED_REGRESSION  = 21;
  localparam int MODE_AW_W_B_DECOUPLED_EXTREME  = 22;
  localparam int MODE_OUTSTANDING_AR_EXHAUSTION = 23;
  localparam int MODE_CROSS_MASK_BOUNDARY_BURST = 24;
  localparam int MODE_SAME_ID_CONCURRENT_STRESS = 25;
  localparam int MODE_FULL_SRAM_ADDR_SWEEP      = 26;
  localparam int MODE_MID_BURST_WVALID_STALL    = 27;
  localparam int MODE_AR_AW_BACK_TO_BACK_INTERLEAVE = 28;
  localparam int MODE_READ_STALE_DATA_HAZARD    = 29;
  localparam int MODE_BRESP_ERROR_RECOVERY      = 30;
  localparam int MODE_BURST_LEN_MIXED           = 31;
  localparam int MODE_MAX_ID_STRESS              = 32;
  localparam int MODE_DUAL_CHANNEL_SATURATION    = 33;
  localparam int MODE_RAPID_BURST_TYPE_SWITCH    = 34;
  localparam int MODE_ARBITER_STARVATION         = 35;
  localparam int MODE_READ_MODIFY_WRITE_HAZARD   = 36;
  localparam int MODE_ZERO_DELAY_FLOOD           = 37;
  localparam int MODE_ALTERNATING_RW_BURST_LEN   = 38;
  localparam int MODE_ID_REUSE_PENDING           = 39;
  localparam int MODE_MAX_BURST_LEN256            = 40;
  localparam int MODE_BFIFO_OVERFLOW_BACKPRESSURE = 41;
  localparam int MODE_NARROW_TRANSFER             = 42;
  localparam int MODE_WSTRB_PARTIAL_WRITE         = 43;
  localparam int MODE_MISALIGNED_ADDR_SLVERR      = 44;
  localparam int MODE_WRAP_WINDOW_SPEC_CHECK      = 45;
  localparam int MODE_MULTIBANK_CONCURRENCY_CHECK = 46;

  int directed_mode = MODE_BASIC;
  bit directed_burst_enable = 0;
  int directed_burst_len = 4;
  int directed_burst_iters = 2;
  int directed_base_addr = 32'h0000_0200;
  int directed_addr_stride = 0;
  int stress_iters = 200;
  int soak_iters = 100;
  int stall_max = 8;
  int reset_pulses = 4;
  int ar_back_to_back_iters = 200;
  int fifo_stress_iters = 200;
  int id_wrap_iters = 500;
  int mixed_burst_iters = 500;
  int latency_sweep_max_delay = 32;
  int aliasing_iters = 300;
  int long_run_seed = 0;
  int long_run_iters = 5000;
  int aw_w_b_decoupled_iters = 100;
  int outstanding_ar_depth = 16;
  int outstanding_ar_iters = 200;
  int cross_mask_iters = 200;
  int same_id_concurrent_iters = 300;
  int mid_burst_stall_iters = 100;
  int ar_aw_interleave_iters = 200;
  int stale_data_hazard_iters = 200;
  int bresp_recovery_iters = 100;
  int burst_len_mixed_iters = 500;
  int max_id_stress_iters = 300;
  int dual_channel_sat_iters = 200;
  int rapid_burst_switch_iters = 400;
  int arbiter_starvation_iters = 300;
  int read_modify_write_iters = 200;
  int zero_delay_flood_iters = 500;
  int alternating_rw_burst_iters = 300;
  int id_reuse_pending_iters = 400;
  int multibank_num_banks = 2;

  function new();
    static vmm_log slog = new("cust_svt_axi_system_configuration", "class");
    super.new(slog, test_top.axi_if);

    create_sub_cfgs(1, 0);

    master_cfg[0].is_active = 1;

    master_cfg[0].axi_interface_type = svt_axi_port_configuration::AXI4;

    master_cfg[0].addr_width = 32;
    master_cfg[0].data_width = 32;
    master_cfg[0].id_width   = 4;

    master_cfg[0].generator_type = svt_axi_port_configuration::NO_SOURCE;
    master_cfg[0].stop_after_n_insts = 0;

    master_cfg[0].enable_xml_gen = 1;
  endfunction

  `vmm_class_factory(cust_svt_axi_system_configuration);
endclass

`endif
