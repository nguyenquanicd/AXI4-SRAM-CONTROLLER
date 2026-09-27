class same_id_concurrent_stress_axi_sram_test extends vmm_test;
  `vmm_typename(same_id_concurrent_stress_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_SAME_ID_CONCURRENT_STRESS;
    cfg.same_id_concurrent_iters = 300;
    cfg.stall_max = 6;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

same_id_concurrent_stress_axi_sram_test t_same_id_concurrent_stress_axi_sram_test = new("same_id_concurrent_stress_axi_sram_test");
