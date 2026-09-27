class mixed_burst_type_random_axi_sram_test extends vmm_test;
  `vmm_typename(mixed_burst_type_random_axi_sram_test)

  cust_svt_axi_system_configuration cfg;

  function new(string name);
    super.new(name);
  endfunction

  virtual function void gen_config_ph();
    cfg = new();
    cfg.awready_watchdog_timeout = 1200;
    cfg.arready_watchdog_timeout = 1200;
    cfg.rready_watchdog_timeout  = 1200;
    cfg.bready_watchdog_timeout  = 1200;

    cfg.directed_mode = cfg.MODE_MIXED_BURST_TYPE_RANDOM;
    cfg.mixed_burst_iters = 500;
    cfg.stall_max = 8;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

mixed_burst_type_random_axi_sram_test t_mixed_burst_type_random_axi_sram_test = new("mixed_burst_type_random_axi_sram_test");
