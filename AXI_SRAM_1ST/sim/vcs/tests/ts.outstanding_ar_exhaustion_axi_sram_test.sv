class outstanding_ar_exhaustion_axi_sram_test extends vmm_test;
  `vmm_typename(outstanding_ar_exhaustion_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_OUTSTANDING_AR_EXHAUSTION;
    cfg.outstanding_ar_depth = 16;
    cfg.outstanding_ar_iters = 200;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

outstanding_ar_exhaustion_axi_sram_test t_outstanding_ar_exhaustion_axi_sram_test = new("outstanding_ar_exhaustion_axi_sram_test");
