class backpressure_axi_sram_test extends vmm_test;
  `vmm_typename(backpressure_axi_sram_test)

  cust_svt_axi_system_configuration cfg;

  function new(string name);
    super.new(name);
  endfunction

  virtual function void gen_config_ph();
    cfg = new();
    cfg.awready_watchdog_timeout = 300;
    cfg.arready_watchdog_timeout = 300;
    cfg.rready_watchdog_timeout  = 300;
    cfg.bready_watchdog_timeout  = 300;

    cfg.directed_mode = cfg.MODE_BACKPRESSURE;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

backpressure_axi_sram_test t_backpressure_axi_sram_test = new("backpressure_axi_sram_test");
