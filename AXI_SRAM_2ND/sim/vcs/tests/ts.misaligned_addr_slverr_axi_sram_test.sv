class misaligned_addr_slverr_axi_sram_test extends vmm_test;
  `vmm_typename(misaligned_addr_slverr_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_MISALIGNED_ADDR_SLVERR;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

misaligned_addr_slverr_axi_sram_test t_misaligned_addr_slverr_axi_sram_test = new("misaligned_addr_slverr_axi_sram_test");
