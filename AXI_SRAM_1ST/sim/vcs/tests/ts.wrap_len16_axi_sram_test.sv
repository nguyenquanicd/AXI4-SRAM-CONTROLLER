class wrap_len16_axi_sram_test extends vmm_test;
  `vmm_typename(wrap_len16_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_BURST_WRAP;
    cfg.directed_burst_enable = 1;
    cfg.directed_burst_len = 16;
    cfg.directed_burst_iters = 2;
    cfg.directed_base_addr = 32'h0000_0300;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

wrap_len16_axi_sram_test t_wrap_len16_axi_sram_test = new("wrap_len16_axi_sram_test");
