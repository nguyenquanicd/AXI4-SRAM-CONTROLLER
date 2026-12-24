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
- `max_burst_len256_axi_sram_test`: full 256-beat INCR burst (AWLEN/ARLEN = 255) — regression for the AXFSM beat-counter overflow that previously wrapped and silently dropped the whole burst
- `bfifo_overflow_backpressure_axi_sram_test`: holds BREADY low while queuing more completed write bursts than BFIFO depth — regression for the missing BFIFO back-pressure that previously dropped BRESP entries when BFIFO was full
- `narrow_transfer_axi_sram_test`: BURST_SIZE_8BIT (1 byte/beat) INCR burst — regression for AxSIZE-based address stride in the AXFSM (narrow-transfer feature)
- `wstrb_partial_write_axi_sram_test`: full word write followed by a WSTRB-masked partial write (2 of 4 byte lanes) to the same word — regression for WSTRB threading into the SRAM write path
- `misaligned_addr_slverr_axi_sram_test`: 2-beat WRAP write of full-width (4-byte) beats at a non-4-byte-aligned address (unaligned INCR is legal and returns OKAY) — regression for the alignment check, expects BRESP=SLVERR, *and* (NOTE-005) that the containing word's SRAM contents are left untouched (baselined before, read back after, must still match the baseline, not the rejected write data). Depends on the VIP allowing a protocol-illegal address through to the DUT; see the task's header comment in `env/axi_svt_basic_env.sv`.
- `wrap_window_spec_check_axi_sram_test`: 4-beat/32-bit WRAP burst at `0x88` — regression for the WRAP-address bug (`m_vlsi_axfsm`'s `addr_wrap` behaved like INCR instead of wrapping within the `size*len` window). Writes a known baseline across `0x80..0x9C`, issues the WRAP burst, then reads the whole region back and checks every beat landed at the spec-correct address (`0x88,0x8C,0x80,0x84`) *and* that `0x90`/`0x94` — the addresses the old bug would have overwritten — are untouched.

Additional tests (not part of `make run_all` default groups):
- `multibank_concurrency_check_2banks_axi_sram_test` / `_4banks_`: `PARA_NUM_BANKS>1` regression —
  writes one baseline word per bank, then checks a concurrent write+read to different banks and to the
  same bank (arbiter tie-break) both complete correctly. Requires a build compiled with
  `-pvalue+axi_dut_sv_wrapper.PARA_NUM_BANKS=2` / `=4` respectively (run via `make run_multibank`, not
  `make run TEST=...` against the default build — the bank-address math in the test is meaningless
  against a `PARA_NUM_BANKS=1` build).
- `reset_mid_burst_axi_sram_test`: asserts reset in the middle of active bursts. Kept out of the default
  `ALL_TESTS_*` groups because the VIP master stops issuing further transactions after a reset that
  lands a few cycles into an in-progress write — a VIP-side behavior, not a DUT defect — so this test
  can hang/timeout rather than cleanly PASS/FAIL under `run_all`'s automated table. Run it individually
  with `make run TEST=reset_mid_burst_axi_sram_test` and inspect the log by hand instead.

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

- **All 51 tests across `ALL_TESTS_1`-`ALL_TESTS_5` pass** (`make run_all_1` through `make run_all_5`
  run separately, each within its own timeout — the full set doesn't reliably finish in one `make
  run_all` invocation inside a 10-minute wall-clock budget, though nothing prevents running it that way
  given enough time). This includes the 2 bug-fix regression tests, the 3 narrow-transfer/WSTRB/SLVERR
  feature tests, the WRAP-address-fix regression test (`wrap_window_spec_check_axi_sram_test`), and the
  extended `misaligned_addr_slverr_axi_sram_test` (now also checks the SLVERR write was suppressed, see
  NOTE-005 below) in `ALL_TESTS_5`. **Confirmed 2026-09-26** against the WRAP-address fix
  (`rtl/m_vlsi_axfsm.sv` `addr_wrap` + the matching `env/axi_svt_basic_env.sv` `next_addr()` fix) and the
  SLVERR-write-suppression fix (`rtl/m_vlsi_sram_misc.sv` `o_sram_we` gated on `~wr_err_field`).
- Getting a clean run required two RTL-adjacent fixes discovered only by actually running the suite
  (not visible from code review or hand-trace):
  - `sim/vcs/env/m_vlsi_sram_sp.sv` (behavioral SRAM model): adding proper word+byte-lane addressing for
    WSTRB support initially widened the model's byte-address wraparound boundary from 1024 to 4096
    bytes, breaking several directed tests that implicitly depend on the original 1024-byte wraparound.
    Fixed by keeping `PARA_SRAM_DEPTH` as a byte count and deriving the actual word-array size from it
    (`PARA_WORD_DEPTH = PARA_SRAM_DEPTH / PARA_STRB_WD`).
  - `rtl/m_vlsi_sram_misc.sv`: the bank-hash grant logic's `PARA_NUM_BANKS=1` case is a dedicated
    `generate` branch that reuses the pre-bank-hashing grant formula verbatim, rather than a unified
    formula that's merely algebraically equivalent at `PARA_NUM_BANKS=1` — the unified version passed
    hand-trace but caused real data corruption in 4 tests under simulation. See the main `README.md`'s
    SRAM Banking section for the full story.
  - Also had to add the 5 new `ts.*.sv` test files to the explicit `` `include `` list in
    `env/axi_svt_vmm_basic_tb.sv` — adding a file under `tests/` alone doesn't register it as a runnable
    VMM test.
- **`PARA_NUM_BANKS > 1` now has directed coverage**: `multibank_concurrency_check_2banks_axi_sram_test`
  / `_4banks_` (see `make run_multibank` below). Each writes one baseline word per bank (bank(addr) =
  addr[BYTE_LSB+:BANK_WD] ^ addr[ADDR_WD-1-:BANK_WD], which reduces to `(addr>>2) & (N-1)` for the small
  word-aligned test addresses used here), then checks a concurrent write+read to *different* banks and a
  concurrent write+read to the *same* bank (arbiter tie-break) both complete with correct data.
  **Confirmed 2026-09-26**: both pass (`make run_multibank`, `PARA_NUM_BANKS=2` and `=4`).
- Synopsys VIP package version used for the last confirmed result: `R-2020.12` (`vip_amba_svt`,
  `vip_svt`, `vip_common`).
- Note: exact results can vary by simulator/toolchain/VIP installation and local override files.

Extended run-all including additional coverage tests:

```bash
make run_all_2
```

Run just the newest regression tests (256-beat burst + BFIFO back-pressure fixes, narrow-transfer/
WSTRB/SLVERR features, WRAP-address fix):

```bash
make run_all_5
```

Run the `PARA_NUM_BANKS > 1` directed tests (builds twice, once per bank count — see `NUM_BANKS` in
`Makefile`; leaves the tree compiled for `NUM_BANKS=4` afterward, run `make build` with no `NUM_BANKS`
to get back to the default `NUM_BANKS=1` single-bank build before running any other target):

```bash
make run_multibank
```
