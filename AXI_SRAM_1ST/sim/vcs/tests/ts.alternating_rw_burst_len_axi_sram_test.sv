class alternating_rw_burst_len_axi_sram_test extends vmm_test;
  `vmm_typename(alternating_rw_burst_len_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_ALTERNATING_RW_BURST_LEN;
    cfg.alternating_rw_burst_iters = 300;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

alternating_rw_burst_len_axi_sram_test t_alternating_rw_burst_len_axi_sram_test = new("alternating_rw_burst_len_axi_sram_test");
