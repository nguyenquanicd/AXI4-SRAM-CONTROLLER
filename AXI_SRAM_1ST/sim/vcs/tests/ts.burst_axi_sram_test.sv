class burst_axi_sram_test extends vmm_test;
  `vmm_typename(burst_axi_sram_test)

  cust_svt_axi_system_configuration cfg;

  function new(string name);
    super.new(name);
  endfunction

  virtual function void gen_config_ph();
    cfg = new();
    cfg.awready_watchdog_timeout = 200;
    cfg.arready_watchdog_timeout = 200;
    cfg.rready_watchdog_timeout  = 200;
    cfg.bready_watchdog_timeout  = 200;

    cfg.directed_mode = cfg.MODE_BURST_INCR;
    cfg.directed_burst_enable = 1;
    cfg.directed_burst_len = 4;
    cfg.directed_burst_iters = 3;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

burst_axi_sram_test t_burst_axi_sram_test = new("burst_axi_sram_test");
