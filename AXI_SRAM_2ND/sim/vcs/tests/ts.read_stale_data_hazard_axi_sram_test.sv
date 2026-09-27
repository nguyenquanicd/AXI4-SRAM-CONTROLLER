class read_stale_data_hazard_axi_sram_test extends vmm_test;
  `vmm_typename(read_stale_data_hazard_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_READ_STALE_DATA_HAZARD;
    cfg.stale_data_hazard_iters = 200;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

read_stale_data_hazard_axi_sram_test t_read_stale_data_hazard_axi_sram_test = new("read_stale_data_hazard_axi_sram_test");
