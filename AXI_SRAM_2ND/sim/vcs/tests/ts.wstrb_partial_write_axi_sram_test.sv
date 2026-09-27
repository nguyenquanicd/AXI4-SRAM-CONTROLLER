class wstrb_partial_write_axi_sram_test extends vmm_test;
  `vmm_typename(wstrb_partial_write_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_WSTRB_PARTIAL_WRITE;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

wstrb_partial_write_axi_sram_test t_wstrb_partial_write_axi_sram_test = new("wstrb_partial_write_axi_sram_test");
