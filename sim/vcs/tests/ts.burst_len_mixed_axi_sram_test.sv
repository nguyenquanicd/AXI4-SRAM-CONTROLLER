class burst_len_mixed_axi_sram_test extends vmm_test;
  `vmm_typename(burst_len_mixed_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_BURST_LEN_MIXED;
    cfg.burst_len_mixed_iters = 500;
    cfg.stall_max = 6;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

burst_len_mixed_axi_sram_test t_burst_len_mixed_axi_sram_test = new("burst_len_mixed_axi_sram_test");
