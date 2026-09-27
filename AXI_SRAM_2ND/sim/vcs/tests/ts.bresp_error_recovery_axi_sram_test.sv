class bresp_error_recovery_axi_sram_test extends vmm_test;
  `vmm_typename(bresp_error_recovery_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_BRESP_ERROR_RECOVERY;
    cfg.bresp_recovery_iters = 100;
    cfg.stall_max = 4;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

bresp_error_recovery_axi_sram_test t_bresp_error_recovery_axi_sram_test = new("bresp_error_recovery_axi_sram_test");
