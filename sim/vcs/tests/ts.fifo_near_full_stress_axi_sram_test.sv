class fifo_near_full_stress_axi_sram_test extends vmm_test;
  `vmm_typename(fifo_near_full_stress_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_FIFO_NEAR_FULL_STRESS;
    cfg.fifo_stress_iters = 200;
    cfg.stall_max = 8;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

fifo_near_full_stress_axi_sram_test t_fifo_near_full_stress_axi_sram_test = new("fifo_near_full_stress_axi_sram_test");
