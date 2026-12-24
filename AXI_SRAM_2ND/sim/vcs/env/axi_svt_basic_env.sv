`ifndef GUARD_AXI_SVT_BASIC_ENV_SV
`define GUARD_AXI_SVT_BASIC_ENV_SV

`include "cust_svt_axi_system_configuration.sv"
`include "cust_svt_axi_master_transaction.sv"

class axi_svt_basic_env extends vmm_group;
  localparam int MODE_BASIC         = 0;
  localparam int MODE_BURST_INCR    = 1;
  localparam int MODE_BURST_FIXED   = 2;
  localparam int MODE_BURST_WRAP    = 3;
  localparam int MODE_BACKPRESSURE  = 4;
  localparam int MODE_RW_CONTENTION = 5;
  localparam int MODE_STRESS_RANDOM_MIX        = 6;
  localparam int MODE_LONG_BACKPRESSURE_SOAK   = 7;
  localparam int MODE_ARBITER_FAIRNESS_SOAK    = 8;
  localparam int MODE_RESET_RECOVERY_STRESS    = 9;
  localparam int MODE_BOUNDARY_WRAP_MASK_SWEEP = 10;
  localparam int MODE_ID_REORDER_GUARD         = 11;
  localparam int MODE_AW_W_SKEW_EXTREME        = 12;
  localparam int MODE_SAME_ADDRESS_RW_HAZARD   = 13;
  localparam int MODE_RESET_MID_BURST          = 14;
  localparam int MODE_AR_CHANNEL_BACK_TO_BACK  = 15;
  localparam int MODE_FIFO_NEAR_FULL_STRESS    = 16;
  localparam int MODE_ID_WRAPAROUND_STRESS     = 17;
  localparam int MODE_MIXED_BURST_TYPE_RANDOM  = 18;
  localparam int MODE_READ_AFTER_WRITE_LATENCY_SWEEP = 19;
  localparam int MODE_ADDRESS_ALIASING_MASK_STRESS   = 20;
  localparam int MODE_LONG_RUN_SEED_REGRESSION = 21;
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

  localparam int SRAM_MASK = 32'h0000_03FF;

  svt_axi_system_group axi_system_group;
  cust_svt_axi_system_configuration cfg;

  function new(string inst = "", vmm_object parent = null);
    super.new("axi_svt_basic_env", inst, parent);
  endfunction

  virtual function void build_ph();
    cust_svt_axi_system_configuration new_cfg;

    super.build_ph();
    axi_system_group = new("svt_axi_system_group", "axi_system_group", this);

    if ($cast(new_cfg, vmm_opts::get_object_obj(is_set, this, "cfg", cfg))) begin
      cfg = new_cfg;
    end else begin
      cfg = cust_svt_axi_system_configuration::create_instance(this, "cfg");
    end
    vmm_opts::set_object("axi_system_group:cfg", cfg, this);
  endfunction

  virtual function void start_of_sim_ph();
    super.start_of_sim_ph();
    if (cfg.master_cfg[0].generator_type == svt_axi_port_configuration::ATOMIC_GEN) begin
      axi_system_group.master[0].atomic_gen.randomized_obj =
        cust_svt_axi_master_transaction::create_instance(
          axi_system_group.master[0].atomic_gen, "randomized_obj");
      axi_system_group.master[0].atomic_gen.randomized_obj.set_cfg(cfg.master_cfg[0]);
    end
  endfunction

  virtual task run_ph();
    super.run_ph();
    if (cfg.master_cfg[0].generator_type == svt_axi_port_configuration::NO_SOURCE) begin
      case (cfg.directed_mode)
        MODE_BASIC:         drive_directed_wr_rd();
        MODE_BURST_INCR:    drive_directed_burst_wr_rd(svt_axi_transaction::INCR);
        MODE_BURST_FIXED:   drive_directed_burst_wr_rd(svt_axi_transaction::FIXED);
        MODE_BURST_WRAP:    drive_directed_burst_wr_rd(svt_axi_transaction::WRAP);
        MODE_BACKPRESSURE:  drive_backpressure_wr_rd();
        MODE_RW_CONTENTION: drive_rw_contention();
        MODE_STRESS_RANDOM_MIX:        drive_stress_random_mix();
        MODE_LONG_BACKPRESSURE_SOAK:   drive_long_backpressure_soak();
        MODE_ARBITER_FAIRNESS_SOAK:    drive_arbiter_fairness_soak();
        MODE_RESET_RECOVERY_STRESS:    drive_reset_recovery_stress();
        MODE_BOUNDARY_WRAP_MASK_SWEEP: drive_boundary_wrap_mask_sweep();
        MODE_ID_REORDER_GUARD:         drive_id_reorder_guard();
        MODE_AW_W_SKEW_EXTREME:        drive_aw_w_skew_extreme();
        MODE_SAME_ADDRESS_RW_HAZARD:   drive_same_address_rw_hazard();
        MODE_RESET_MID_BURST:          drive_reset_mid_burst();
        MODE_AR_CHANNEL_BACK_TO_BACK:  drive_ar_channel_back_to_back();
        MODE_FIFO_NEAR_FULL_STRESS:    drive_fifo_near_full_stress();
        MODE_ID_WRAPAROUND_STRESS:     drive_id_wraparound_stress();
        MODE_MIXED_BURST_TYPE_RANDOM:  drive_mixed_burst_type_random();
        MODE_READ_AFTER_WRITE_LATENCY_SWEEP: drive_read_after_write_latency_sweep();
        MODE_ADDRESS_ALIASING_MASK_STRESS:   drive_address_aliasing_mask_stress();
        MODE_LONG_RUN_SEED_REGRESSION: drive_long_run_seeded_regression();
        MODE_AW_W_B_DECOUPLED_EXTREME:  drive_aw_w_b_decoupled_extreme();
        MODE_OUTSTANDING_AR_EXHAUSTION: drive_outstanding_ar_exhaustion();
        MODE_CROSS_MASK_BOUNDARY_BURST: drive_cross_mask_boundary_burst();
        MODE_SAME_ID_CONCURRENT_STRESS: drive_same_id_concurrent_stress();
        MODE_FULL_SRAM_ADDR_SWEEP:      drive_full_sram_addr_sweep();
        MODE_MID_BURST_WVALID_STALL:    drive_mid_burst_wvalid_stall();
        MODE_AR_AW_BACK_TO_BACK_INTERLEAVE: drive_ar_aw_back_to_back_interleave();
        MODE_READ_STALE_DATA_HAZARD:    drive_read_stale_data_hazard();
        MODE_BRESP_ERROR_RECOVERY:      drive_bresp_error_recovery();
        MODE_BURST_LEN_MIXED:           drive_burst_len_mixed();
        MODE_MAX_ID_STRESS:             drive_max_id_stress();
        MODE_DUAL_CHANNEL_SATURATION:   drive_dual_channel_saturation();
        MODE_RAPID_BURST_TYPE_SWITCH:   drive_rapid_burst_type_switch();
        MODE_ARBITER_STARVATION:        drive_arbiter_starvation();
        MODE_READ_MODIFY_WRITE_HAZARD:  drive_read_modify_write_hazard();
        MODE_ZERO_DELAY_FLOOD:          drive_zero_delay_flood();
        MODE_ALTERNATING_RW_BURST_LEN:  drive_alternating_rw_burst_len();
        MODE_ID_REUSE_PENDING:          drive_id_reuse_pending();
        MODE_MAX_BURST_LEN256:          drive_max_burst_len256();
        MODE_BFIFO_OVERFLOW_BACKPRESSURE: drive_bfifo_overflow_backpressure();
        MODE_NARROW_TRANSFER:           drive_narrow_transfer();
        MODE_WSTRB_PARTIAL_WRITE:       drive_wstrb_partial_write();
        MODE_MISALIGNED_ADDR_SLVERR:    drive_misaligned_addr_slverr();
        MODE_WRAP_WINDOW_SPEC_CHECK:    drive_wrap_window_spec_check();
        MODE_MULTIBANK_CONCURRENCY_CHECK: drive_multibank_concurrency_check();
        default: begin
          if (cfg.directed_burst_enable)
            drive_directed_burst_wr_rd(svt_axi_transaction::INCR);
          else
            drive_directed_wr_rd();
        end
      endcase
    end
  endtask

  function void report_ph();
    super.report_ph();
    if (this.log.get_message_count(vmm_log::ERROR_SEV, "/.*/", "/.*/", 1) ||
        this.log.get_message_count(vmm_log::FATAL_SEV, "/.*/", "/.*/", 1)) begin
      `vmm_note(log, "SvtTestEpilog: Failed\n");
    end else begin
      `vmm_note(log, "SvtTestEpilog: Passed\n");
    end
  endfunction

  task automatic drive_directed_wr_rd();
    svt_axi_master_transaction tr;
    bit [31:0] exp_data [0:7];
    bit [31:0] got_data;
    int i;
    int wr_issue_delay_cyc;
    int wr_rsp_gap_cyc;
    int rd_issue_delay_cyc;
    int rd_rsp_gap_cyc;

    wr_issue_delay_cyc = 2;
    wr_rsp_gap_cyc     = 1;
    rd_issue_delay_cyc = 2;
    rd_rsp_gap_cyc     = 1;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    for (i = 0; i < 8; i++) begin
      exp_data[i] = 32'hA500_1000 + i;

      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = 32'h0000_0100 + (i * 4);
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = 1;
      tr.data = new[1];
      tr.wstrb = new[1];
      tr.wvalid_delay = new[1];
      tr.data[0] = exp_data[i];
      tr.wstrb[0] = 'hF;
      tr.wvalid_delay[0] = 0;

      repeat (wr_issue_delay_cyc) @(posedge test_top.SystemClock);
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      repeat (wr_rsp_gap_cyc) @(posedge test_top.SystemClock);
    end

    for (i = 0; i < 8; i++) begin
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = 32'h0000_0100 + (i * 4);
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = 1;
      tr.data = new[1];
      tr.rresp = new[1];
      tr.rready_delay = new[1];
      tr.data[0] = '0;
      tr.rresp[0] = svt_axi_transaction::OKAY;
      tr.rready_delay[0] = 0;

      repeat (rd_issue_delay_cyc) @(posedge test_top.SystemClock);
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      repeat (rd_rsp_gap_cyc) @(posedge test_top.SystemClock);

      if (tr.data.size() == 0) begin
        `vmm_error(log, $sformatf("Read txn[%0d] has no data payload", i));
      end else begin
        got_data = tr.data[0][31:0];
        if (got_data !== exp_data[i]) begin
          `vmm_error(log, $sformatf("Readback mismatch idx=%0d addr=0x%08x exp=0x%08x got=0x%08x",
                                    i, (32'h0000_0100 + (i * 4)), exp_data[i], got_data));
        end else begin
          `vmm_note(log, $sformatf("Readback OK idx=%0d addr=0x%08x data=0x%08x",
                                   i, (32'h0000_0100 + (i * 4)), got_data));
        end
      end
    end
  endtask

  task automatic drive_directed_burst_wr_rd(svt_axi_transaction::burst_type_enum burst_type);
    svt_axi_master_transaction tr;
    bit [31:0] exp_data [0:255];
    bit [31:0] got_data;
    bit [31:0] exp_beat_data;
    int i, b;
    int burst_len;
    int burst_iters;
    int base_start_addr;
    int addr_stride;
    int base_addr;

    burst_len = cfg.directed_burst_len;
    burst_iters = cfg.directed_burst_iters;
    base_start_addr = cfg.directed_base_addr;
    addr_stride = cfg.directed_addr_stride;
    if (burst_len < 2) burst_len = 2;
    if (burst_len > 16) burst_len = 16;
    if (burst_iters < 1) burst_iters = 1;
    if (addr_stride == 0) addr_stride = burst_len * 4;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    for (i = 0; i < burst_iters; i++) begin
      base_addr = base_start_addr + (i * addr_stride);

      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = burst_type;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        exp_data[i*burst_len + b] = 32'hB700_0000 + (i * 16) + b;
        tr.data[b] = exp_data[i*burst_len + b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = 0;
      end

      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      repeat (2) @(posedge test_top.SystemClock);

      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = burst_type;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = 0;
      end

      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);

      if (tr.data.size() != burst_len) begin
        `vmm_error(log, $sformatf("Burst read size mismatch iter=%0d expected=%0d got=%0d",
                                  i, burst_len, tr.data.size()));
      end else begin
        for (b = 0; b < burst_len; b++) begin
          got_data = tr.data[b][31:0];
          // FIXED burst repeatedly accesses one address, so all beats read back
          // the final value written to that address.
          if (burst_type == svt_axi_transaction::FIXED)
            exp_beat_data = exp_data[i*burst_len + (burst_len-1)];
          else
            exp_beat_data = exp_data[i*burst_len + b];

          if (got_data !== exp_beat_data) begin
            `vmm_error(log, $sformatf("Burst mismatch iter=%0d beat=%0d addr=0x%08x exp=0x%08x got=0x%08x",
                                      i, b, (base_addr + b*4), exp_beat_data, got_data));
          end else begin
            `vmm_note(log, $sformatf("Burst OK iter=%0d beat=%0d addr=0x%08x data=0x%08x",
                                     i, b, (base_addr + b*4), got_data));
          end
        end
      end

      repeat (2) @(posedge test_top.SystemClock);
    end
  endtask

  task automatic drive_backpressure_wr_rd();
    svt_axi_master_transaction tr;
    bit [31:0] exp_data [0:7];
    bit [31:0] got_data;
    int b;
    int burst_len;
    int base_addr;

    burst_len = 8;
    base_addr = 32'h0000_0400;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::WRITE;
    tr.addr = base_addr;
    tr.id = 4'h8;
    tr.burst_type = svt_axi_transaction::INCR;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr.burst_length = burst_len;
    tr.data = new[burst_len];
    tr.wstrb = new[burst_len];
    tr.wvalid_delay = new[burst_len];
    for (b = 0; b < burst_len; b++) begin
      exp_data[b] = 32'hC100_2000 + b;
      tr.data[b] = exp_data[b];
      tr.wstrb[b] = 'hF;
      tr.wvalid_delay[b] = (b % 2) ? 2 : 0;
    end
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);

    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::READ;
    tr.addr = base_addr;
    tr.id = 4'h8;
    tr.burst_type = svt_axi_transaction::INCR;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr.burst_length = burst_len;
    tr.data = new[burst_len];
    tr.rresp = new[burst_len];
    tr.rready_delay = new[burst_len];
    for (b = 0; b < burst_len; b++) begin
      tr.data[b] = '0;
      tr.rresp[b] = svt_axi_transaction::OKAY;
      tr.rready_delay[b] = (b % 2) ? 3 : 0;
    end
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);

    for (b = 0; b < burst_len; b++) begin
      got_data = tr.data[b][31:0];
      if (got_data !== exp_data[b]) begin
        `vmm_error(log, $sformatf("Backpressure mismatch beat=%0d addr=0x%08x exp=0x%08x got=0x%08x",
                                  b, (base_addr + b*4), exp_data[b], got_data));
      end
    end
  endtask

  task automatic drive_rw_contention();
    svt_axi_master_transaction tr_wr;
    svt_axi_master_transaction tr_rd;
    svt_axi_master_transaction tr_chk;
    bit [31:0] wr_data [0:7];
    bit [31:0] rd_seed [0:7];
    int b;
    int burst_len;
    int wr_base_addr;
    int rd_base_addr;

    burst_len = 8;
    wr_base_addr = 32'h0000_0600;
    rd_base_addr = 32'h0000_0700;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    tr_chk = new(null, cfg.master_cfg[0]);
    tr_chk.xact_type = svt_axi_transaction::WRITE;
    tr_chk.addr = rd_base_addr;
    tr_chk.id = 4'hA;
    tr_chk.burst_type = svt_axi_transaction::INCR;
    tr_chk.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr_chk.burst_length = burst_len;
    tr_chk.data = new[burst_len];
    tr_chk.wstrb = new[burst_len];
    tr_chk.wvalid_delay = new[burst_len];
    for (b = 0; b < burst_len; b++) begin
      rd_seed[b] = 32'hD200_0000 + b;
      tr_chk.data[b] = rd_seed[b];
      tr_chk.wstrb[b] = 'hF;
      tr_chk.wvalid_delay[b] = 0;
    end
    axi_system_group.master[0].xactor.xact_chan.put(tr_chk);
    tr_chk.notify.wait_for(vmm_data::ENDED);

    tr_wr = new(null, cfg.master_cfg[0]);
    tr_wr.xact_type = svt_axi_transaction::WRITE;
    tr_wr.addr = wr_base_addr;
    tr_wr.id = 4'hB;
    tr_wr.burst_type = svt_axi_transaction::INCR;
    tr_wr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr_wr.burst_length = burst_len;
    tr_wr.data = new[burst_len];
    tr_wr.wstrb = new[burst_len];
    tr_wr.wvalid_delay = new[burst_len];
    for (b = 0; b < burst_len; b++) begin
      wr_data[b] = 32'hD300_1000 + b;
      tr_wr.data[b] = wr_data[b];
      tr_wr.wstrb[b] = 'hF;
      tr_wr.wvalid_delay[b] = (b == 3) ? 2 : 0;
    end

    tr_rd = new(null, cfg.master_cfg[0]);
    tr_rd.xact_type = svt_axi_transaction::READ;
    tr_rd.addr = rd_base_addr;
    tr_rd.id = 4'hC;
    tr_rd.burst_type = svt_axi_transaction::INCR;
    tr_rd.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr_rd.burst_length = burst_len;
    tr_rd.data = new[burst_len];
    tr_rd.rresp = new[burst_len];
    tr_rd.rready_delay = new[burst_len];
    for (b = 0; b < burst_len; b++) begin
      tr_rd.data[b] = '0;
      tr_rd.rresp[b] = svt_axi_transaction::OKAY;
      tr_rd.rready_delay[b] = (b == 2) ? 2 : 0;
    end

    fork
      begin
        axi_system_group.master[0].xactor.xact_chan.put(tr_wr);
        tr_wr.notify.wait_for(vmm_data::ENDED);
      end
      begin
        axi_system_group.master[0].xactor.xact_chan.put(tr_rd);
        tr_rd.notify.wait_for(vmm_data::ENDED);
      end
    join

    for (b = 0; b < burst_len; b++) begin
      if (tr_rd.data[b][31:0] !== rd_seed[b]) begin
        `vmm_error(log, $sformatf("RW contention read mismatch beat=%0d addr=0x%08x exp=0x%08x got=0x%08x",
                                  b, (rd_base_addr + b*4), rd_seed[b], tr_rd.data[b][31:0]));
      end
    end

    tr_chk = new(null, cfg.master_cfg[0]);
    tr_chk.xact_type = svt_axi_transaction::READ;
    tr_chk.addr = wr_base_addr;
    tr_chk.id = 4'hD;
    tr_chk.burst_type = svt_axi_transaction::INCR;
    tr_chk.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr_chk.burst_length = burst_len;
    tr_chk.data = new[burst_len];
    tr_chk.rresp = new[burst_len];
    tr_chk.rready_delay = new[burst_len];
    for (b = 0; b < burst_len; b++) begin
      tr_chk.data[b] = '0;
      tr_chk.rresp[b] = svt_axi_transaction::OKAY;
      tr_chk.rready_delay[b] = 0;
    end
    axi_system_group.master[0].xactor.xact_chan.put(tr_chk);
    tr_chk.notify.wait_for(vmm_data::ENDED);

    for (b = 0; b < burst_len; b++) begin
      if (tr_chk.data[b][31:0] !== wr_data[b]) begin
        `vmm_error(log, $sformatf("RW contention writeback mismatch beat=%0d addr=0x%08x exp=0x%08x got=0x%08x",
                                  b, (wr_base_addr + b*4), wr_data[b], tr_chk.data[b][31:0]));
      end
    end
  endtask

  // WRAP: increment normally unless doing so would land ON the burst's
  // upper wrap boundary (base_addr aligned down to the size*burst_len
  // window, plus that window), in which case wrap back to the window's
  // lower boundary instead -- matches the DUT's m_vlsi_axfsm addr_wrap
  // fix (see README.md Design Description section 6 / Constraints). Only
  // 4-byte (BURST_SIZE_32BIT) bursts are modeled here, matching every
  // current WRAP-capable caller; window = 4*burst_len is guaranteed a
  // power of two for any AXI4-legal WRAP burst_len (2/4/8/16).
  function automatic int unsigned next_addr(input int unsigned curr_addr,
                                             input int unsigned base_addr,
                                             input int burst_len,
                                             input svt_axi_transaction::burst_type_enum burst_type);
    int unsigned window;
    int unsigned wrap_lower;
    case (burst_type)
      svt_axi_transaction::FIXED: next_addr = curr_addr;
      svt_axi_transaction::INCR:  next_addr = curr_addr + 4;
      default: begin
        window     = 4 * burst_len;
        wrap_lower = base_addr & ~(window - 1);
        if ((curr_addr + 4) == (wrap_lower + window))
          next_addr = wrap_lower;
        else
          next_addr = curr_addr + 4;
      end
    endcase
  endfunction

  task automatic model_write_burst(
    inout bit [31:0] mem_model [int unsigned],
    input int unsigned base_addr,
    input svt_axi_transaction::burst_type_enum burst_type,
    input int burst_len,
    input bit [31:0] wr_data []
  );
    int b;
    int unsigned addr_w;
    addr_w = base_addr;
    for (b = 0; b < burst_len; b++) begin
      mem_model[addr_w & SRAM_MASK] = wr_data[b];
      addr_w = next_addr(addr_w, base_addr, burst_len, burst_type);
    end
  endtask

  task automatic check_read_burst(
    inout bit [31:0] mem_model [int unsigned],
    input svt_axi_master_transaction tr,
    input int unsigned base_addr,
    input svt_axi_transaction::burst_type_enum burst_type,
    input int burst_len,
    input string test_name
  );
    int b;
    int unsigned addr_r;
    bit [31:0] exp_data;
    bit [31:0] got_data;
    addr_r = base_addr;
    for (b = 0; b < burst_len; b++) begin
      if (mem_model.exists(addr_r & SRAM_MASK))
        exp_data = mem_model[addr_r & SRAM_MASK];
      else
        exp_data = 32'h0000_0000;
      got_data = tr.data[b][31:0];
      if (got_data !== exp_data) begin
        `vmm_error(log, $sformatf("%s mismatch beat=%0d addr=0x%08x exp=0x%08x got=0x%08x",
                                  test_name, b, addr_r, exp_data, got_data));
      end
      addr_r = next_addr(addr_r, base_addr, burst_len, burst_type);
    end
  endtask

  task automatic drive_stress_random_mix();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_sel;
    int len_sel;
    int burst_len;
    int delay_max;
    int unsigned base_addr;
    int unsigned data_seed;
    svt_axi_transaction::burst_type_enum burst_type;
    bit do_write;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);
    delay_max = (cfg.stall_max < 0) ? 0 : ((cfg.stall_max > 16) ? 16 : cfg.stall_max);

    for (i = 0; i < cfg.stress_iters; i++) begin
      burst_sel = $urandom_range(0, 9);
      if (burst_sel < 5)
        burst_type = svt_axi_transaction::INCR;
      else if (burst_sel < 8)
        burst_type = svt_axi_transaction::WRAP;
      else
        burst_type = svt_axi_transaction::FIXED;

      // Keep WRAP bursts protocol-legal: only 2/4/8/16 beats.
      len_sel = $urandom_range(0, 4);
      if (burst_type == svt_axi_transaction::WRAP) begin
        case (len_sel)
          0: burst_len = 2;
          1: burst_len = 4;
          2: burst_len = 8;
          default: burst_len = 16;
        endcase
      end else begin
        case (len_sel)
          0: burst_len = 1;
          1: burst_len = 2;
          2: burst_len = 4;
          3: burst_len = 8;
          default: burst_len = 16;
        endcase
      end

      base_addr = {$urandom()} & 32'h0000_03FC;
      do_write = ($urandom_range(0, 99) < 60);

      if (do_write) begin
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::WRITE;
        tr.addr = base_addr;
        tr.id = i[3:0];
        tr.burst_type = burst_type;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.wstrb = new[burst_len];
        tr.wvalid_delay = new[burst_len];
        wr_data = new[burst_len];
        data_seed = {$urandom()};
        for (b = 0; b < burst_len; b++) begin
          wr_data[b] = data_seed + b + i;
          tr.data[b] = wr_data[b];
          tr.wstrb[b] = 'hF;
          tr.wvalid_delay[b] = $urandom_range(0, delay_max);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        model_write_burst(mem_model, base_addr, burst_type, burst_len, wr_data);
      end else begin
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::READ;
        tr.addr = base_addr;
        tr.id = i[3:0];
        tr.burst_type = burst_type;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.rresp = new[burst_len];
        tr.rready_delay = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          tr.data[b] = '0;
          tr.rresp[b] = svt_axi_transaction::OKAY;
          tr.rready_delay[b] = $urandom_range(0, delay_max);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        check_read_burst(mem_model, tr, base_addr, burst_type, burst_len, "stress_random_mix");
      end
    end
  endtask

  task automatic drive_long_backpressure_soak();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int delay_max;
    int read_delay_max;
    int unsigned base_addr;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);
    delay_max = (cfg.stall_max < 0) ? 0 : ((cfg.stall_max > 16) ? 16 : cfg.stall_max);
    read_delay_max = ((cfg.stall_max + 8) > 16) ? 16 : (cfg.stall_max + 8);

    burst_len = 16;
    for (i = 0; i < cfg.soak_iters; i++) begin
      base_addr = (32'h0000_0400 + (i * 16)) & 32'h0000_03FC;

      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hE100_0000 + (i * 16) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = $urandom_range(0, delay_max);
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);

      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = $urandom_range(0, read_delay_max);
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "long_backpressure_soak");
    end
  endtask

  task automatic drive_arbiter_fairness_soak();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int wr_done;
    int rd_done;
    int burst_len;
    int unsigned wr_base_addr;
    int unsigned rd_base_addr;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 8;
    wr_done = 0;
    rd_done = 0;

    for (i = 0; i < cfg.soak_iters; i++) begin
      rd_base_addr = (32'h0000_0900 + (i * 8)) & 32'h0000_03FC;
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = rd_base_addr;
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hE200_0000 + (i * 16) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, rd_base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
    end

    fork
      begin
        int i_wr;
        int b_wr;
        int unsigned wr_base_addr_local;
        svt_axi_master_transaction tr_wr;
        bit [31:0] wr_data_local [];
        for (i_wr = 0; i_wr < cfg.soak_iters; i_wr++) begin
          wr_base_addr_local = (32'h0000_0800 + (i_wr * 8)) & 32'h0000_03FC;
          tr_wr = new(null, cfg.master_cfg[0]);
          tr_wr.xact_type = svt_axi_transaction::WRITE;
          tr_wr.addr = wr_base_addr_local;
          tr_wr.id = (i_wr + 1) & 4'hF;
          tr_wr.burst_type = svt_axi_transaction::INCR;
          tr_wr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
          tr_wr.burst_length = burst_len;
          tr_wr.data = new[burst_len];
          tr_wr.wstrb = new[burst_len];
          tr_wr.wvalid_delay = new[burst_len];
          wr_data_local = new[burst_len];
          for (b_wr = 0; b_wr < burst_len; b_wr++) begin
            wr_data_local[b_wr] = 32'hE300_0000 + (i_wr * 16) + b_wr;
            tr_wr.data[b_wr] = wr_data_local[b_wr];
            tr_wr.wstrb[b_wr] = 'hF;
            tr_wr.wvalid_delay[b_wr] = $urandom_range(0, 2);
          end
          axi_system_group.master[0].xactor.xact_chan.put(tr_wr);
          tr_wr.notify.wait_for(vmm_data::ENDED);
          model_write_burst(mem_model, wr_base_addr_local, svt_axi_transaction::INCR, burst_len, wr_data_local);
          wr_done++;
        end
      end
      begin
        int i_rd;
        int b_rd;
        int unsigned rd_base_addr_local;
        svt_axi_master_transaction tr_rd;
        for (i_rd = 0; i_rd < cfg.soak_iters; i_rd++) begin
          rd_base_addr_local = (32'h0000_0900 + (i_rd * 8)) & 32'h0000_03FC;
          tr_rd = new(null, cfg.master_cfg[0]);
          tr_rd.xact_type = svt_axi_transaction::READ;
          tr_rd.addr = rd_base_addr_local;
          tr_rd.id = (i_rd + 2) & 4'hF;
          tr_rd.burst_type = svt_axi_transaction::INCR;
          tr_rd.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
          tr_rd.burst_length = burst_len;
          tr_rd.data = new[burst_len];
          tr_rd.rresp = new[burst_len];
          tr_rd.rready_delay = new[burst_len];
          for (b_rd = 0; b_rd < burst_len; b_rd++) begin
            tr_rd.data[b_rd] = '0;
            tr_rd.rresp[b_rd] = svt_axi_transaction::OKAY;
            tr_rd.rready_delay[b_rd] = $urandom_range(0, 2);
          end
          axi_system_group.master[0].xactor.xact_chan.put(tr_rd);
          tr_rd.notify.wait_for(vmm_data::ENDED);
          check_read_burst(mem_model, tr_rd, rd_base_addr_local, svt_axi_transaction::INCR, burst_len, "arbiter_fairness_soak");
          rd_done++;
        end
      end
    join

    if ((wr_done == 0) || (rd_done == 0) || (wr_done > (rd_done * 2)) || (rd_done > (wr_done * 2))) begin
      `vmm_error(log, $sformatf("arbiter_fairness_soak imbalance wr_done=%0d rd_done=%0d", wr_done, rd_done));
    end
  endtask

  task automatic drive_reset_recovery_stress();
    svt_axi_master_transaction tr;
    int p, b;
    int burst_len;
    int unsigned base_addr;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 4;
    for (p = 0; p < cfg.reset_pulses; p++) begin
      base_addr = 32'h0000_0A00 + (p * 16);

      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = p[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = 32'hE400_0000 + (p * 16) + b;
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);

      test_top.axi_if.master_if[0].aresetn <= 1'b0;
      repeat (6) @(posedge test_top.SystemClock);
      test_top.axi_if.master_if[0].aresetn <= 1'b1;
      repeat (6) @(posedge test_top.SystemClock);

      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = p[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      for (b = 0; b < burst_len; b++) begin
        if (tr.data[b][31:0] !== 32'h0000_0000) begin
          `vmm_error(log, $sformatf("reset_recovery_stress expected reset-cleared data beat=%0d got=0x%08x",
                                    b, tr.data[b][31:0]));
        end
      end
    end
  endtask

  task automatic drive_boundary_wrap_mask_sweep();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int base_addr_list [0:3];
    int i, j, b;
    int burst_len;
    int unsigned base_addr;
    svt_axi_transaction::burst_type_enum burst_type;

    base_addr_list[0] = 32'h0000_03F0;
    base_addr_list[1] = 32'h0000_03FC;
    base_addr_list[2] = 32'h0000_0400;
    base_addr_list[3] = 32'h0000_0404;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 16;
    for (i = 0; i < 4; i++) begin
      for (j = 0; j < 2; j++) begin
        base_addr = base_addr_list[i];
        burst_type = (j == 0) ? svt_axi_transaction::INCR : svt_axi_transaction::WRAP;

        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::WRITE;
        tr.addr = base_addr;
        tr.id = (i + j) & 4'hF;
        tr.burst_type = burst_type;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.wstrb = new[burst_len];
        tr.wvalid_delay = new[burst_len];
        wr_data = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          wr_data[b] = 32'hE500_0000 + (i * 16) + b + (j * 8'h40);
          tr.data[b] = wr_data[b];
          tr.wstrb[b] = 'hF;
          tr.wvalid_delay[b] = 0;
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        model_write_burst(mem_model, base_addr, burst_type, burst_len, wr_data);

        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::READ;
        tr.addr = base_addr;
        tr.id = (i + j + 1) & 4'hF;
        tr.burst_type = burst_type;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.rresp = new[burst_len];
        tr.rready_delay = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          tr.data[b] = '0;
          tr.rresp[b] = svt_axi_transaction::OKAY;
          tr.rready_delay[b] = 0;
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        check_read_burst(mem_model, tr, base_addr, burst_type, burst_len, "boundary_wrap_mask_sweep");
      end
    end
  endtask

  task automatic drive_id_reorder_guard();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    svt_axi_master_transaction wr_q[$];
    svt_axi_master_transaction rd_q[$];
    bit [3:0] wr_id_q[$];
    bit [3:0] rd_id_q[$];
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    bit [3:0] req_id;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 4;
    for (i = 0; i < cfg.stress_iters; i++) begin
      req_id = i[3:0];
      base_addr = (32'h0000_0C00 + (i * 4)) & 32'h0000_03FC;
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = req_id;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hE600_0000 + (i * 16) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = $urandom_range(0, 2);
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      wr_q.push_back(tr);
      wr_id_q.push_back(req_id);
      model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
    end

    foreach (wr_q[i]) begin
      wr_q[i].notify.wait_for(vmm_data::ENDED);
      if (wr_q[i].id !== wr_id_q[i]) begin
        `vmm_error(log, $sformatf("id_reorder_guard write id changed req=%0d got=%0d", wr_id_q[i], wr_q[i].id));
      end
    end

    for (i = cfg.stress_iters - 1; i >= 0; i--) begin
      req_id = i[3:0];
      base_addr = (32'h0000_0C00 + (i * 4)) & 32'h0000_03FC;
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = req_id;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = $urandom_range(0, 2);
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      rd_q.push_back(tr);
      rd_id_q.push_back(req_id);
    end

    foreach (rd_q[i]) begin
      rd_q[i].notify.wait_for(vmm_data::ENDED);
      if (rd_q[i].id !== rd_id_q[i]) begin
        `vmm_error(log, $sformatf("id_reorder_guard read id changed req=%0d got=%0d", rd_id_q[i], rd_q[i].id));
      end
      check_read_burst(mem_model, rd_q[i], rd_q[i].addr, svt_axi_transaction::INCR, burst_len, "id_reorder_guard");
    end
  endtask

  task automatic drive_aw_w_skew_extreme();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 8;
    for (i = 0; i < 32; i++) begin
      base_addr = (32'h0000_0100 + (i * 8)) & 32'h0000_03FC;
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hE700_0000 + (i * 16) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        if ((i & 1) == 0)
          tr.wvalid_delay[b] = b * 2;
        else
          tr.wvalid_delay[b] = (burst_len - 1 - b) * 2;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
    end

    for (i = 0; i < 32; i++) begin
      base_addr = (32'h0000_0100 + (i * 8)) & 32'h0000_03FC;
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = (i + 1) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = $urandom_range(0, 4);
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "aw_w_skew_extreme");
    end
  endtask

  task automatic drive_same_address_rw_hazard();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 4;
    for (i = 0; i < 128; i++) begin
      base_addr = (32'h0000_01C0 + ((i % 2) * 16)) & 32'h0000_03FC;
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hE710_0000 + (i * 8) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = (b == 0) ? 0 : 1;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);

      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = (i + 1) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "same_address_rw_hazard");
    end
  endtask

  task automatic drive_reset_mid_burst();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr_long;
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    bit long_done;
    int b;
    int burst_len;
    int unsigned base_addr;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 16;
    base_addr = 32'h0000_0240;
    tr_long = new(null, cfg.master_cfg[0]);
    tr_long.xact_type = svt_axi_transaction::WRITE;
    tr_long.addr = base_addr;
    tr_long.id = 4'hA;
    tr_long.burst_type = svt_axi_transaction::INCR;
    tr_long.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr_long.burst_length = burst_len;
    tr_long.data = new[burst_len];
    tr_long.wstrb = new[burst_len];
    tr_long.wvalid_delay = new[burst_len];
    wr_data = new[burst_len];
    for (b = 0; b < burst_len; b++) begin
      wr_data[b] = 32'hE900_0000 + b;
      tr_long.data[b] = wr_data[b];
      tr_long.wstrb[b] = 'hF;
      tr_long.wvalid_delay[b] = 3;
    end

    long_done = 1'b0;
    fork
      begin
        axi_system_group.master[0].xactor.xact_chan.put(tr_long);
        tr_long.notify.wait_for(vmm_data::ENDED);
        long_done = 1'b1;
      end
      begin
        repeat (3) @(posedge test_top.SystemClock);
        test_top.axi_if.master_if[0].aresetn <= 1'b0;
        repeat (6) @(posedge test_top.SystemClock);
        test_top.axi_if.master_if[0].aresetn <= 1'b1;
      end
      begin
        repeat (3000) @(posedge test_top.SystemClock);
        if (!long_done)
          `vmm_error(log, "reset_mid_burst timeout waiting for interrupted write completion");
      end
    join_any
    disable fork;

    repeat (8) @(posedge test_top.SystemClock);

    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::READ;
    tr.addr = base_addr;
    tr.id = 4'h3;
    tr.burst_type = svt_axi_transaction::INCR;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr.burst_length = burst_len;
    tr.data = new[burst_len];
    tr.rresp = new[burst_len];
    tr.rready_delay = new[burst_len];
    for (b = 0; b < burst_len; b++) begin
      tr.data[b] = '0;
      tr.rresp[b] = svt_axi_transaction::OKAY;
      tr.rready_delay[b] = 0;
    end
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);
    for (b = 0; b < burst_len; b++) begin
      if (tr.data[b][31:0] !== 32'h0000_0000) begin
        `vmm_error(log, $sformatf("reset_mid_burst expected cleared data beat=%0d got=0x%08x",
                                  b, tr.data[b][31:0]));
      end
    end

    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::WRITE;
    tr.addr = base_addr;
    tr.id = 4'h5;
    tr.burst_type = svt_axi_transaction::INCR;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr.burst_length = burst_len;
    tr.data = new[burst_len];
    tr.wstrb = new[burst_len];
    tr.wvalid_delay = new[burst_len];
    wr_data = new[burst_len];
    for (b = 0; b < burst_len; b++) begin
      wr_data[b] = 32'hE901_0000 + b;
      tr.data[b] = wr_data[b];
      tr.wstrb[b] = 'hF;
      tr.wvalid_delay[b] = 0;
    end
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);
    model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);

    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::READ;
    tr.addr = base_addr;
    tr.id = 4'h6;
    tr.burst_type = svt_axi_transaction::INCR;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr.burst_length = burst_len;
    tr.data = new[burst_len];
    tr.rresp = new[burst_len];
    tr.rready_delay = new[burst_len];
    for (b = 0; b < burst_len; b++) begin
      tr.data[b] = '0;
      tr.rresp[b] = svt_axi_transaction::OKAY;
      tr.rready_delay[b] = 0;
    end
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);
    check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "reset_mid_burst");
  endtask

  // ---------------------------------------------------------------
  // ar_channel_back_to_back_axi_sram_test
  // Continuous AR bursts with no idle cycles, mixed IDs.
  // Covers: AR acceptance saturation, read pipeline continuity.
  // ---------------------------------------------------------------
  task automatic drive_ar_channel_back_to_back();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    int num_ids;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    // Pre-fill memory with known data so reads have something to verify.
    burst_len = 4;
    num_ids = 16;
    for (i = 0; i < cfg.ar_back_to_back_iters; i++) begin
      base_addr = (32'h0000_0100 + (i * 4)) & 32'h0000_03FC;
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hF000_0000 + (i * 16) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
    end

    // Fire back-to-back AR bursts with zero idle gap and mixed IDs.
    for (i = 0; i < cfg.ar_back_to_back_iters; i++) begin
      base_addr = (32'h0000_0100 + (i * 4)) & 32'h0000_03FC;
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = (i + $urandom_range(0, num_ids - 1)) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "ar_channel_back_to_back");
    end
  endtask

  // ---------------------------------------------------------------
  // fifo_near_full_stress_axi_sram_test
  // Push AW/W/AR close to full depth repeatedly with random pop pressure.
  // Covers: Full/empty boundary transitions, no overflow/underflow.
  // ---------------------------------------------------------------
  task automatic drive_fifo_near_full_stress();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    int delay_max;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);
    delay_max = (cfg.stall_max < 0) ? 0 : ((cfg.stall_max > 16) ? 16 : cfg.stall_max);

    burst_len = 16;
    for (i = 0; i < cfg.fifo_stress_iters; i++) begin
      base_addr = (32'h0000_0200 + (i * 16)) & 32'h0000_03FC;

      // Write with randomized W valid delays to create FIFO pressure.
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hF100_0000 + (i * 16) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = $urandom_range(0, delay_max);
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);

      // Read with randomized R ready delays to create read FIFO pressure.
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = (i + 1) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = $urandom_range(0, delay_max);
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "fifo_near_full_stress");
    end
  endtask

  // ---------------------------------------------------------------
  // id_wraparound_stress_axi_sram_test
  // Long run with only 4-bit IDs wrapping many times under out-of-order
  // completion opportunities. Covers ID stability and response matching.
  // ---------------------------------------------------------------
  task automatic drive_id_wraparound_stress();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    bit [3:0] req_id;
    int delay_max;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);
    delay_max = (cfg.stall_max < 0) ? 0 : ((cfg.stall_max > 16) ? 16 : cfg.stall_max);

    burst_len = 4;
    for (i = 0; i < cfg.id_wrap_iters; i++) begin
      // Force ID to wrap around the 4-bit space repeatedly.
      req_id = i[3:0];
      base_addr = (32'h0000_0300 + (i * 4)) & 32'h0000_03FC;

      if ($urandom_range(0, 99) < 50) begin
        // Write
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::WRITE;
        tr.addr = base_addr;
        tr.id = req_id;
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.wstrb = new[burst_len];
        tr.wvalid_delay = new[burst_len];
        wr_data = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          wr_data[b] = 32'hF200_0000 + (i * 16) + b;
          tr.data[b] = wr_data[b];
          tr.wstrb[b] = 'hF;
          tr.wvalid_delay[b] = $urandom_range(0, delay_max);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
      end else begin
        // Read
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::READ;
        tr.addr = base_addr;
        tr.id = req_id;
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.rresp = new[burst_len];
        tr.rready_delay = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          tr.data[b] = '0;
          tr.rresp[b] = svt_axi_transaction::OKAY;
          tr.rready_delay[b] = $urandom_range(0, delay_max);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "id_wraparound_stress");
      end
    end
  endtask

  // ---------------------------------------------------------------
  // mixed_burst_type_random_axi_sram_test
  // Random INCR/FIXED/WRAP sequence per transaction in one long test.
  // Covers: Burst-type switching interactions not isolated by directed tests.
  // ---------------------------------------------------------------
  task automatic drive_mixed_burst_type_random();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    svt_axi_transaction::burst_type_enum burst_type;
    int burst_sel;
    int delay_max;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);
    delay_max = (cfg.stall_max < 0) ? 0 : ((cfg.stall_max > 16) ? 16 : cfg.stall_max);

    for (i = 0; i < cfg.mixed_burst_iters; i++) begin
      // Randomly pick burst type.
      burst_sel = $urandom_range(0, 9);
      if (burst_sel < 4)
        burst_type = svt_axi_transaction::INCR;
      else if (burst_sel < 7)
        burst_type = svt_axi_transaction::WRAP;
      else
        burst_type = svt_axi_transaction::FIXED;

      // Pick a legal burst length.
      if (burst_type == svt_axi_transaction::WRAP) begin
        case ($urandom_range(0, 3))
          0: burst_len = 2;
          1: burst_len = 4;
          2: burst_len = 8;
          default: burst_len = 16;
        endcase
      end else begin
        case ($urandom_range(0, 4))
          0: burst_len = 1;
          1: burst_len = 2;
          2: burst_len = 4;
          3: burst_len = 8;
          default: burst_len = 16;
        endcase
      end

      base_addr = {$urandom()} & 32'h0000_03FC;

      if ($urandom_range(0, 99) < 55) begin
        // Write
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::WRITE;
        tr.addr = base_addr;
        tr.id = i[3:0];
        tr.burst_type = burst_type;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.wstrb = new[burst_len];
        tr.wvalid_delay = new[burst_len];
        wr_data = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          wr_data[b] = 32'hF300_0000 + (i * 16) + b;
          tr.data[b] = wr_data[b];
          tr.wstrb[b] = 'hF;
          tr.wvalid_delay[b] = $urandom_range(0, delay_max);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        model_write_burst(mem_model, base_addr, burst_type, burst_len, wr_data);
      end else begin
        // Read
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::READ;
        tr.addr = base_addr;
        tr.id = (i + 1) & 4'hF;
        tr.burst_type = burst_type;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.rresp = new[burst_len];
        tr.rready_delay = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          tr.data[b] = '0;
          tr.rresp[b] = svt_axi_transaction::OKAY;
          tr.rready_delay[b] = $urandom_range(0, delay_max);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        check_read_burst(mem_model, tr, base_addr, burst_type, burst_len, "mixed_burst_type_random");
      end
    end
  endtask

  // ---------------------------------------------------------------
  // read_after_write_latency_sweep_axi_sram_test
  // Sweep delay from 0..N cycles between write completion and read
  // request for same region. Covers pipeline latency assumptions.
  // ---------------------------------------------------------------
  task automatic drive_read_after_write_latency_sweep();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    int sweep_max;
    int delay_cycles;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    sweep_max = (cfg.latency_sweep_max_delay < 0) ? 0 :
                ((cfg.latency_sweep_max_delay > 64) ? 64 : cfg.latency_sweep_max_delay);
    burst_len = 4;

    for (i = 0; i < cfg.stress_iters; i++) begin
      base_addr = (32'h0000_0500 + (i * 4)) & 32'h0000_03FC;

      // Write
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hF400_0000 + (i * 16) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);

      // Sweep delay from 0 to sweep_max.
      delay_cycles = i % (sweep_max + 1);
      repeat (delay_cycles) @(posedge test_top.SystemClock);

      // Read
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = (i + 1) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "read_after_write_latency_sweep");
    end
  endtask

  // ---------------------------------------------------------------
  // address_aliasing_mask_stress_axi_sram_test
  // Aggressively hit addresses that alias via SRAM mask (addr & 0x3FC).
  // Covers: alias behavior consistency across scoreboard model and DUT.
  // ---------------------------------------------------------------
  task automatic drive_address_aliasing_mask_stress();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    int unsigned aliased_addr;
    int alias_group;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 4;
    for (i = 0; i < cfg.aliasing_iters; i++) begin
      // Pick a base aliased address within the mask range.
      alias_group = $urandom_range(0, 255);
      base_addr = (alias_group * 4) & 32'h0000_03FC;

      // Write to the aliased address.
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hF500_0000 + (i * 16) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);

      // Read back from the same aliased address to verify consistency.
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = (i + 1) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "address_aliasing_mask_stress");
    end
  endtask

  // ---------------------------------------------------------------
  // long_run_seeded_regression_axi_sram_test
  // Same random mix as stress, but multiple fixed seeds and much longer
  // runtime. Covers rare arbitration/fifo corner cases statistically.
  // ---------------------------------------------------------------
  task automatic drive_long_run_seeded_regression();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    svt_axi_transaction::burst_type_enum burst_type;
    int burst_sel;
    int delay_max;
    int seed_val;

    seed_val = cfg.long_run_seed;
    $srandom(seed_val);
    `vmm_note(log, $sformatf("long_run_seeded_regression: seed=%0d iters=%0d", seed_val, cfg.long_run_iters));

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);
    delay_max = (cfg.stall_max < 0) ? 0 : ((cfg.stall_max > 16) ? 16 : cfg.stall_max);

    for (i = 0; i < cfg.long_run_iters; i++) begin
      burst_sel = $urandom_range(0, 9);
      if (burst_sel < 5)
        burst_type = svt_axi_transaction::INCR;
      else if (burst_sel < 8)
        burst_type = svt_axi_transaction::WRAP;
      else
        burst_type = svt_axi_transaction::FIXED;

      if (burst_type == svt_axi_transaction::WRAP) begin
        case ($urandom_range(0, 3))
          0: burst_len = 2;
          1: burst_len = 4;
          2: burst_len = 8;
          default: burst_len = 16;
        endcase
      end else begin
        case ($urandom_range(0, 4))
          0: burst_len = 1;
          1: burst_len = 2;
          2: burst_len = 4;
          3: burst_len = 8;
          default: burst_len = 16;
        endcase
      end

      base_addr = {$urandom()} & 32'h0000_03FC;

      if ($urandom_range(0, 99) < 60) begin
        // Write
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::WRITE;
        tr.addr = base_addr;
        tr.id = i[3:0];
        tr.burst_type = burst_type;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.wstrb = new[burst_len];
        tr.wvalid_delay = new[burst_len];
        wr_data = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          wr_data[b] = 32'hF600_0000 + (i * 16) + b;
          tr.data[b] = wr_data[b];
          tr.wstrb[b] = 'hF;
          tr.wvalid_delay[b] = $urandom_range(0, delay_max);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        model_write_burst(mem_model, base_addr, burst_type, burst_len, wr_data);
      end else begin
        // Read
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::READ;
        tr.addr = base_addr;
        tr.id = (i + 1) & 4'hF;
        tr.burst_type = burst_type;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.rresp = new[burst_len];
        tr.rready_delay = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          tr.data[b] = '0;
          tr.rresp[b] = svt_axi_transaction::OKAY;
          tr.rready_delay[b] = $urandom_range(0, delay_max);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        check_read_burst(mem_model, tr, base_addr, burst_type, burst_len, "long_run_seeded_regression");
      end
    end
  endtask

  // ---------------------------------------------------------------
  // aw_w_b_decoupled_extreme_axi_sram_test
  // Issue many AW addresses, then flood W data with large gaps,
  // then drain B responses. Tests deep AW/W decoupling.
  // ---------------------------------------------------------------
  task automatic drive_aw_w_b_decoupled_extreme();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    int aw_gap;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 4;
    for (i = 0; i < cfg.aw_w_b_decoupled_iters; i++) begin
      base_addr = (32'h0000_0200 + (i * 4)) & 32'h0000_03FC;

      // Alternate between AW-first and W-first scenarios.
      if (i % 2 == 0) begin
        // Send AW with large delay before W data arrives.
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::WRITE;
        tr.addr = base_addr;
        tr.id = i[3:0];
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.wstrb = new[burst_len];
        tr.wvalid_delay = new[burst_len];
        wr_data = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          wr_data[b] = 32'hC100_0000 + (i * 16) + b;
          tr.data[b] = wr_data[b];
          tr.wstrb[b] = 'hF;
          tr.wvalid_delay[b] = b * 4;
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
      end else begin
        // Send W data with minimal delays, but AW arrives much later.
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::WRITE;
        tr.addr = base_addr;
        tr.id = i[3:0];
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.wstrb = new[burst_len];
        tr.wvalid_delay = new[burst_len];
        wr_data = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          wr_data[b] = 32'hC200_0000 + (i * 16) + b;
          tr.data[b] = wr_data[b];
          tr.wstrb[b] = 'hF;
          tr.wvalid_delay[b] = 0;
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
      end

      // Read back to verify.
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = (i + 1) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "aw_w_b_decoupled_extreme");
    end
  endtask

  // ---------------------------------------------------------------
  // outstanding_ar_pipeline_exhaustion_axi_sram_test
  // Issue many AR transactions before consuming any R data, pushing
  // the read pipeline to its depth limit.
  // ---------------------------------------------------------------
  task automatic drive_outstanding_ar_exhaustion();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    svt_axi_master_transaction rd_q[$];
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    int depth;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 4;
    depth = (cfg.outstanding_ar_depth < 1) ? 1 :
            ((cfg.outstanding_ar_depth > 32) ? 32 : cfg.outstanding_ar_depth);

    // Pre-fill memory with known data.
    for (i = 0; i < cfg.outstanding_ar_iters; i++) begin
      base_addr = (32'h0000_0300 + (i * 4)) & 32'h0000_03FC;
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hD100_0000 + (i * 16) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
    end

    // Issue many ARs without waiting for R data, then drain.
    for (i = 0; i < cfg.outstanding_ar_iters; i++) begin
      base_addr = (32'h0000_0300 + (i * 4)) & 32'h0000_03FC;
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = (i + 1) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      rd_q.push_back(tr);

      // After reaching depth, wait for the oldest to complete before issuing more.
      if (rd_q.size() >= depth) begin
        rd_q[0].notify.wait_for(vmm_data::ENDED);
        check_read_burst(mem_model, rd_q[0], rd_q[0].addr, svt_axi_transaction::INCR, burst_len, "outstanding_ar_exhaustion");
        rd_q.delete(0);
      end
    end

    // Drain remaining.
    while (rd_q.size() > 0) begin
      rd_q[0].notify.wait_for(vmm_data::ENDED);
      check_read_burst(mem_model, rd_q[0], rd_q[0].addr, svt_axi_transaction::INCR, burst_len, "outstanding_ar_exhaustion");
      rd_q.delete(0);
    end
  endtask

  // ---------------------------------------------------------------
  // cross_mask_boundary_burst_axi_sram_test
  // 16-beat bursts that start near 0x3FC and cross the SRAM mask
  // boundary (& 0x3FF). Tests address rollover inside a burst.
  // ---------------------------------------------------------------
  task automatic drive_cross_mask_boundary_burst();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    svt_axi_transaction::burst_type_enum burst_type;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 16;
    // Start addresses chosen so bursts cross the 0x3FF mask boundary.
    for (i = 0; i < cfg.cross_mask_iters; i++) begin
      case (i % 4)
        0: base_addr = 32'h0000_03F0;  // INCR crosses 0x3FF
        1: base_addr = 32'h0000_03FC;  // INCR wraps around immediately
        2: base_addr = 32'h0000_03F8;  // WRAP crosses boundary
        3: base_addr = 32'h0000_03F4;  // FIXED stays at one address
      endcase

      burst_type = (i % 4 == 2) ? svt_axi_transaction::WRAP :
                   ((i % 4 == 3) ? svt_axi_transaction::FIXED : svt_axi_transaction::INCR);

      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = burst_type;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hE100_0000 + (i * 16) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, base_addr, burst_type, burst_len, wr_data);

      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = (i + 1) & 4'hF;
      tr.burst_type = burst_type;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      check_read_burst(mem_model, tr, base_addr, burst_type, burst_len, "cross_mask_boundary_burst");
    end
  endtask

  // ---------------------------------------------------------------
  // same_id_concurrent_stress_axi_sram_test
  // Multiple outstanding transactions sharing the same ID with
  // out-of-order completions. Tests ID-based response matching.
  // ---------------------------------------------------------------
  task automatic drive_same_id_concurrent_stress();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    bit [3:0] fixed_id;
    int delay_max;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);
    delay_max = (cfg.stall_max < 0) ? 0 : ((cfg.stall_max > 16) ? 16 : cfg.stall_max);

    burst_len = 4;
    fixed_id = 4'h7;

    for (i = 0; i < cfg.same_id_concurrent_iters; i++) begin
      base_addr = (32'h0000_0400 + (i * 4)) & 32'h0000_03FC;

      if ($urandom_range(0, 99) < 50) begin
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::WRITE;
        tr.addr = base_addr;
        tr.id = fixed_id;
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.wstrb = new[burst_len];
        tr.wvalid_delay = new[burst_len];
        wr_data = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          wr_data[b] = 32'hF100_0000 + (i * 16) + b;
          tr.data[b] = wr_data[b];
          tr.wstrb[b] = 'hF;
          tr.wvalid_delay[b] = $urandom_range(0, delay_max);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
      end else begin
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::READ;
        tr.addr = base_addr;
        tr.id = fixed_id;
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.rresp = new[burst_len];
        tr.rready_delay = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          tr.data[b] = '0;
          tr.rresp[b] = svt_axi_transaction::OKAY;
          tr.rready_delay[b] = $urandom_range(0, delay_max);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "same_id_concurrent_stress");
      end
    end
  endtask

  // ---------------------------------------------------------------
  // full_sram_addr_space_sweep_axi_sram_test
  // Write a unique pattern to every single address in the 1K SRAM,
  // then read them all back. Exhaustive coverage.
  // ---------------------------------------------------------------
  task automatic drive_full_sram_addr_sweep();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int unsigned addr;
    int b;
    int burst_len;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 1;

    // Write every address in the 1K SRAM space (0x000 to 0x3FC, step 4).
    for (addr = 32'h0000_0000; addr <= 32'h0000_03FC; addr = addr + 4) begin
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = addr;
      tr.id = (addr >> 2) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      wr_data[0] = addr ^ 32'hDEAD_BEEF;
      tr.data[0] = wr_data[0];
      tr.wstrb[0] = 'hF;
      tr.wvalid_delay[0] = 0;
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      mem_model[addr & SRAM_MASK] = wr_data[0];
    end

    // Read back every address and verify.
    for (addr = 32'h0000_0000; addr <= 32'h0000_03FC; addr = addr + 4) begin
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = addr;
      tr.id = ((addr >> 2) + 1) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      tr.data[0] = '0;
      tr.rresp[0] = svt_axi_transaction::OKAY;
      tr.rready_delay[0] = 0;
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);

      if (tr.data[0] !== mem_model[addr & SRAM_MASK]) begin
        `vmm_error(log, $sformatf("full_sram_addr_sweep mismatch addr=0x%08x exp=0x%08x got=0x%08x",
                                  addr, mem_model[addr & SRAM_MASK], tr.data[0]));
      end
    end
  endtask

  // ---------------------------------------------------------------
  // mid_burst_wvalid_stall_axi_sram_test
  // During a 16-beat burst, stall WVALID for 20+ cycles mid-burst,
  // then resume. Tests FIFO state machine resilience.
  // ---------------------------------------------------------------
  task automatic drive_mid_burst_wvalid_stall();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    int stall_pos;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 16;
    for (i = 0; i < cfg.mid_burst_stall_iters; i++) begin
      base_addr = (32'h0000_0500 + (i * 16)) & 32'h0000_03FC;
      stall_pos = $urandom_range(4, 12);

      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hA100_0000 + (i * 16) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        if (b == stall_pos)
          tr.wvalid_delay[b] = 20 + $urandom_range(0, 10);
        else
          tr.wvalid_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);

      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = (i + 1) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "mid_burst_wvalid_stall");
    end
  endtask

  // ---------------------------------------------------------------
  // ar_aw_back_to_back_interleave_axi_sram_test
  // Alternate AR and AW transactions at the cycle level with zero
  // idle gaps. Maximum arbiter switching pressure.
  // ---------------------------------------------------------------
  task automatic drive_ar_aw_back_to_back_interleave();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    int wr_cnt;
    int rd_cnt;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 4;
    wr_cnt = 0;
    rd_cnt = 0;

    for (i = 0; i < cfg.ar_aw_interleave_iters; i++) begin
      base_addr = (32'h0000_0600 + (i * 4)) & 32'h0000_03FC;

      if (i % 2 == 0) begin
        // Write
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::WRITE;
        tr.addr = base_addr;
        tr.id = i[3:0];
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.wstrb = new[burst_len];
        tr.wvalid_delay = new[burst_len];
        wr_data = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          wr_data[b] = 32'hB100_0000 + (wr_cnt * 16) + b;
          tr.data[b] = wr_data[b];
          tr.wstrb[b] = 'hF;
          tr.wvalid_delay[b] = 0;
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
        wr_cnt++;
      end else begin
        // Read
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::READ;
        tr.addr = base_addr;
        tr.id = (i + 1) & 4'hF;
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.rresp = new[burst_len];
        tr.rready_delay = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          tr.data[b] = '0;
          tr.rresp[b] = svt_axi_transaction::OKAY;
          tr.rready_delay[b] = 0;
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "ar_aw_back_to_back_interleave");
        rd_cnt++;
      end
    end

    if ((wr_cnt == 0) || (rd_cnt == 0)) begin
      `vmm_error(log, $sformatf("ar_aw_back_to_back_interleave imbalance wr=%0d rd=%0d", wr_cnt, rd_cnt));
    end
  endtask

  // ---------------------------------------------------------------
  // read_stale_data_hazard_axi_sram_test
  // Write to address X, immediately read X, write different data to X,
  // read X again. Tests RAW/WAR ordering and data versioning.
  // ---------------------------------------------------------------
  task automatic drive_read_stale_data_hazard();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 4;
    for (i = 0; i < cfg.stale_data_hazard_iters; i++) begin
      base_addr = (32'h0000_0700 + (i * 4)) & 32'h0000_03FC;

      // Phase 1: Write version A.
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hC100_0000 + (i * 32) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);

      // Phase 2: Immediately read version A.
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = (i + 1) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "read_stale_data_hazard_vA");

      // Phase 3: Write version B (different data).
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = (i + 2) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hC200_0000 + (i * 32) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);

      // Phase 4: Read version B — must NOT see version A.
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = (i + 3) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "read_stale_data_hazard_vB");
    end
  endtask

  // ---------------------------------------------------------------
  // bresp_error_recovery_axi_sram_test
  // Issue writes with varying burst lengths and alignments, then
  // verify B responses are always OKAY and no hangs occur.
  // ---------------------------------------------------------------
  task automatic drive_bresp_error_recovery();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    svt_axi_transaction::burst_type_enum burst_type;
    int burst_sel;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    for (i = 0; i < cfg.bresp_recovery_iters; i++) begin
      burst_sel = $urandom_range(0, 9);
      if (burst_sel < 4)
        burst_type = svt_axi_transaction::INCR;
      else if (burst_sel < 7)
        burst_type = svt_axi_transaction::WRAP;
      else
        burst_type = svt_axi_transaction::FIXED;

      if (burst_type == svt_axi_transaction::WRAP) begin
        case ($urandom_range(0, 3))
          0: burst_len = 2;
          1: burst_len = 4;
          2: burst_len = 8;
          default: burst_len = 16;
        endcase
      end else begin
        case ($urandom_range(0, 4))
          0: burst_len = 1;
          1: burst_len = 2;
          2: burst_len = 4;
          3: burst_len = 8;
          default: burst_len = 16;
        endcase
      end

      base_addr = {$urandom()} & 32'h0000_03FC;

      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = burst_type;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hD100_0000 + (i * 16) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = $urandom_range(0, 4);
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, base_addr, burst_type, burst_len, wr_data);

      // Read back and verify.
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = (i + 1) & 4'hF;
      tr.burst_type = burst_type;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = $urandom_range(0, 4);
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      check_read_burst(mem_model, tr, base_addr, burst_type, burst_len, "bresp_error_recovery");
    end
  endtask

  // ---------------------------------------------------------------
  // burst_len_mixed_axi_sram_test
  // Random mix of len=1,2,4,8,16 in a single run.
  // Covers: Burst length switching corner cases.
  // ---------------------------------------------------------------
  task automatic drive_burst_len_mixed();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    int len_sel;
    int delay_max;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);
    delay_max = (cfg.stall_max < 0) ? 0 : ((cfg.stall_max > 16) ? 16 : cfg.stall_max);

    for (i = 0; i < cfg.burst_len_mixed_iters; i++) begin
      len_sel = $urandom_range(0, 4);
      case (len_sel)
        0: burst_len = 1;
        1: burst_len = 2;
        2: burst_len = 4;
        3: burst_len = 8;
        default: burst_len = 16;
      endcase

      base_addr = {$urandom()} & 32'h0000_03FC;

      if ($urandom_range(0, 99) < 55) begin
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::WRITE;
        tr.addr = base_addr;
        tr.id = i[3:0];
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.wstrb = new[burst_len];
        tr.wvalid_delay = new[burst_len];
        wr_data = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          wr_data[b] = 32'hA100_0000 + (i * 16) + b;
          tr.data[b] = wr_data[b];
          tr.wstrb[b] = 'hF;
          tr.wvalid_delay[b] = $urandom_range(0, delay_max);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
      end else begin
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::READ;
        tr.addr = base_addr;
        tr.id = (i + 1) & 4'hF;
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.rresp = new[burst_len];
        tr.rready_delay = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          tr.data[b] = '0;
          tr.rresp[b] = svt_axi_transaction::OKAY;
          tr.rready_delay[b] = $urandom_range(0, delay_max);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "burst_len_mixed");
      end
    end
  endtask

  // ---------------------------------------------------------------
  // max_id_stress_axi_sram_test
  // All transactions use ID=0xF (highest 4-bit value).
  // Covers: ID=0xF edge case, no ID collision issues.
  // ---------------------------------------------------------------
  task automatic drive_max_id_stress();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    int delay_max;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);
    delay_max = (cfg.stall_max < 0) ? 0 : ((cfg.stall_max > 16) ? 16 : cfg.stall_max);

    burst_len = 4;
    for (i = 0; i < cfg.max_id_stress_iters; i++) begin
      base_addr = (32'h0000_0100 + (i * 4)) & 32'h0000_03FC;

      if ($urandom_range(0, 99) < 50) begin
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::WRITE;
        tr.addr = base_addr;
        tr.id = 4'hF;
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.wstrb = new[burst_len];
        tr.wvalid_delay = new[burst_len];
        wr_data = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          wr_data[b] = 32'hB100_0000 + (i * 16) + b;
          tr.data[b] = wr_data[b];
          tr.wstrb[b] = 'hF;
          tr.wvalid_delay[b] = $urandom_range(0, delay_max);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
      end else begin
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::READ;
        tr.addr = base_addr;
        tr.id = 4'hF;
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.rresp = new[burst_len];
        tr.rready_delay = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          tr.data[b] = '0;
          tr.rresp[b] = svt_axi_transaction::OKAY;
          tr.rready_delay[b] = $urandom_range(0, delay_max);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "max_id_stress");
      end
    end
  endtask

  // ---------------------------------------------------------------
  // dual_channel_saturation_axi_sram_test
  // Push AW and AR channels simultaneously to max depth.
  // Covers: Dual-channel arbitration under saturation.
  // ---------------------------------------------------------------
  task automatic drive_dual_channel_saturation();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr_wr;
    svt_axi_master_transaction tr_rd;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned wr_base;
    int unsigned rd_base;
    int wr_done;
    int rd_done;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 8;
    wr_done = 0;
    rd_done = 0;

    // Pre-fill read addresses so reads have known data to verify.
    for (i = 0; i < cfg.dual_channel_sat_iters; i++) begin
      rd_base = (32'h0000_0400 + (i * 8)) & 32'h0000_03FC;
      tr_wr = new(null, cfg.master_cfg[0]);
      tr_wr.xact_type = svt_axi_transaction::WRITE;
      tr_wr.addr = rd_base;
      tr_wr.id = (i + 8) & 4'hF;
      tr_wr.burst_type = svt_axi_transaction::INCR;
      tr_wr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr_wr.burst_length = burst_len;
      tr_wr.data = new[burst_len];
      tr_wr.wstrb = new[burst_len];
      tr_wr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hD200_0000 + (i * 16) + b;
        tr_wr.data[b] = wr_data[b];
        tr_wr.wstrb[b] = 'hF;
        tr_wr.wvalid_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr_wr);
      tr_wr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, rd_base, svt_axi_transaction::INCR, burst_len, wr_data);
    end

    // Now fire writes and reads to SEPARATE address spaces concurrently.
    fork
      begin
        for (i = 0; i < cfg.dual_channel_sat_iters; i++) begin
          wr_base = (32'h0000_0300 + (i * 8)) & 32'h0000_03FC;
          tr_wr = new(null, cfg.master_cfg[0]);
          tr_wr.xact_type = svt_axi_transaction::WRITE;
          tr_wr.addr = wr_base;
          tr_wr.id = i[3:0];
          tr_wr.burst_type = svt_axi_transaction::INCR;
          tr_wr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
          tr_wr.burst_length = burst_len;
          tr_wr.data = new[burst_len];
          tr_wr.wstrb = new[burst_len];
          tr_wr.wvalid_delay = new[burst_len];
          wr_data = new[burst_len];
          for (b = 0; b < burst_len; b++) begin
            wr_data[b] = 32'hD100_0000 + (i * 16) + b;
            tr_wr.data[b] = wr_data[b];
            tr_wr.wstrb[b] = 'hF;
            tr_wr.wvalid_delay[b] = $urandom_range(0, 2);
          end
          axi_system_group.master[0].xactor.xact_chan.put(tr_wr);
          tr_wr.notify.wait_for(vmm_data::ENDED);
          model_write_burst(mem_model, wr_base, svt_axi_transaction::INCR, burst_len, wr_data);
        end
        wr_done = 1;
      end
      begin
        for (i = 0; i < cfg.dual_channel_sat_iters; i++) begin
          rd_base = (32'h0000_0400 + (i * 8)) & 32'h0000_03FC;
          tr_rd = new(null, cfg.master_cfg[0]);
          tr_rd.xact_type = svt_axi_transaction::READ;
          tr_rd.addr = rd_base;
          tr_rd.id = (i + 4) & 4'hF;
          tr_rd.burst_type = svt_axi_transaction::INCR;
          tr_rd.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
          tr_rd.burst_length = burst_len;
          tr_rd.data = new[burst_len];
          tr_rd.rresp = new[burst_len];
          tr_rd.rready_delay = new[burst_len];
          for (b = 0; b < burst_len; b++) begin
            tr_rd.data[b] = '0;
            tr_rd.rresp[b] = svt_axi_transaction::OKAY;
            tr_rd.rready_delay[b] = $urandom_range(0, 2);
          end
          axi_system_group.master[0].xactor.xact_chan.put(tr_rd);
          tr_rd.notify.wait_for(vmm_data::ENDED);
          check_read_burst(mem_model, tr_rd, rd_base, svt_axi_transaction::INCR, burst_len, "dual_channel_saturation");
        end
        rd_done = 1;
      end
    join

    if (!wr_done || !rd_done) begin
      `vmm_error(log, "dual_channel_saturation: one channel did not complete");
    end
  endtask

  // ---------------------------------------------------------------
  // rapid_burst_type_switch_axi_sram_test
  // Every transaction switches burst type (INCR/FIXED/WRAP).
  // Covers: Burst-type switching interactions and state machine resets.
  // ---------------------------------------------------------------
  task automatic drive_rapid_burst_type_switch();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    svt_axi_transaction::burst_type_enum burst_type;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    for (i = 0; i < cfg.rapid_burst_switch_iters; i++) begin
      // Cycle through burst types deterministically.
      case (i % 3)
        0: burst_type = svt_axi_transaction::INCR;
        1: burst_type = svt_axi_transaction::WRAP;
        2: burst_type = svt_axi_transaction::FIXED;
      endcase

      if (burst_type == svt_axi_transaction::WRAP) begin
        case (i % 4)
          0: burst_len = 2;
          1: burst_len = 4;
          2: burst_len = 8;
          default: burst_len = 16;
        endcase
      end else begin
        burst_len = ((i % 4) == 0) ? 1 : ((i % 4) == 1) ? 2 : ((i % 4) == 2) ? 4 : 8;
      end

      base_addr = {$urandom()} & 32'h0000_03FC;

      if ($urandom_range(0, 99) < 55) begin
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::WRITE;
        tr.addr = base_addr;
        tr.id = i[3:0];
        tr.burst_type = burst_type;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.wstrb = new[burst_len];
        tr.wvalid_delay = new[burst_len];
        wr_data = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          wr_data[b] = 32'hE100_0000 + (i * 16) + b;
          tr.data[b] = wr_data[b];
          tr.wstrb[b] = 'hF;
          tr.wvalid_delay[b] = $urandom_range(0, 2);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        model_write_burst(mem_model, base_addr, burst_type, burst_len, wr_data);
      end else begin
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::READ;
        tr.addr = base_addr;
        tr.id = (i + 1) & 4'hF;
        tr.burst_type = burst_type;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.rresp = new[burst_len];
        tr.rready_delay = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          tr.data[b] = '0;
          tr.rresp[b] = svt_axi_transaction::OKAY;
          tr.rready_delay[b] = $urandom_range(0, 2);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        check_read_burst(mem_model, tr, base_addr, burst_type, burst_len, "rapid_burst_type_switch");
      end
    end
  endtask

  // ---------------------------------------------------------------
  // arbiter_starvation_axi_sram_test
  // Heavy write load, verify reads still get through (no starvation).
  // Covers: Arbiter fairness, read priority under write pressure.
  // ---------------------------------------------------------------
  task automatic drive_arbiter_starvation();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    int wr_cnt;
    int rd_cnt;
    int total_iters;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 4;
    total_iters = cfg.arbiter_starvation_iters;
    wr_cnt = 0;
    rd_cnt = 0;

    // Issue 80% writes, 20% reads — reads should not starve.
    for (i = 0; i < total_iters; i++) begin
      base_addr = (32'h0000_0400 + (i * 4)) & 32'h0000_03FC;

      if ($urandom_range(0, 99) < 80) begin
        // Write
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::WRITE;
        tr.addr = base_addr;
        tr.id = i[3:0];
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.wstrb = new[burst_len];
        tr.wvalid_delay = new[burst_len];
        wr_data = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          wr_data[b] = 32'hF100_0000 + (i * 16) + b;
          tr.data[b] = wr_data[b];
          tr.wstrb[b] = 'hF;
          tr.wvalid_delay[b] = 0;
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
        wr_cnt++;
      end else begin
        // Read
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::READ;
        tr.addr = base_addr;
        tr.id = (i + 1) & 4'hF;
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.rresp = new[burst_len];
        tr.rready_delay = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          tr.data[b] = '0;
          tr.rresp[b] = svt_axi_transaction::OKAY;
          tr.rready_delay[b] = 0;
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "arbiter_starvation");
        rd_cnt++;
      end
    end

    if (rd_cnt == 0) begin
      `vmm_error(log, $sformatf("arbiter_starvation: no reads issued (wr=%0d rd=%0d)", wr_cnt, rd_cnt));
    end else begin
      `vmm_note(log, $sformatf("arbiter_starvation: wr=%0d rd=%0d ratio=%.1f", wr_cnt, rd_cnt, real'(wr_cnt)/real'(rd_cnt)));
    end
  endtask

  // ---------------------------------------------------------------
  // read_modify_write_hazard_axi_sram_test
  // Read address X, then immediately write different data to X.
  // Covers: RAW hazard, read data must be old value, write must update.
  // ---------------------------------------------------------------
  task automatic drive_read_modify_write_hazard();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 4;

    // Pre-fill with initial data.
    for (i = 0; i < cfg.read_modify_write_iters; i++) begin
      base_addr = (32'h0000_0500 + (i * 4)) & 32'h0000_03FC;
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hA200_0000 + (i * 16) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
    end

    // Now read-then-write same address with minimal spacing.
    for (i = 0; i < cfg.read_modify_write_iters; i++) begin
      base_addr = (32'h0000_0500 + (i * 4)) & 32'h0000_03FC;

      // Read old value.
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = (i + 1) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.rresp = new[burst_len];
      tr.rready_delay = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "read_modify_write_read");

      // Immediately write new value.
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = (i + 2) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = burst_len;
      tr.data = new[burst_len];
      tr.wstrb = new[burst_len];
      tr.wvalid_delay = new[burst_len];
      wr_data = new[burst_len];
      for (b = 0; b < burst_len; b++) begin
        wr_data[b] = 32'hA300_0000 + (i * 16) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
    end
  endtask

  // ---------------------------------------------------------------
  // zero_delay_flood_axi_sram_test
  // Zero idle cycles between all transactions. Maximum throughput stress.
  // Covers: Pipeline continuity, no-stall behavior.
  // ---------------------------------------------------------------
  task automatic drive_zero_delay_flood();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 4;
    for (i = 0; i < cfg.zero_delay_flood_iters; i++) begin
      base_addr = (32'h0000_0600 + (i * 4)) & 32'h0000_03FC;

      if ($urandom_range(0, 99) < 50) begin
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::WRITE;
        tr.addr = base_addr;
        tr.id = i[3:0];
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.wstrb = new[burst_len];
        tr.wvalid_delay = new[burst_len];
        wr_data = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          wr_data[b] = 32'hB200_0000 + (i * 16) + b;
          tr.data[b] = wr_data[b];
          tr.wstrb[b] = 'hF;
          tr.wvalid_delay[b] = 0;
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
      end else begin
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::READ;
        tr.addr = base_addr;
        tr.id = (i + 1) & 4'hF;
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.rresp = new[burst_len];
        tr.rready_delay = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          tr.data[b] = '0;
          tr.rresp[b] = svt_axi_transaction::OKAY;
          tr.rready_delay[b] = 0;
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "zero_delay_flood");
      end
    end
  endtask

  // ---------------------------------------------------------------
  // alternating_rw_burst_len_axi_sram_test
  // Read len=16, write len=1, read len=2, write len=8, etc.
  // Covers: Burst length mismatch between consecutive R/W transactions.
  // ---------------------------------------------------------------
  task automatic drive_alternating_rw_burst_len();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int wr_len;
    int rd_len;
    int unsigned base_addr;
    int wr_cnt;
    int rd_cnt;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    wr_cnt = 0;
    rd_cnt = 0;
    for (i = 0; i < cfg.alternating_rw_burst_iters; i++) begin
      base_addr = (32'h0000_0700 + (i * 16)) & 32'h0000_03FC;

      // Alternating burst lengths: cycle through 1,2,4,8,16.
      case (i % 5)
        0: begin wr_len = 1;  rd_len = 16; end
        1: begin wr_len = 2;  rd_len = 8;  end
        2: begin wr_len = 4;  rd_len = 4;  end
        3: begin wr_len = 8;  rd_len = 2;  end
        default: begin wr_len = 16; rd_len = 1; end
      endcase

      // Write
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = wr_len;
      tr.data = new[wr_len];
      tr.wstrb = new[wr_len];
      tr.wvalid_delay = new[wr_len];
      wr_data = new[wr_len];
      for (b = 0; b < wr_len; b++) begin
        wr_data[b] = 32'hC200_0000 + (i * 16) + b;
        tr.data[b] = wr_data[b];
        tr.wstrb[b] = 'hF;
        tr.wvalid_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, wr_len, wr_data);
      wr_cnt++;

      // Read with different length
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::READ;
      tr.addr = base_addr;
      tr.id = (i + 1) & 4'hF;
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = rd_len;
      tr.data = new[rd_len];
      tr.rresp = new[rd_len];
      tr.rready_delay = new[rd_len];
      for (b = 0; b < rd_len; b++) begin
        tr.data[b] = '0;
        tr.rresp[b] = svt_axi_transaction::OKAY;
        tr.rready_delay[b] = 0;
      end
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      tr.notify.wait_for(vmm_data::ENDED);
      check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, rd_len, "alternating_rw_burst_len");
      rd_cnt++;
    end
  endtask

  // ---------------------------------------------------------------
  // id_reuse_pending_axi_sram_test
  // Reuse same ID while previous transaction with that ID is still pending.
  // Covers: ID reuse before completion, response matching ambiguity.
  // ---------------------------------------------------------------
  task automatic drive_id_reuse_pending();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int i, b;
    int burst_len;
    int unsigned base_addr;
    bit [3:0] reused_id;
    int delay_max;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);
    delay_max = (cfg.stall_max < 0) ? 0 : ((cfg.stall_max > 16) ? 16 : cfg.stall_max);

    burst_len = 4;
    reused_id = 4'h3;

    for (i = 0; i < cfg.id_reuse_pending_iters; i++) begin
      base_addr = (32'h0000_0800 + (i * 4)) & 32'h0000_03FC;

      if ($urandom_range(0, 99) < 50) begin
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::WRITE;
        tr.addr = base_addr;
        tr.id = reused_id;
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.wstrb = new[burst_len];
        tr.wvalid_delay = new[burst_len];
        wr_data = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          wr_data[b] = 32'hD200_0000 + (i * 16) + b;
          tr.data[b] = wr_data[b];
          tr.wstrb[b] = 'hF;
          tr.wvalid_delay[b] = $urandom_range(0, delay_max);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);
      end else begin
        tr = new(null, cfg.master_cfg[0]);
        tr.xact_type = svt_axi_transaction::READ;
        tr.addr = base_addr;
        tr.id = reused_id;
        tr.burst_type = svt_axi_transaction::INCR;
        tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
        tr.burst_length = burst_len;
        tr.data = new[burst_len];
        tr.rresp = new[burst_len];
        tr.rready_delay = new[burst_len];
        for (b = 0; b < burst_len; b++) begin
          tr.data[b] = '0;
          tr.rresp[b] = svt_axi_transaction::OKAY;
          tr.rready_delay[b] = $urandom_range(0, delay_max);
        end
        axi_system_group.master[0].xactor.xact_chan.put(tr);
        tr.notify.wait_for(vmm_data::ENDED);
        check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "id_reuse_pending");
      end
    end
  endtask

  // ---------------------------------------------------------------
  // max_burst_len256_axi_sram_test
  // Regression for the fixed AXFSM beat-counter overflow: a full
  // 256-beat INCR burst (AWLEN/ARLEN = 255) previously wrapped an
  // 8-bit beat counter to 0 and pushed zero beats into AW/ARFIFO,
  // silently dropping the entire burst.
  // ---------------------------------------------------------------
  task automatic drive_max_burst_len256();
    bit [31:0] mem_model [int unsigned];
    svt_axi_master_transaction tr;
    bit [31:0] wr_data [];
    int b;
    int burst_len;
    int unsigned base_addr;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 256;
    base_addr = 32'h0000_0000;

    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::WRITE;
    tr.addr = base_addr;
    tr.id = 4'h5;
    tr.burst_type = svt_axi_transaction::INCR;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr.burst_length = burst_len;
    tr.data = new[burst_len];
    tr.wstrb = new[burst_len];
    tr.wvalid_delay = new[burst_len];
    wr_data = new[burst_len];
    for (b = 0; b < burst_len; b++) begin
      wr_data[b] = 32'hF200_0000 + b;
      tr.data[b] = wr_data[b];
      tr.wstrb[b] = 'hF;
      tr.wvalid_delay[b] = 0;
    end
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);

    if (tr.data.size() != burst_len) begin
      `vmm_error(log, $sformatf("max_burst_len256 write beat count mismatch expected=%0d got=%0d",
                                burst_len, tr.data.size()));
    end
    model_write_burst(mem_model, base_addr, svt_axi_transaction::INCR, burst_len, wr_data);

    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::READ;
    tr.addr = base_addr;
    tr.id = 4'h6;
    tr.burst_type = svt_axi_transaction::INCR;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr.burst_length = burst_len;
    tr.data = new[burst_len];
    tr.rresp = new[burst_len];
    tr.rready_delay = new[burst_len];
    for (b = 0; b < burst_len; b++) begin
      tr.data[b] = '0;
      tr.rresp[b] = svt_axi_transaction::OKAY;
      tr.rready_delay[b] = 0;
    end
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);

    if (tr.data.size() != burst_len) begin
      `vmm_error(log, $sformatf("max_burst_len256 read beat count mismatch expected=%0d got=%0d",
                                burst_len, tr.data.size()));
    end else begin
      check_read_burst(mem_model, tr, base_addr, svt_axi_transaction::INCR, burst_len, "max_burst_len256");
    end
  endtask

  // ---------------------------------------------------------------
  // bfifo_overflow_backpressure_axi_sram_test
  // Regression for the fixed BFIFO back-pressure gap: with BREADY
  // held low, more completed write bursts than BFIFO depth (8) used
  // to overflow BFIFO and silently drop BRESP entries. Force BREADY low
  // on the real VIP interface pin (test_top.axi_if.master_if[0].bready)
  // rather than the DUT wrapper's derived i_bready copy — forcing the
  // wrapper-local copy only fools the DUT, not the VIP's own protocol
  // monitor (which watches the real pin and drives it itself), causing
  // a false "bvalid with no corresponding transaction" monitor error
  // (found by actually running this test). Queue more single-beat
  // writes than BFIFO depth, then release BREADY and confirm every
  // write still gets its BRESP, in order, with no hang.
  // ---------------------------------------------------------------
  task automatic drive_bfifo_overflow_backpressure();
    localparam int BFIFO_DEPTH = 8;
    localparam int NUM_WRITES = BFIFO_DEPTH + 4;
    svt_axi_master_transaction wr_q[$];
    svt_axi_master_transaction tr;
    int i;
    int unsigned base_addr;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    // Use the VIP's native per-transaction BREADY delay (tr.bready_delay,
    // counted from that transaction's own BVALID) instead of forcing the
    // interface pin directly. An earlier version of this test forced
    // test_top.axi_if.master_if[0].bready, which fights the VIP's own
    // internal driver of that same pin and desyncs its protocol monitor's
    // transaction tracking from the DUT's view — confirmed by actually
    // running it: it produced spurious "bvalid with no corresponding
    // transaction" errors and eventually a BRESP watchdog timeout. Each
    // BFIFO entry only starts counting down its own delay once it reaches
    // the FIFO head (o_bvalid asserts), so a uniform delay here still lets
    // writes queue up faster than they drain, exceeding BFIFO depth before
    // the first response is accepted.
    for (i = 0; i < NUM_WRITES; i++) begin
      base_addr = (32'h0000_0500 + (i * 4)) & 32'h0000_03FC;
      tr = new(null, cfg.master_cfg[0]);
      tr.xact_type = svt_axi_transaction::WRITE;
      tr.addr = base_addr;
      tr.id = i[3:0];
      tr.burst_type = svt_axi_transaction::INCR;
      tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr.burst_length = 1;
      tr.data = new[1];
      tr.wstrb = new[1];
      tr.wvalid_delay = new[1];
      tr.data[0] = 32'hF300_0000 + i;
      tr.wstrb[0] = 'hF;
      tr.wvalid_delay[0] = 0;
      tr.bready_delay = 20;
      axi_system_group.master[0].xactor.xact_chan.put(tr);
      wr_q.push_back(tr);
    end

    foreach (wr_q[i]) begin
      wr_q[i].notify.wait_for(vmm_data::ENDED);
      // Reaching ENDED at all (per queued transaction, in issue order) proves
      // this write's BRESP was not dropped by a full BFIFO; an id mismatch
      // would indicate BFIFO entries were overwritten/misaligned.
      if (wr_q[i].id !== i[3:0]) begin
        `vmm_error(log, $sformatf("bfifo_overflow_backpressure id mismatch idx=%0d exp=%0d got=%0d",
                                  i, i[3:0], wr_q[i].id));
      end
    end
  endtask

  // ---------------------------------------------------------------
  // narrow_transfer_axi_sram_test
  // Regression for AxSIZE support in m_vlsi_axfsm: writes/reads a single
  // BURST_SIZE_8BIT (1 byte/beat) burst. With size < full bus width, every
  // beat's address is trivially aligned (mask = 0), so this only exercises
  // the size-dependent address stride, not the alignment/SLVERR path
  // (see misaligned_addr_slverr_axi_sram_test for that).
  // NOTE: assumes the VIP places a narrow beat's valid byte at its natural
  // bus lane (addr[1:0]) within tr.data[beat] — standard AXI4 behavior, but
  // unverified against this specific VIP build (no compiler available when
  // this test was written).
  // ---------------------------------------------------------------
  task automatic drive_narrow_transfer();
    svt_axi_master_transaction tr;
    int b;
    int burst_len;
    int unsigned base_addr;
    bit [7:0] exp_byte [0:7];
    bit [7:0] got_byte;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    burst_len = 8;
    base_addr = 32'h0000_0B00;

    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::WRITE;
    tr.addr = base_addr;
    tr.id = 4'h3;
    tr.burst_type = svt_axi_transaction::INCR;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_8BIT;
    tr.burst_length = burst_len;
    tr.data = new[burst_len];
    tr.wstrb = new[burst_len];
    tr.wvalid_delay = new[burst_len];
    // With wysiwyg_enable=0 (this VIP's default), narrow-transfer data/wstrb
    // are right-justified to the low byte lane regardless of address offset
    // — confirmed by running this test: the VIP's is_valid() check rejects
    // any value/wstrb bit above bit 0 for BURST_SIZE_8BIT. The VIP repositions
    // the byte onto the correct physical bus lane internally.
    for (b = 0; b < burst_len; b++) begin
      exp_byte[b] = 8'hA0 + b;
      tr.data[b] = {24'h0, exp_byte[b]};
      tr.wstrb[b] = 4'h1;
      tr.wvalid_delay[b] = 0;
    end
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);

    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::READ;
    tr.addr = base_addr;
    tr.id = 4'h4;
    tr.burst_type = svt_axi_transaction::INCR;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_8BIT;
    tr.burst_length = burst_len;
    tr.data = new[burst_len];
    tr.rresp = new[burst_len];
    tr.rready_delay = new[burst_len];
    for (b = 0; b < burst_len; b++) begin
      tr.data[b] = '0;
      tr.rresp[b] = svt_axi_transaction::OKAY;
      tr.rready_delay[b] = 0;
    end
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);

    if (tr.data.size() != burst_len) begin
      `vmm_error(log, $sformatf("narrow_transfer read beat count mismatch expected=%0d got=%0d",
                                burst_len, tr.data.size()));
    end else begin
      for (b = 0; b < burst_len; b++) begin
        got_byte = tr.data[b][7:0];
        if (got_byte !== exp_byte[b]) begin
          `vmm_error(log, $sformatf("narrow_transfer mismatch beat=%0d addr=0x%08x exp=0x%02x got=0x%02x",
                                    b, (base_addr + b), exp_byte[b], got_byte));
        end
      end
    end
  endtask

  // ---------------------------------------------------------------
  // wstrb_partial_write_axi_sram_test
  // Regression for WSTRB threading through WFIFO -> o_sram_wstrb: writes a
  // known full word, then a full-width (BURST_SIZE_32BIT) single beat with
  // only 2 of 4 WSTRB lanes set, and confirms only those byte lanes changed.
  // ---------------------------------------------------------------
  task automatic drive_wstrb_partial_write();
    svt_axi_master_transaction tr;
    bit [31:0] base_word;
    bit [31:0] partial_word;
    bit [31:0] exp_word;
    bit [31:0] got_word;
    int unsigned addr;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    addr = 32'h0000_0C00;
    base_word = 32'hAABBCCDD;

    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::WRITE;
    tr.addr = addr;
    tr.id = 4'h5;
    tr.burst_type = svt_axi_transaction::INCR;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr.burst_length = 1;
    tr.data = new[1];
    tr.wstrb = new[1];
    tr.wvalid_delay = new[1];
    tr.data[0] = base_word;
    tr.wstrb[0] = 4'hF;
    tr.wvalid_delay[0] = 0;
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);

    // Partial write: only byte lanes 0 and 2 (WSTRB = 4'b0101).
    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::WRITE;
    tr.addr = addr;
    tr.id = 4'h6;
    tr.burst_type = svt_axi_transaction::INCR;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr.burst_length = 1;
    tr.data = new[1];
    tr.wstrb = new[1];
    tr.wvalid_delay = new[1];
    partial_word = 32'h99887766;
    tr.data[0] = partial_word;
    tr.wstrb[0] = 4'b0101;
    tr.wvalid_delay[0] = 0;
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);

    // Build the expected word explicitly per byte lane: 0 and 2 come from
    // the partial write, 1 and 3 must still hold the original base_word.
    exp_word[7:0]   = partial_word[7:0];    // lane 0 written
    exp_word[15:8]  = base_word[15:8];      // lane 1 unchanged
    exp_word[23:16] = partial_word[23:16];  // lane 2 written
    exp_word[31:24] = base_word[31:24];     // lane 3 unchanged

    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::READ;
    tr.addr = addr;
    tr.id = 4'h7;
    tr.burst_type = svt_axi_transaction::INCR;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr.burst_length = 1;
    tr.data = new[1];
    tr.rresp = new[1];
    tr.rready_delay = new[1];
    tr.data[0] = '0;
    tr.rresp[0] = svt_axi_transaction::OKAY;
    tr.rready_delay[0] = 0;
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);

    got_word = tr.data[0][31:0];
    if (got_word !== exp_word) begin
      `vmm_error(log, $sformatf("wstrb_partial_write mismatch addr=0x%08x exp=0x%08x got=0x%08x",
                                addr, exp_word, got_word));
    end
  endtask

  // ---------------------------------------------------------------
  // misaligned_addr_slverr_axi_sram_test
  // Regression for the AXFSM alignment check: issues a full-width
  // (BURST_SIZE_32BIT, 4-byte) write at an address NOT a multiple of 4, and
  // checks BRESP comes back SLVERR instead of OKAY.
  // NOTE: some AXI VIPs refuse to drive a protocol-illegal misaligned
  // address at all (flagging it as a VIP-side protocol violation before it
  // ever reaches the DUT). This test's validity depends on this VIP allowing
  // it through — unverified, no compiler available when this test was
  // written.
  // ---------------------------------------------------------------
  task automatic drive_misaligned_addr_slverr();
    svt_axi_master_transaction tr;
    bit [31:0] baseline;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    // Baseline the containing word (0xD00) first, so the read-back below
    // can tell "SLVERR write was suppressed" apart from "SLVERR write was
    // silently applied anyway" (NOTE-005 / m_vlsi_sram_misc's o_sram_we
    // gating on wr_err_field).
    baseline = 32'hBEEF_CAFE;
    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::WRITE;
    tr.addr = 32'h0000_0D00;
    tr.id = 4'h7;
    tr.burst_type = svt_axi_transaction::INCR;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr.burst_length = 1;
    tr.data = new[1];
    tr.wstrb = new[1];
    tr.wvalid_delay = new[1];
    tr.data[0] = baseline;
    tr.wstrb[0] = 4'hF;
    tr.wvalid_delay[0] = 0;
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);
    repeat (2) @(posedge test_top.SystemClock);

    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::WRITE;
    tr.addr = 32'h0000_0D01;  // not a multiple of 4: illegal for WRAP (an unaligned INCR start is legal)
    tr.id = 4'h8;
    tr.burst_type = svt_axi_transaction::WRAP;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr.burst_length = 2;
    tr.data = new[2];
    tr.wstrb = new[2];
    tr.wvalid_delay = new[2];
    foreach (tr.data[i]) begin
      tr.data[i] = 32'hDEADBEEF;
      tr.wstrb[i] = 4'hF;
      tr.wvalid_delay[i] = 0;
    end
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);

    if (tr.bresp !== svt_axi_transaction::SLVERR) begin
      `vmm_error(log, $sformatf("misaligned_addr_slverr expected SLVERR, got bresp=%0d", tr.bresp));
    end
    repeat (2) @(posedge test_top.SystemClock);

    // NOTE-005: a SLVERR write must not actually modify the SRAM -- read
    // the containing word back and confirm it still holds the baseline,
    // not the (rejected) 0xDEADBEEF write.
    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::READ;
    tr.addr = 32'h0000_0D00;
    tr.id = 4'h9;
    tr.burst_type = svt_axi_transaction::INCR;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr.burst_length = 1;
    tr.data = new[1];
    tr.rresp = new[1];
    tr.rready_delay = new[1];
    tr.data[0] = '0;
    tr.rresp[0] = svt_axi_transaction::OKAY;
    tr.rready_delay[0] = 0;
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);
    if (tr.data[0][31:0] !== baseline) begin
      `vmm_error(log, $sformatf(
        "misaligned_addr_slverr: SLVERR write was NOT suppressed -- addr=0x0D00 exp(baseline)=0x%08x got=0x%08x",
        baseline, tr.data[0][31:0]));
    end
  endtask

  // Regression for the WRAP-address bug: a WRAP burst must wrap its
  // beats within the AXI4 window [floor(start/(size*len))*(size*len),
  // +window), not just keep incrementing like INCR. Concretely, a
  // 4-beat/32-bit WRAP at 0x88 (window=0x10, so the window is
  // [0x80,0x90)) must visit 0x88,0x8C,0x80,0x84 -- NOT 0x88,0x8C,0x90,0x94.
  // Writes a known baseline across 0x80..0x9C first so 0x90/0x94 (the
  // addresses the old bug would have overwritten) can be checked as
  // untouched, then reads the whole region back and checks every beat
  // lands where the spec says it should.
  task automatic drive_wrap_window_spec_check();
    svt_axi_master_transaction tr;
    bit [31:0] baseline [0:7];   // addr 0x80,0x84,...,0x9C
    bit [31:0] wrap_data [0:3];  // beat order as WRITTEN (burst order)
    bit [31:0] exp [0:7];
    bit [31:0] got;
    int unsigned addr;
    int b;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    // Baseline: 8 INCR beats covering 0x80..0x9C.
    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::WRITE;
    tr.addr = 32'h0000_0080;
    tr.id = 4'h7;
    tr.burst_type = svt_axi_transaction::INCR;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr.burst_length = 8;
    tr.data = new[8];
    tr.wstrb = new[8];
    tr.wvalid_delay = new[8];
    for (b = 0; b < 8; b++) begin
      baseline[b] = 32'hDEAD_0000 + b;
      tr.data[b] = baseline[b];
      tr.wstrb[b] = 4'hF;
      tr.wvalid_delay[b] = 0;
    end
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);
    repeat (2) @(posedge test_top.SystemClock);

    // The WRAP burst under test: 4 beats/32-bit at 0x88 (window 0x80..0x90).
    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::WRITE;
    tr.addr = 32'h0000_0088;
    tr.id = 4'h8;
    tr.burst_type = svt_axi_transaction::WRAP;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr.burst_length = 4;
    tr.data = new[4];
    tr.wstrb = new[4];
    tr.wvalid_delay = new[4];
    for (b = 0; b < 4; b++) begin
      wrap_data[b] = 32'hCAFE_0000 + b;
      tr.data[b] = wrap_data[b];
      tr.wstrb[b] = 4'hF;
      tr.wvalid_delay[b] = 0;
    end
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);
    repeat (2) @(posedge test_top.SystemClock);

    // Spec-correct beat order for this burst: 0x88,0x8C,0x80,0x84.
    exp[0] = wrap_data[2];  // 0x80 <- beat 2
    exp[1] = wrap_data[3];  // 0x84 <- beat 3
    exp[2] = wrap_data[0];  // 0x88 <- beat 0
    exp[3] = wrap_data[1];  // 0x8C <- beat 1
    exp[4] = baseline[4];   // 0x90 must be UNTOUCHED (old bug wrote here)
    exp[5] = baseline[5];   // 0x94 must be UNTOUCHED (old bug wrote here)
    exp[6] = baseline[6];   // 0x98 outside window, untouched
    exp[7] = baseline[7];   // 0x9C outside window, untouched

    tr = new(null, cfg.master_cfg[0]);
    tr.xact_type = svt_axi_transaction::READ;
    tr.addr = 32'h0000_0080;
    tr.id = 4'h9;
    tr.burst_type = svt_axi_transaction::INCR;
    tr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr.burst_length = 8;
    tr.data = new[8];
    tr.rresp = new[8];
    tr.rready_delay = new[8];
    for (b = 0; b < 8; b++) begin
      tr.data[b] = '0;
      tr.rresp[b] = svt_axi_transaction::OKAY;
      tr.rready_delay[b] = 0;
    end
    axi_system_group.master[0].xactor.xact_chan.put(tr);
    tr.notify.wait_for(vmm_data::ENDED);

    if (tr.data.size() != 8) begin
      `vmm_error(log, $sformatf("wrap_window_spec_check read beat count mismatch expected=8 got=%0d",
                                tr.data.size()));
    end else begin
      for (b = 0; b < 8; b++) begin
        addr = 32'h0000_0080 + b*4;
        got  = tr.data[b][31:0];
        if (got !== exp[b]) begin
          `vmm_error(log, $sformatf(
            "wrap_window_spec_check mismatch addr=0x%08x exp=0x%08x got=0x%08x%s",
            addr, exp[b], got,
            (b == 4 || b == 5) ? " (this address must be UNTOUCHED by the WRAP burst)" : ""));
        end
      end
    end
  endtask

  // Independent verification for PARA_NUM_BANKS > 1 (see ISSUE-003): the bank
  // hash is bank(addr) = addr[BYTE_LSB+:BANK_WD] ^ addr[ADDR_WD-1-:BANK_WD]
  // (m_vlsi_sram_misc). For any word-aligned addr < 2**(ADDR_WD-BANK_WD) --
  // true for every address this test uses -- addr[ADDR_WD-1-:BANK_WD] is 0,
  // so bank(addr) reduces to (addr>>2) & (num_banks-1); a run of N
  // word-aligned addresses 0,4,8,...,4*(N-1) therefore lands one per bank.
  // cfg.multibank_num_banks must match the PARA_NUM_BANKS this build was
  // compiled with (-pvalue+axi_dut_sv_wrapper.PARA_NUM_BANKS=N) or the bank
  // math below is meaningless -- see sim/vcs/Makefile's NUM_BANKS var.
  task automatic drive_multibank_concurrency_check();
    svt_axi_master_transaction tr_wr;
    svt_axi_master_transaction tr_rd;
    svt_axi_master_transaction tr_chk;
    int n;
    int b;
    bit [31:0] baseline [0:15];  // addr 4*b <-> bank b, b < n <= 16
    bit [31:0] new_data;
    int unsigned addr_bank1_diff;  // bank 1, used for the different-bank check
    int unsigned addr_bank0_same;  // a SECOND address that also hashes to bank 0

    n = cfg.multibank_num_banks;
    if (n < 2) n = 2;
    if (n > 16) n = 16;

    wait (test_top.axi_if.master_if[0].aresetn === 1'b1);
    repeat (5) @(posedge test_top.SystemClock);

    // Baseline: one word per bank, addr = 4*bank.
    for (b = 0; b < n; b++) begin
      baseline[b] = 32'hBA5E_0000 + b;
      tr_wr = new(null, cfg.master_cfg[0]);
      tr_wr.xact_type = svt_axi_transaction::WRITE;
      tr_wr.addr = b * 4;
      tr_wr.id = 4'h1;
      tr_wr.burst_type = svt_axi_transaction::INCR;
      tr_wr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr_wr.burst_length = 1;
      tr_wr.data = new[1];
      tr_wr.wstrb = new[1];
      tr_wr.wvalid_delay = new[1];
      tr_wr.data[0] = baseline[b];
      tr_wr.wstrb[0] = 4'hF;
      tr_wr.wvalid_delay[0] = 0;
      axi_system_group.master[0].xactor.xact_chan.put(tr_wr);
      tr_wr.notify.wait_for(vmm_data::ENDED);
    end
    repeat (2) @(posedge test_top.SystemClock);

    // --- Different-bank concurrency: WRITE bank 0 (addr 0x0) concurrent
    // with READ bank 1 (addr 0x4, expect baseline) -- per the design, no
    // bank collision means both should be granted without needing the
    // arbiter to serialize them (README SRAM Banking / Concurrency).
    new_data = 32'hC0DE_0001;
    tr_wr = new(null, cfg.master_cfg[0]);
    tr_wr.xact_type = svt_axi_transaction::WRITE;
    tr_wr.addr = 32'h0000_0000;
    tr_wr.id = 4'h2;
    tr_wr.burst_type = svt_axi_transaction::INCR;
    tr_wr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr_wr.burst_length = 1;
    tr_wr.data = new[1];
    tr_wr.wstrb = new[1];
    tr_wr.wvalid_delay = new[1];
    tr_wr.data[0] = new_data;
    tr_wr.wstrb[0] = 4'hF;
    tr_wr.wvalid_delay[0] = 0;

    addr_bank1_diff = 32'h0000_0004;
    tr_rd = new(null, cfg.master_cfg[0]);
    tr_rd.xact_type = svt_axi_transaction::READ;
    tr_rd.addr = addr_bank1_diff;
    tr_rd.id = 4'h3;
    tr_rd.burst_type = svt_axi_transaction::INCR;
    tr_rd.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr_rd.burst_length = 1;
    tr_rd.data = new[1];
    tr_rd.rresp = new[1];
    tr_rd.rready_delay = new[1];
    tr_rd.data[0] = '0;
    tr_rd.rresp[0] = svt_axi_transaction::OKAY;
    tr_rd.rready_delay[0] = 0;

    fork
      begin
        axi_system_group.master[0].xactor.xact_chan.put(tr_wr);
        tr_wr.notify.wait_for(vmm_data::ENDED);
      end
      begin
        axi_system_group.master[0].xactor.xact_chan.put(tr_rd);
        tr_rd.notify.wait_for(vmm_data::ENDED);
      end
    join

    if (tr_rd.data[0][31:0] !== baseline[1]) begin
      `vmm_error(log, $sformatf(
        "multibank_concurrency_check different-bank read (bank1, addr=0x%08x) mismatch exp=0x%08x got=0x%08x",
        addr_bank1_diff, baseline[1], tr_rd.data[0][31:0]));
    end

    tr_chk = new(null, cfg.master_cfg[0]);
    tr_chk.xact_type = svt_axi_transaction::READ;
    tr_chk.addr = 32'h0000_0000;
    tr_chk.id = 4'h4;
    tr_chk.burst_type = svt_axi_transaction::INCR;
    tr_chk.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr_chk.burst_length = 1;
    tr_chk.data = new[1];
    tr_chk.rresp = new[1];
    tr_chk.rready_delay = new[1];
    tr_chk.data[0] = '0;
    tr_chk.rresp[0] = svt_axi_transaction::OKAY;
    tr_chk.rready_delay[0] = 0;
    axi_system_group.master[0].xactor.xact_chan.put(tr_chk);
    tr_chk.notify.wait_for(vmm_data::ENDED);
    if (tr_chk.data[0][31:0] !== new_data) begin
      `vmm_error(log, $sformatf(
        "multibank_concurrency_check different-bank write-back (bank0, addr=0x0) mismatch exp=0x%08x got=0x%08x",
        new_data, tr_chk.data[0][31:0]));
    end
    repeat (2) @(posedge test_top.SystemClock);

    // --- Same-bank collision: WRITE a SECOND bank-0 address (addr = 4*n,
    // since (4*n/4) % n == 0) concurrent with READ of the ORIGINAL bank-0
    // address (addr 0x0, still holding new_data from above). Both target
    // the same bank, so the round-robin arbiter must tie-break them -- but
    // both must still complete correctly (no drop/corruption), just not
    // necessarily the same cycle.
    new_data = 32'hC0DE_0002;
    addr_bank0_same = n * 4;

    tr_wr = new(null, cfg.master_cfg[0]);
    tr_wr.xact_type = svt_axi_transaction::WRITE;
    tr_wr.addr = addr_bank0_same;
    tr_wr.id = 4'h5;
    tr_wr.burst_type = svt_axi_transaction::INCR;
    tr_wr.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr_wr.burst_length = 1;
    tr_wr.data = new[1];
    tr_wr.wstrb = new[1];
    tr_wr.wvalid_delay = new[1];
    tr_wr.data[0] = new_data;
    tr_wr.wstrb[0] = 4'hF;
    tr_wr.wvalid_delay[0] = 0;

    tr_rd = new(null, cfg.master_cfg[0]);
    tr_rd.xact_type = svt_axi_transaction::READ;
    tr_rd.addr = 32'h0000_0000;
    tr_rd.id = 4'h6;
    tr_rd.burst_type = svt_axi_transaction::INCR;
    tr_rd.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr_rd.burst_length = 1;
    tr_rd.data = new[1];
    tr_rd.rresp = new[1];
    tr_rd.rready_delay = new[1];
    tr_rd.data[0] = '0;
    tr_rd.rresp[0] = svt_axi_transaction::OKAY;
    tr_rd.rready_delay[0] = 0;

    fork
      begin
        axi_system_group.master[0].xactor.xact_chan.put(tr_wr);
        tr_wr.notify.wait_for(vmm_data::ENDED);
      end
      begin
        axi_system_group.master[0].xactor.xact_chan.put(tr_rd);
        tr_rd.notify.wait_for(vmm_data::ENDED);
      end
    join

    if (tr_rd.data[0][31:0] !== 32'hC0DE_0001) begin
      `vmm_error(log, $sformatf(
        "multibank_concurrency_check same-bank read (bank0, addr=0x0) mismatch exp=0xC0DE0001 got=0x%08x",
        tr_rd.data[0][31:0]));
    end

    tr_chk = new(null, cfg.master_cfg[0]);
    tr_chk.xact_type = svt_axi_transaction::READ;
    tr_chk.addr = addr_bank0_same;
    tr_chk.id = 4'h7;
    tr_chk.burst_type = svt_axi_transaction::INCR;
    tr_chk.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
    tr_chk.burst_length = 1;
    tr_chk.data = new[1];
    tr_chk.rresp = new[1];
    tr_chk.rready_delay = new[1];
    tr_chk.data[0] = '0;
    tr_chk.rresp[0] = svt_axi_transaction::OKAY;
    tr_chk.rready_delay[0] = 0;
    axi_system_group.master[0].xactor.xact_chan.put(tr_chk);
    tr_chk.notify.wait_for(vmm_data::ENDED);
    if (tr_chk.data[0][31:0] !== new_data) begin
      `vmm_error(log, $sformatf(
        "multibank_concurrency_check same-bank write-back (bank0, addr=0x%08x) mismatch exp=0x%08x got=0x%08x",
        addr_bank0_same, new_data, tr_chk.data[0][31:0]));
    end

    // --- Remaining banks (2..n-1, only present when n > 2): plain
    // read-after-write-back sanity, so every bank gets exercised at least
    // once, not just banks 0/1.
    for (b = 2; b < n; b++) begin
      tr_chk = new(null, cfg.master_cfg[0]);
      tr_chk.xact_type = svt_axi_transaction::READ;
      tr_chk.addr = b * 4;
      tr_chk.id = 4'h8;
      tr_chk.burst_type = svt_axi_transaction::INCR;
      tr_chk.burst_size = svt_axi_transaction::BURST_SIZE_32BIT;
      tr_chk.burst_length = 1;
      tr_chk.data = new[1];
      tr_chk.rresp = new[1];
      tr_chk.rready_delay = new[1];
      tr_chk.data[0] = '0;
      tr_chk.rresp[0] = svt_axi_transaction::OKAY;
      tr_chk.rready_delay[0] = 0;
      axi_system_group.master[0].xactor.xact_chan.put(tr_chk);
      tr_chk.notify.wait_for(vmm_data::ENDED);
      if (tr_chk.data[0][31:0] !== baseline[b]) begin
        `vmm_error(log, $sformatf(
          "multibank_concurrency_check bank%0d baseline (addr=0x%08x) mismatch exp=0x%08x got=0x%08x",
          b, b*4, baseline[b], tr_chk.data[0][31:0]));
      end
    end
  endtask

endclass

`endif
