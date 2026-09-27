class incr_len16_boundary_axi_sram_test extends vmm_test;
  `vmm_typename(incr_len16_boundary_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_BURST_INCR;
    cfg.directed_burst_enable = 1;
    cfg.directed_burst_len = 16;
    cfg.directed_burst_iters = 2;
    // Crosses SRAM mask boundary for PARA_SRAM_DEPTH=1024.
    cfg.directed_base_addr = 32'h0000_03F0;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

incr_len16_boundary_axi_sram_test t_incr_len16_boundary_axi_sram_test = new("incr_len16_boundary_axi_sram_test");
