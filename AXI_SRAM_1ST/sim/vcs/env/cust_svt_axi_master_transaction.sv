`ifndef GUARD_CUST_SVT_AXI_MASTER_TRANSACTION_SV
`define GUARD_CUST_SVT_AXI_MASTER_TRANSACTION_SV

class cust_svt_axi_master_transaction extends svt_axi_master_transaction;
  constraint axi_sram_constraints {
    xact_type inside {svt_axi_transaction::READ, svt_axi_transaction::WRITE};
    burst_type == svt_axi_transaction::INCR;
    burst_length == 1;
    burst_size == svt_axi_transaction::BURST_SIZE_32BIT;
    data_before_addr == 0;
    addr[1:0] == 2'b00;
    addr inside {[0:1020]};
  }

  function new(svt_axi_port_configuration cfg = null);
    static vmm_log slog = new("cust_svt_axi_master_transaction", "class");
    super.new(slog, cfg);
  endfunction

  function vmm_data allocate();
    cust_svt_axi_master_transaction new_inst = new(port_cfg);
    allocate = new_inst;
  endfunction

  `vmm_class_factory(cust_svt_axi_master_transaction);
endclass

`endif
