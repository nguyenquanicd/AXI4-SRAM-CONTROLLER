`timescale 1ns/1ps

`include "svt_axi_if.svi"
`include "axi_dut_sv_wrapper.sv"
`include "axi_svt_vmm_basic_tb.sv"

module test_top;
  parameter int simulation_cycle = 10;
  reg SystemClock;

  svt_axi_if axi_if();
  axi_svt_basic basic_tb();

  assign axi_if.common_aclk = SystemClock;

  axi_dut_sv_wrapper dut_wrapper(axi_if);

`ifdef WAVES_FSDB
  initial begin
    $fsdbDumpfile("test_top.fsdb");
    $fsdbDumpvars(0, test_top);
  end
`elsif WAVES_VCD
  initial begin
    $dumpfile("test_top.vcd");
    $dumpvars(0, test_top);
  end
`endif

  initial begin
    SystemClock = 1'b0;
    forever #(simulation_cycle/2) SystemClock = ~SystemClock;
  end

  initial begin
    axi_if.master_if[0].aresetn <= 1'b1;

    repeat (10) @(posedge SystemClock);
    axi_if.master_if[0].aresetn <= 1'b0;

    repeat (10) @(posedge SystemClock);
    axi_if.master_if[0].aresetn <= 1'b1;
  end

endmodule
