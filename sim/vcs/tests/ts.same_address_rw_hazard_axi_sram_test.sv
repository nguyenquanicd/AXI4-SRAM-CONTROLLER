class same_address_rw_hazard_axi_sram_test extends vmm_test;
  `vmm_typename(same_address_rw_hazard_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_SAME_ADDRESS_RW_HAZARD;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

same_address_rw_hazard_axi_sram_test t_same_address_rw_hazard_axi_sram_test = new("same_address_rw_hazard_axi_sram_test");
