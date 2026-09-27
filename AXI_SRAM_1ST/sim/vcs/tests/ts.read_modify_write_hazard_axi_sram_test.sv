class read_modify_write_hazard_axi_sram_test extends vmm_test;
  `vmm_typename(read_modify_write_hazard_axi_sram_test)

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

    cfg.directed_mode = cfg.MODE_READ_MODIFY_WRITE_HAZARD;
    cfg.read_modify_write_iters = 200;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

read_modify_write_hazard_axi_sram_test t_read_modify_write_hazard_axi_sram_test = new("read_modify_write_hazard_axi_sram_test");
