class rapid_burst_type_switch_axi_sram_test extends vmm_test;
  `vmm_typename(rapid_burst_type_switch_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_RAPID_BURST_TYPE_SWITCH;
    cfg.rapid_burst_switch_iters = 400;
    cfg.stall_max = 2;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

rapid_burst_type_switch_axi_sram_test t_rapid_burst_type_switch_axi_sram_test = new("rapid_burst_type_switch_axi_sram_test");
