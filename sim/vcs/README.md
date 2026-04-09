# AXI SRAM VMM VIP Testbench (VCS)

This directory contains a simple VMM-based AXI testbench for `m_vlsi_axi4_sram` using Synopsys AXI VIP from `sim/vcs/lib`.

## Local Setup

`sim/vcs/lib/` and `sim/vcs/env/include/` are expected to be local, machine-specific setup and should not be pushed.

From repo root, create local VIP links:

```bash
mkdir -p sim/vcs/lib
ln -sfn "$VIP_AMBA_SVT_HOME" sim/vcs/lib/vip_amba_svt
ln -sfn "$VIP_SVT_HOME" sim/vcs/lib/vip_svt
ln -sfn "$VIP_COMMON_HOME" sim/vcs/lib/vip_common
```

Where:
- `VIP_AMBA_SVT_HOME`: your local Synopsys AXI AMBA SVT directory
- `VIP_SVT_HOME`: your local Synopsys SVT common directory
- `VIP_COMMON_HOME`: your local Synopsys VIP common directory

If your environment needs local include overrides (for example, toolchain-specific source compatibility mappings), add them under:

```text
sim/vcs/env/include/
```

Expected local override file names:
- `svt_loader_util.svi`
- `svt_event_util.svi`
- `svt_source_defines.svi`

## Files

- `env/top.sv`: testbench top, clock/reset, VIP interface instance
- `env/axi_dut_sv_wrapper.sv`: VIP interface to DUT pin-level wrapper
- `env/*`: VMM environment and custom AXI configuration/transaction classes
- `env/include/*`: local SVT include overrides (`svt_*`, optional and local-only)
- `tests/ts.basic_axi_sram_test.sv`: default VMM test
- `filelist.f`: RTL + testbench filelist
- `Makefile`: VCS build/run targets

## Run

From `sim/vcs`:

```bash
make run
```

To select another VMM test:

```bash
make run TEST=<vmm_test_name>
```

## Available Tests

- `basic_axi_sram_test`: single-beat INCR write/read directed check
- `burst_axi_sram_test`: INCR burst write/read directed check
- `fixed_burst_axi_sram_test`: FIXED burst write/read directed check
- `wrap_burst_axi_sram_test`: WRAP burst write/read directed check
- `wrap_unaligned_axi_sram_test`: WRAP burst with unaligned start address (`0x0000_0204`)
- `wrap_len2_axi_sram_test`: WRAP burst with minimum burst length (`2`)
- `wrap_len16_axi_sram_test`: WRAP burst with long burst length (`16`)
- `fixed_len16_axi_sram_test`: FIXED burst with long burst length (`16`)
- `incr_len16_boundary_axi_sram_test`: INCR burst (`16`) starting at boundary-crossing address (`0x0000_03F0`)
- `backpressure_axi_sram_test`: burst with W and R backpressure delays
- `rw_contention_axi_sram_test`: concurrent read/write contention stress
- `stress_random_mix_axi_sram_test`: randomized mixed traffic with scoreboard checks
- `long_backpressure_soak_axi_sram_test`: long soak with aggressive W/R backpressure
- `arbiter_fairness_soak_axi_sram_test`: sustained concurrent RW traffic with fairness guard
- `arbiter_interleave_axi_sram_test`: short arbitration smoke with immediate concurrent RW
- `reset_recovery_stress_axi_sram_test`: repeated reset pulse and post-reset data checks
- `boundary_wrap_mask_sweep_axi_sram_test`: INCR/WRAP sweep across SRAM mask boundaries
- `id_reorder_guard_axi_sram_test`: high-ID-entropy write/read guard checks
- `aw_w_skew_extreme_axi_sram_test`: extreme W-beat skew stress over INCR bursts
- `same_address_rw_hazard_axi_sram_test`: repeated same-address write/read hazard checks
- `ar_channel_back_to_back_axi_sram_test`: dense AR issuance with minimal gaps
- `fifo_near_full_stress_axi_sram_test`: drives FIFOs close to full to validate backpressure
- `id_wraparound_stress_axi_sram_test`: ID rollover and reuse across transaction windows
- `mixed_burst_type_random_axi_sram_test`: randomized INCR/FIXED/WRAP burst traffic mix
- `read_after_write_latency_sweep_axi_sram_test`: RAW behavior across varying latency spacing
- `address_aliasing_mask_stress_axi_sram_test`: alias-prone address patterns under SRAM mask
- `long_run_seeded_regression_axi_sram_test`: long seeded random stability run
- `aw_w_b_decoupled_extreme_axi_sram_test`: extreme decoupling between AW/W/B channels
- `outstanding_ar_exhaustion_axi_sram_test`: saturates outstanding read-address capacity
- `cross_mask_boundary_burst_axi_sram_test`: bursts that cross configured mask boundaries
- `same_id_concurrent_stress_axi_sram_test`: heavy overlap using the same AXI ID
- `full_sram_addr_space_sweep_axi_sram_test`: accesses across full SRAM address range
- `mid_burst_wvalid_stall_axi_sram_test`: injects WVALID stalls during active bursts
- `ar_aw_back_to_back_interleave_axi_sram_test`: tightly interleaved AR/AW sequences
- `read_stale_data_hazard_axi_sram_test`: checks stale-read hazards under contention
- `bresp_error_recovery_axi_sram_test`: response-error handling and recovery flow
- `burst_len_mixed_axi_sram_test`: randomized burst lengths in one scenario
- `max_id_stress_axi_sram_test`: stresses transactions at maximum supported IDs
- `dual_channel_saturation_axi_sram_test`: saturates read and write channels together
- `rapid_burst_type_switch_axi_sram_test`: frequent burst-type switching stress
- `arbiter_starvation_axi_sram_test`: starvation/fairness stress on arbitration
- `read_modify_write_hazard_axi_sram_test`: read-modify-write hazard sequencing checks
- `zero_delay_flood_axi_sram_test`: zero-delay high-rate request flood
- `alternating_rw_burst_len_axi_sram_test`: alternating read/write with varying burst lengths
- `id_reuse_pending_axi_sram_test`: ID reuse while prior transactions are still pending

Additional test (not part of `make run_all` default groups):
- `reset_mid_burst_axi_sram_test`: asserts reset in the middle of active bursts

## Run Commands

From `sim/vcs`:

```bash
make run TEST=<TEST_NAME>
```

Or use the built-in Make target (build once, run all tests, logs in `logs/`):

```bash
make run_all
```

`run_all` prints a per-test `PASS/FAIL/UNKNOWN` table and a summary line.

## Current Validation Status

- Current local regression status: all listed tests passed in this environment.
- Synopsys VIP package version used for this result: `R-2020.12` (`vip_amba_svt`, `vip_svt`, `vip_common`).
- Note: exact results can vary by simulator/toolchain/VIP installation and local override files.

Extended run-all including additional coverage tests:

```bash
make run_all_2
```
