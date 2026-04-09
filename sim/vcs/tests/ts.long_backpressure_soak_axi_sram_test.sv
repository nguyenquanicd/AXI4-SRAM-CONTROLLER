class long_backpressure_soak_axi_sram_test extends vmm_test;
  `vmm_typename(long_backpressure_soak_axi_sram_test)

  cust_svt_axi_system_configuration cfg;

  function new(string name);
    super.new(name);
  endfunction

  virtual function void gen_config_ph();
    cfg = new();
    cfg.awready_watchdog_timeout = 800;
    cfg.arready_watchdog_timeout = 800;
    cfg.rready_watchdog_timeout  = 800;
    cfg.bready_watchdog_timeout  = 800;

    cfg.directed_mode = cfg.MODE_LONG_BACKPRESSURE_SOAK;
    cfg.soak_iters = 200;
    cfg.stall_max = 12;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

long_backpressure_soak_axi_sram_test t_long_backpressure_soak_axi_sram_test = new("long_backpressure_soak_axi_sram_test");
