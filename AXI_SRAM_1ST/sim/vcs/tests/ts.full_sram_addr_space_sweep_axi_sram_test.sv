class full_sram_addr_space_sweep_axi_sram_test extends vmm_test;
  `vmm_typename(full_sram_addr_space_sweep_axi_sram_test)

  cust_svt_axi_system_configuration cfg;

  function new(string name);
    super.new(name);
  endfunction

  virtual function void gen_config_ph();
    cfg = new();
    cfg.awready_watchdog_timeout = 600;
    cfg.arready_watchdog_timeout = 600;
    cfg.rready_watchdog_timeout  = 600;
    cfg.bready_watchdog_timeout  = 600;

    cfg.directed_mode = cfg.MODE_FULL_SRAM_ADDR_SWEEP;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

full_sram_addr_space_sweep_axi_sram_test t_full_sram_addr_space_sweep_axi_sram_test = new("full_sram_addr_space_sweep_axi_sram_test");
