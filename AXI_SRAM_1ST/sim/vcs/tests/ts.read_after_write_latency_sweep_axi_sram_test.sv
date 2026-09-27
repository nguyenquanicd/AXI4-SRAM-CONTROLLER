class read_after_write_latency_sweep_axi_sram_test extends vmm_test;
  `vmm_typename(read_after_write_latency_sweep_axi_sram_test)

  cust_svt_axi_system_configuration cfg;

  function new(string name);
    super.new(name);
  endfunction

  virtual function void gen_config_ph();
    cfg = new();
    cfg.awready_watchdog_timeout = 600;
    cfg.arready_watchdog_timeout = 600;
    cfg.rready_watchdog_timeout  = 600;
    cfg.bready_watchdog_timeout  = 600;

    cfg.directed_mode = cfg.MODE_READ_AFTER_WRITE_LATENCY_SWEEP;
    cfg.stress_iters = 256;
    cfg.latency_sweep_max_delay = 32;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

read_after_write_latency_sweep_axi_sram_test t_read_after_write_latency_sweep_axi_sram_test = new("read_after_write_latency_sweep_axi_sram_test");
