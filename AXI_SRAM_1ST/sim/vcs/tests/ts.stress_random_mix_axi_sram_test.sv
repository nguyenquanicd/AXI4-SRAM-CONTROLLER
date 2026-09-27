class stress_random_mix_axi_sram_test extends vmm_test;
  `vmm_typename(stress_random_mix_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_STRESS_RANDOM_MIX;
    cfg.stress_iters = 1000;
    cfg.stall_max = 6;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

stress_random_mix_axi_sram_test t_stress_random_mix_axi_sram_test = new("stress_random_mix_axi_sram_test");
