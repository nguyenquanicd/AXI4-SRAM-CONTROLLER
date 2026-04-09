class zero_delay_flood_axi_sram_test extends vmm_test;
  `vmm_typename(zero_delay_flood_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_ZERO_DELAY_FLOOD;
    cfg.zero_delay_flood_iters = 500;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

zero_delay_flood_axi_sram_test t_zero_delay_flood_axi_sram_test = new("zero_delay_flood_axi_sram_test");
