class max_id_stress_axi_sram_test extends vmm_test;
  `vmm_typename(max_id_stress_axi_sram_test)

  cust_svt_axi_system_configuration cfg;

  function new(string name);
    super.new(name);
  endfunction

  virtual function void gen_config_ph();
    cfg = new();
    cfg.awready_watchdog_timeout = 1200;
    cfg.arready_watchdog_timeout = 1200;
    cfg.rready_watchdog_timeout  = 1200;
    cfg.bready_watchdog_timeout  = 1200;

    cfg.directed_mode = cfg.MODE_MAX_ID_STRESS;
    cfg.max_id_stress_iters = 300;
    cfg.stall_max = 6;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

max_id_stress_axi_sram_test t_max_id_stress_axi_sram_test = new("max_id_stress_axi_sram_test");
