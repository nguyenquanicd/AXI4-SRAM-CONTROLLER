class bfifo_overflow_backpressure_axi_sram_test extends vmm_test;
  `vmm_typename(bfifo_overflow_backpressure_axi_sram_test)

  cust_svt_axi_system_configuration cfg;

  function new(string name);
    super.new(name);
  endfunction

  virtual function void gen_config_ph();
    cfg = new();
    cfg.awready_watchdog_timeout = 2000;
    cfg.arready_watchdog_timeout = 2000;
    cfg.rready_watchdog_timeout  = 2000;
    cfg.bready_watchdog_timeout  = 2000;

    cfg.directed_mode = cfg.MODE_BFIFO_OVERFLOW_BACKPRESSURE;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

bfifo_overflow_backpressure_axi_sram_test t_bfifo_overflow_backpressure_axi_sram_test = new("bfifo_overflow_backpressure_axi_sram_test");
