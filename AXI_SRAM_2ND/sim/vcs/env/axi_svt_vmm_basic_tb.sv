`include "svt_axi.vmm.pkg"

program axi_svt_basic;
  import svt_vmm_pkg::*;
  import svt_axi_vmm_pkg::*;

  `include "axi_svt_basic_env.sv"
  `include "ts.basic_axi_sram_test.sv"
  `include "ts.burst_axi_sram_test.sv"
  `include "ts.fixed_burst_axi_sram_test.sv"
  `include "ts.wrap_burst_axi_sram_test.sv"
  `include "ts.wrap_unaligned_axi_sram_test.sv"
  `include "ts.wrap_len2_axi_sram_test.sv"
  `include "ts.wrap_len16_axi_sram_test.sv"
  `include "ts.fixed_len16_axi_sram_test.sv"
  `include "ts.incr_len16_boundary_axi_sram_test.sv"
  `include "ts.backpressure_axi_sram_test.sv"
  `include "ts.rw_contention_axi_sram_test.sv"
  `include "ts.stress_random_mix_axi_sram_test.sv"
  `include "ts.long_backpressure_soak_axi_sram_test.sv"
  `include "ts.arbiter_fairness_soak_axi_sram_test.sv"
  `include "ts.arbiter_interleave_axi_sram_test.sv"
  `include "ts.reset_recovery_stress_axi_sram_test.sv"
  `include "ts.boundary_wrap_mask_sweep_axi_sram_test.sv"
  `include "ts.id_reorder_guard_axi_sram_test.sv"
  `include "ts.aw_w_skew_extreme_axi_sram_test.sv"
  `include "ts.same_address_rw_hazard_axi_sram_test.sv"
  `include "ts.reset_mid_burst_axi_sram_test.sv"
  `include "ts.ar_channel_back_to_back_axi_sram_test.sv"
  `include "ts.fifo_near_full_stress_axi_sram_test.sv"
  `include "ts.id_wraparound_stress_axi_sram_test.sv"
  `include "ts.mixed_burst_type_random_axi_sram_test.sv"
  `include "ts.read_after_write_latency_sweep_axi_sram_test.sv"
  `include "ts.address_aliasing_mask_stress_axi_sram_test.sv"
  `include "ts.long_run_seeded_regression_axi_sram_test.sv"
  `include "ts.aw_w_b_decoupled_extreme_axi_sram_test.sv"
  `include "ts.outstanding_ar_exhaustion_axi_sram_test.sv"
  `include "ts.cross_mask_boundary_burst_axi_sram_test.sv"
  `include "ts.same_id_concurrent_stress_axi_sram_test.sv"
  `include "ts.full_sram_addr_space_sweep_axi_sram_test.sv"
  `include "ts.mid_burst_wvalid_stall_axi_sram_test.sv"
  `include "ts.ar_aw_back_to_back_interleave_axi_sram_test.sv"
  `include "ts.read_stale_data_hazard_axi_sram_test.sv"
  `include "ts.bresp_error_recovery_axi_sram_test.sv"
  `include "ts.burst_len_mixed_axi_sram_test.sv"
  `include "ts.max_id_stress_axi_sram_test.sv"
  `include "ts.dual_channel_saturation_axi_sram_test.sv"
  `include "ts.rapid_burst_type_switch_axi_sram_test.sv"
  `include "ts.arbiter_starvation_axi_sram_test.sv"
  `include "ts.read_modify_write_hazard_axi_sram_test.sv"
  `include "ts.zero_delay_flood_axi_sram_test.sv"
  `include "ts.alternating_rw_burst_len_axi_sram_test.sv"
  `include "ts.id_reuse_pending_axi_sram_test.sv"
  `include "ts.max_burst_len256_axi_sram_test.sv"
  `include "ts.bfifo_overflow_backpressure_axi_sram_test.sv"
  `include "ts.narrow_transfer_axi_sram_test.sv"
  `include "ts.wstrb_partial_write_axi_sram_test.sv"
  `include "ts.misaligned_addr_slverr_axi_sram_test.sv"
  `include "ts.wrap_window_spec_check_axi_sram_test.sv"
  `include "ts.multibank_concurrency_check_2banks_axi_sram_test.sv"
  `include "ts.multibank_concurrency_check_4banks_axi_sram_test.sv"

  axi_svt_basic_env env;

  initial begin
    env = new("env");
    vmm_simulation::list();
    vmm_simulation::run_tests();
  end
endprogram
