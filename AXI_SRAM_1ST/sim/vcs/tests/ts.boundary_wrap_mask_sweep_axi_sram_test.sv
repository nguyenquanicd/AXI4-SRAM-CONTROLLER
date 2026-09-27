class boundary_wrap_mask_sweep_axi_sram_test extends vmm_test;
  `vmm_typename(boundary_wrap_mask_sweep_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_BOUNDARY_WRAP_MASK_SWEEP;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

boundary_wrap_mask_sweep_axi_sram_test t_boundary_wrap_mask_sweep_axi_sram_test = new("boundary_wrap_mask_sweep_axi_sram_test");
