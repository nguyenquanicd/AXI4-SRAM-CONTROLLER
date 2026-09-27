class rw_contention_axi_sram_test extends vmm_test;
  `vmm_typename(rw_contention_axi_sram_test)

  cust_svt_axi_system_configuration cfg;

  function new(string name);
    super.new(name);
  endfunction

  virtual function void gen_config_ph();
    cfg = new();
    cfg.awready_watchdog_timeout = 300;
    cfg.arready_watchdog_timeout = 300;
    cfg.rready_watchdog_timeout  = 300;
    cfg.bready_watchdog_timeout  = 300;

    cfg.directed_mode = cfg.MODE_RW_CONTENTION;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

rw_contention_axi_sram_test t_rw_contention_axi_sram_test = new("rw_contention_axi_sram_test");
