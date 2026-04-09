class address_aliasing_mask_stress_axi_sram_test extends vmm_test;
  `vmm_typename(address_aliasing_mask_stress_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_ADDRESS_ALIASING_MASK_STRESS;
    cfg.aliasing_iters = 300;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

address_aliasing_mask_stress_axi_sram_test t_address_aliasing_mask_stress_axi_sram_test = new("address_aliasing_mask_stress_axi_sram_test");
