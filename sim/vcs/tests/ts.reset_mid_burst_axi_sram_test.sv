class reset_mid_burst_axi_sram_test extends vmm_test;
  `vmm_typename(reset_mid_burst_axi_sram_test)

  cust_svt_axi_system_configuration cfg;

  function new(string name);
    super.new(name);
  endfunction

  virtual function void gen_config_ph();
    cfg = new();
    cfg.awready_watchdog_timeout = 2000;
    cfg.arready_watchdog_timeout = 2000;
    cfg.rready_watchdog_timeout  = 2000;
    cfg.bready_watchdog_timeout  = 2000;

    cfg.directed_mode = cfg.MODE_RESET_MID_BURST;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

reset_mid_burst_axi_sram_test t_reset_mid_burst_axi_sram_test = new("reset_mid_burst_axi_sram_test");
