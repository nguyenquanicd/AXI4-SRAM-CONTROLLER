class narrow_transfer_axi_sram_test extends vmm_test;
  `vmm_typename(narrow_transfer_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_NARROW_TRANSFER;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

narrow_transfer_axi_sram_test t_narrow_transfer_axi_sram_test = new("narrow_transfer_axi_sram_test");
