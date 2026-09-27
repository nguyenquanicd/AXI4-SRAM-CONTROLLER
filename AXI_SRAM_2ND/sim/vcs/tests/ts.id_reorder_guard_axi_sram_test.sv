class id_reorder_guard_axi_sram_test extends vmm_test;
  `vmm_typename(id_reorder_guard_axi_sram_test)

  cust_svt_axi_system_configuration cfg;

  function new(string name);
    super.new(name);
  endfunction

  virtual function void gen_config_ph();
    cfg = new();
    cfg.awready_watchdog_timeout = 900;
    cfg.arready_watchdog_timeout = 900;
    cfg.rready_watchdog_timeout  = 900;
    cfg.bready_watchdog_timeout  = 900;

    cfg.directed_mode = cfg.MODE_ID_REORDER_GUARD;
    cfg.stress_iters = 64;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

id_reorder_guard_axi_sram_test t_id_reorder_guard_axi_sram_test = new("id_reorder_guard_axi_sram_test");
