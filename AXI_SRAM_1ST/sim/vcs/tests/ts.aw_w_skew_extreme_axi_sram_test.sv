class aw_w_skew_extreme_axi_sram_test extends vmm_test;
  `vmm_typename(aw_w_skew_extreme_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_AW_W_SKEW_EXTREME;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

aw_w_skew_extreme_axi_sram_test t_aw_w_skew_extreme_axi_sram_test = new("aw_w_skew_extreme_axi_sram_test");
