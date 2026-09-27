class arbiter_interleave_axi_sram_test extends vmm_test;
  `vmm_typename(arbiter_interleave_axi_sram_test)

  cust_svt_axi_system_configuration cfg;

  function new(string name);
    super.new(name);
  endfunction

  virtual function void gen_config_ph();
    cfg = new();
    cfg.awready_watchdog_timeout = 800;
    cfg.arready_watchdog_timeout = 800;
    cfg.rready_watchdog_timeout  = 800;
    cfg.bready_watchdog_timeout  = 800;

    // Short arbitration smoke: concurrent read/write launched together early.
    cfg.directed_mode = cfg.MODE_RW_CONTENTION;
    cfg.stall_max = 2;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

arbiter_interleave_axi_sram_test t_arbiter_interleave_axi_sram_test = new("arbiter_interleave_axi_sram_test");
