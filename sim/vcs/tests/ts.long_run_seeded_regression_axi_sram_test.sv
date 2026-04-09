class long_run_seeded_regression_axi_sram_test extends vmm_test;
  `vmm_typename(long_run_seeded_regression_axi_sram_test)

  cust_svt_axi_system_configuration cfg;

  function new(string name);
    super.new(name);
  endfunction

  virtual function void gen_config_ph();
    cfg = new();
    cfg.awready_watchdog_timeout = 2400;
    cfg.arready_watchdog_timeout = 2400;
    cfg.rready_watchdog_timeout  = 2400;
    cfg.bready_watchdog_timeout  = 2400;

    cfg.directed_mode = cfg.MODE_LONG_RUN_SEED_REGRESSION;
    cfg.long_run_seed = 42;
    cfg.long_run_iters = 5000;
    cfg.stall_max = 8;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

long_run_seeded_regression_axi_sram_test t_long_run_seeded_regression_axi_sram_test = new("long_run_seeded_regression_axi_sram_test");
