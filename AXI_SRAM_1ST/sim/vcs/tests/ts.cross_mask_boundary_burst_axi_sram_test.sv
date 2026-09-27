class cross_mask_boundary_burst_axi_sram_test extends vmm_test;
  `vmm_typename(cross_mask_boundary_burst_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_CROSS_MASK_BOUNDARY_BURST;
    cfg.cross_mask_iters = 200;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

cross_mask_boundary_burst_axi_sram_test t_cross_mask_boundary_burst_axi_sram_test = new("cross_mask_boundary_burst_axi_sram_test");
