class max_burst_len256_axi_sram_test extends vmm_test;
  `vmm_typename(max_burst_len256_axi_sram_test)

  cust_svt_axi_system_configuration cfg;

  function new(string name);
    super.new(name);
  endfunction

  virtual function void gen_config_ph();
    cfg = new();
    cfg.awready_watchdog_timeout = 800;
    cfg.arready_watchdog_timeout = 800;
    cfg.rready_watchdog_timeout  = 800;
    cfg.bready_watchdog_timeout  = 800;

    cfg.directed_mode = cfg.MODE_MAX_BURST_LEN256;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

max_burst_len256_axi_sram_test t_max_burst_len256_axi_sram_test = new("max_burst_len256_axi_sram_test");
