// Requires a build compiled with
// -pvalue+axi_dut_sv_wrapper.PARA_NUM_BANKS=2 (see sim/vcs/Makefile's
// NUM_BANKS var / `make run_multibank`). Running this against a default
// (PARA_NUM_BANKS=1) build is meaningless -- the bank-address math below
// assumes 2 independent banks actually exist.
class multibank_concurrency_check_2banks_axi_sram_test extends vmm_test;
  `vmm_typename(multibank_concurrency_check_2banks_axi_sram_test)

  cust_svt_axi_system_configuration cfg;

  function new(string name);
    super.new(name);
  endfunction

  virtual function void gen_config_ph();
    cfg = new();
    cfg.awready_watchdog_timeout = 200;
    cfg.arready_watchdog_timeout = 200;
    cfg.rready_watchdog_timeout  = 200;
    cfg.bready_watchdog_timeout  = 200;

    cfg.directed_mode = cfg.MODE_MULTIBANK_CONCURRENCY_CHECK;
    cfg.multibank_num_banks = 2;

    vmm_opts::set_object("env:cfg", cfg);
  endfunction
endclass

multibank_concurrency_check_2banks_axi_sram_test t_multibank_concurrency_check_2banks_axi_sram_test =
    new("multibank_concurrency_check_2banks_axi_sram_test");
