class dual_channel_saturation_axi_sram_test extends vmm_test;
  `vmm_typename(dual_channel_saturation_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_DUAL_CHANNEL_SATURATION;
    cfg.dual_channel_sat_iters = 200;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

dual_channel_saturation_axi_sram_test t_dual_channel_saturation_axi_sram_test = new("dual_channel_saturation_axi_sram_test");
