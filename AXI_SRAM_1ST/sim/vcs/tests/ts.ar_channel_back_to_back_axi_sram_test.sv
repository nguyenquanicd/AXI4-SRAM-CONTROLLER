class ar_channel_back_to_back_axi_sram_test extends vmm_test;
  `vmm_typename(ar_channel_back_to_back_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_AR_CHANNEL_BACK_TO_BACK;
    cfg.ar_back_to_back_iters = 200;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

ar_channel_back_to_back_axi_sram_test t_ar_channel_back_to_back_axi_sram_test = new("ar_channel_back_to_back_axi_sram_test");
