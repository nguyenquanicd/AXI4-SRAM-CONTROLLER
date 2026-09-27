VIP_AMBA_HOME ?= ./lib/vip_amba_svt
VIP_SVT_HOME  ?= ./lib/vip_svt
VIP_COMMON_HOME ?= ./lib/vip_common
VIP_DW_ROOT   ?= ./lib/dw_vip_root
VCS           ?= vcs
VERDI_HOME    ?= /tools/Synopsys/verdi/X-2025.06
NOVAS_PLI_DIR ?= $(VERDI_HOME)/share/PLI/VCS/linux64

TOP           ?= test_top
TEST          ?= basic_axi_sram_test
VERA_PLATFORM ?= linux64
DESIGNWARE_HOME ?= $(abspath $(VIP_DW_ROOT))

# PARA_NUM_BANKS is a compile-time parameter on axi_dut_sv_wrapper (its
# generate-for bank-instantiation loop needs to know N at elaboration), so
# selecting it means a full rebuild -- `make build NUM_BANKS=4` -- not a
# runtime plusarg. NUM_BANKS=1 (the default) omits the override entirely,
# reproducing the exact single-bank build every other target uses.
NUM_BANKS ?= 1
PVALUE_FLAGS = $(if $(filter 1,$(NUM_BANKS)),,-pvalue+axi_dut_sv_wrapper.PARA_NUM_BANKS=$(NUM_BANKS))

VCS_FLAGS = -full64 -sverilog -ntb_opts rvm -timescale=1ns/1ps \
	-kdb \
	-debug_access+all \
	+define+WAVES_FSDB \
	+incdir+. \
	+incdir+./env/include \
	+incdir+$(VIP_AMBA_HOME)/sverilog/include \
	+incdir+$(VIP_AMBA_HOME)/sverilog/src/vcs \
	+incdir+$(VIP_AMBA_HOME)/sverilog/src/com \
	+incdir+$(VIP_SVT_HOME)/sverilog/include \
	+incdir+$(VIP_SVT_HOME)/sverilog/src/vcs \
	+incdir+$(VIP_SVT_HOME)/sverilog/src/com \
	$(PVALUE_FLAGS) \
	-l comp.log

RUN_FLAGS = +vmm_test=$(TEST) -l sim.log

ALL_TESTS_1 ?= \
	basic_axi_sram_test \
	burst_axi_sram_test \
	fixed_burst_axi_sram_test \
	wrap_burst_axi_sram_test \
	wrap_unaligned_axi_sram_test \
	wrap_len2_axi_sram_test \
	wrap_len16_axi_sram_test \
	fixed_len16_axi_sram_test \
	incr_len16_boundary_axi_sram_test \
	backpressure_axi_sram_test \
	rw_contention_axi_sram_test \
	stress_random_mix_axi_sram_test \
	long_backpressure_soak_axi_sram_test \
	arbiter_fairness_soak_axi_sram_test \
	arbiter_interleave_axi_sram_test \
	reset_recovery_stress_axi_sram_test \
	boundary_wrap_mask_sweep_axi_sram_test \
	id_reorder_guard_axi_sram_test

ALL_TESTS_2 ?= \
	aw_w_skew_extreme_axi_sram_test \
	same_address_rw_hazard_axi_sram_test \
	ar_channel_back_to_back_axi_sram_test \
	fifo_near_full_stress_axi_sram_test \
	id_wraparound_stress_axi_sram_test \
	mixed_burst_type_random_axi_sram_test \
	read_after_write_latency_sweep_axi_sram_test \
	address_aliasing_mask_stress_axi_sram_test \
	long_run_seeded_regression_axi_sram_test

ALL_TESTS_3 ?= \
	aw_w_b_decoupled_extreme_axi_sram_test \
	outstanding_ar_exhaustion_axi_sram_test \
	cross_mask_boundary_burst_axi_sram_test \
	same_id_concurrent_stress_axi_sram_test \
	full_sram_addr_space_sweep_axi_sram_test \
	mid_burst_wvalid_stall_axi_sram_test \
	ar_aw_back_to_back_interleave_axi_sram_test \
	read_stale_data_hazard_axi_sram_test \
	bresp_error_recovery_axi_sram_test

ALL_TESTS_4 ?= \
	burst_len_mixed_axi_sram_test \
	max_id_stress_axi_sram_test \
	dual_channel_saturation_axi_sram_test \
	rapid_burst_type_switch_axi_sram_test \
	arbiter_starvation_axi_sram_test \
	read_modify_write_hazard_axi_sram_test \
	zero_delay_flood_axi_sram_test \
	alternating_rw_burst_len_axi_sram_test \
	id_reuse_pending_axi_sram_test

ALL_TESTS_5 ?= \
	max_burst_len256_axi_sram_test \
	bfifo_overflow_backpressure_axi_sram_test \
	narrow_transfer_axi_sram_test \
	wstrb_partial_write_axi_sram_test \
	misaligned_addr_slverr_axi_sram_test \
	wrap_window_spec_check_axi_sram_test

ALL_TESTS = $(ALL_TESTS_1) $(ALL_TESTS_2) $(ALL_TESTS_3) $(ALL_TESTS_4) $(ALL_TESTS_5)

.PHONY: check_vip_env prep_vip_links build run run_all run_all_1 run_all_2 run_all_3 run_all_4 run_all_5 run_multibank clean

# `?=` only applies when a variable is completely UNSET -- an exported but
# EMPTY VIP_*_HOME (e.g. `export VIP_SVT_HOME=`) still counts as "set" to
# Make, silently overriding the default with "" and breaking the symlinks
# below with a confusing error. Fail fast with a clear message instead.
check_vip_env:
	@test -n "$(VIP_AMBA_HOME)" || { echo "ERROR: VIP_AMBA_HOME is empty -- an exported empty env var overrides the Makefile default. unset it, or pass VIP_AMBA_HOME=./lib/vip_amba_svt (or your local path) explicitly."; exit 1; }
	@test -n "$(VIP_SVT_HOME)" || { echo "ERROR: VIP_SVT_HOME is empty -- see VIP_AMBA_HOME message above."; exit 1; }
	@test -n "$(VIP_COMMON_HOME)" || { echo "ERROR: VIP_COMMON_HOME is empty -- see VIP_AMBA_HOME message above."; exit 1; }

prep_vip_links: check_vip_env
	mkdir -p csrc
	ln -sfn ../lib csrc/lib
	mkdir -p $(VIP_DW_ROOT)/vip/svt/common
	mkdir -p $(VIP_DW_ROOT)/vip/svt/amba_svt
	mkdir -p $(VIP_DW_ROOT)/vip/common
	rm -f $(VIP_DW_ROOT)/vip/svt/common/latest_include
	ln -sfn $(abspath $(VIP_SVT_HOME)) $(VIP_DW_ROOT)/vip/svt/common/latest
	ln -sfn $(abspath $(VIP_SVT_HOME)) $(VIP_DW_ROOT)/vip/svt/common/R-2020.12
	ln -sfn $(abspath $(VIP_AMBA_HOME)) $(VIP_DW_ROOT)/vip/svt/amba_svt/R-2020.12
	ln -sfn $(abspath $(VIP_AMBA_HOME)) $(VIP_DW_ROOT)/vip/svt/amba_svt/latest
	ln -sfn $(abspath $(VIP_COMMON_HOME)) $(VIP_DW_ROOT)/vip/common/latest
	ln -sfn $(abspath $(VIP_COMMON_HOME)) $(VIP_DW_ROOT)/vip/common/R-2020.12

build: prep_vip_links
	VERDI_HOME=$(VERDI_HOME) DESIGNWARE_HOME=$(DESIGNWARE_HOME) VERA_PLATFORM=$(VERA_PLATFORM) $(VCS) $(VCS_FLAGS) -f filelist.f -top $(TOP)

run: build
	VERDI_HOME=$(VERDI_HOME) DESIGNWARE_HOME=$(DESIGNWARE_HOME) VERA_PLATFORM=$(VERA_PLATFORM) ./simv $(RUN_FLAGS)

run_all: build
	@mkdir -p logs
	@pass=0; fail=0; unknown=0; \
	printf "%-35s %s\n" "TEST" "RESULT"; \
	printf "%-35s %s\n" "-----------------------------------" "------"; \
	for t in $(ALL_TESTS); do \
	  VERDI_HOME=$(VERDI_HOME) DESIGNWARE_HOME=$(DESIGNWARE_HOME) VERA_PLATFORM=$(VERA_PLATFORM) \
	    ./simv +vmm_test=$$t -l logs/$$t.log >/dev/null 2>&1; \
	  rc=$$?; \
	  if [ $$rc -ne 0 ]; then \
	    result="FAIL"; fail=$$((fail+1)); \
	  elif grep -q "Simulation PASSED" logs/$$t.log; then \
	    result="PASS"; pass=$$((pass+1)); \
	  else \
	    result="UNKNOWN"; unknown=$$((unknown+1)); \
	  fi; \
	  printf "%-35s %s\n" "$$t" "$$result"; \
	done; \
	echo "Summary: PASS=$$pass FAIL=$$fail UNKNOWN=$$unknown"; \
	test $$fail -eq 0 -a $$unknown -eq 0

run_all_1: build
	@mkdir -p logs
	@pass=0; fail=0; unknown=0; \
	printf "%-35s %s\n" "TEST" "RESULT"; \
	printf "%-35s %s\n" "-----------------------------------" "------"; \
	for t in $(ALL_TESTS_1); do \
	  VERDI_HOME=$(VERDI_HOME) DESIGNWARE_HOME=$(DESIGNWARE_HOME) VERA_PLATFORM=$(VERA_PLATFORM) \
	    ./simv +vmm_test=$$t -l logs/$$t.log >/dev/null 2>&1; \
	  rc=$$?; \
	  if [ $$rc -ne 0 ]; then \
	    result="FAIL"; fail=$$((fail+1)); \
	  elif grep -q "Simulation PASSED" logs/$$t.log; then \
	    result="PASS"; pass=$$((pass+1)); \
	  else \
	    result="UNKNOWN"; unknown=$$((unknown+1)); \
	  fi; \
	  printf "%-35s %s\n" "$$t" "$$result"; \
	done; \
	echo "Summary: PASS=$$pass FAIL=$$fail UNKNOWN=$$unknown"; \
	test $$fail -eq 0 -a $$unknown -eq 0

run_all_2: build
	@mkdir -p logs
	@pass=0; fail=0; unknown=0; \
	printf "%-35s %s\n" "TEST" "RESULT"; \
	printf "%-35s %s\n" "-----------------------------------" "------"; \
	for t in $(ALL_TESTS_2); do \
	  VERDI_HOME=$(VERDI_HOME) DESIGNWARE_HOME=$(DESIGNWARE_HOME) VERA_PLATFORM=$(VERA_PLATFORM) \
	    ./simv +vmm_test=$$t -l logs/$$t.log >/dev/null 2>&1; \
	  rc=$$?; \
	  if [ $$rc -ne 0 ]; then \
	    result="FAIL"; fail=$$((fail+1)); \
	  elif grep -q "Simulation PASSED" logs/$$t.log; then \
	    result="PASS"; pass=$$((pass+1)); \
	  else \
	    result="UNKNOWN"; unknown=$$((unknown+1)); \
	  fi; \
	  printf "%-35s %s\n" "$$t" "$$result"; \
	done; \
	echo "Summary: PASS=$$pass FAIL=$$fail UNKNOWN=$$unknown"; \
	test $$fail -eq 0 -a $$unknown -eq 0

run_all_3: build
	@mkdir -p logs
	@pass=0; fail=0; unknown=0; \
	printf "%-45s %s\n" "TEST" "RESULT"; \
	printf "%-45s %s\n" "---------------------------------------------" "------"; \
	for t in $(ALL_TESTS_3); do \
	  VERDI_HOME=$(VERDI_HOME) DESIGNWARE_HOME=$(DESIGNWARE_HOME) VERA_PLATFORM=$(VERA_PLATFORM) \
	    ./simv +vmm_test=$$t -l logs/$$t.log >/dev/null 2>&1; \
	  rc=$$?; \
	  if [ $$rc -ne 0 ]; then \
	    result="FAIL"; fail=$$((fail+1)); \
	  elif grep -q "Simulation PASSED" logs/$$t.log; then \
	    result="PASS"; pass=$$((pass+1)); \
	  else \
	    result="UNKNOWN"; unknown=$$((unknown+1)); \
	  fi; \
	  printf "%-45s %s\n" "$$t" "$$result"; \
	done; \
	echo "Summary: PASS=$$pass FAIL=$$fail UNKNOWN=$$unknown"; \
	test $$fail -eq 0 -a $$unknown -eq 0

run_all_4: build
	@mkdir -p logs
	@pass=0; fail=0; unknown=0; \
	printf "%-45s %s\n" "TEST" "RESULT"; \
	printf "%-45s %s\n" "---------------------------------------------" "------"; \
	for t in $(ALL_TESTS_4); do \
	  VERDI_HOME=$(VERDI_HOME) DESIGNWARE_HOME=$(DESIGNWARE_HOME) VERA_PLATFORM=$(VERA_PLATFORM) \
	    ./simv +vmm_test=$$t -l logs/$$t.log >/dev/null 2>&1; \
	  rc=$$?; \
	  if [ $$rc -ne 0 ]; then \
	    result="FAIL"; fail=$$((fail+1)); \
	  elif grep -q "Simulation PASSED" logs/$$t.log; then \
	    result="PASS"; pass=$$((pass+1)); \
	  else \
	    result="UNKNOWN"; unknown=$$((unknown+1)); \
	  fi; \
	  printf "%-45s %s\n" "$$t" "$$result"; \
	done; \
	echo "Summary: PASS=$$pass FAIL=$$fail UNKNOWN=$$unknown"; \
	test $$fail -eq 0 -a $$unknown -eq 0

run_all_5: build
	@mkdir -p logs
	@pass=0; fail=0; unknown=0; \
	printf "%-45s %s\n" "TEST" "RESULT"; \
	printf "%-45s %s\n" "---------------------------------------------" "------"; \
	for t in $(ALL_TESTS_5); do \
	  VERDI_HOME=$(VERDI_HOME) DESIGNWARE_HOME=$(DESIGNWARE_HOME) VERA_PLATFORM=$(VERA_PLATFORM) \
	    ./simv +vmm_test=$$t -l logs/$$t.log >/dev/null 2>&1; \
	  rc=$$?; \
	  if [ $$rc -ne 0 ]; then \
	    result="FAIL"; fail=$$((fail+1)); \
	  elif grep -q "Simulation PASSED" logs/$$t.log; then \
	    result="PASS"; pass=$$((pass+1)); \
	  else \
	    result="UNKNOWN"; unknown=$$((unknown+1)); \
	  fi; \
	  printf "%-45s %s\n" "$$t" "$$result"; \
	done; \
	echo "Summary: PASS=$$pass FAIL=$$fail UNKNOWN=$$unknown"; \
	test $$fail -eq 0 -a $$unknown -eq 0

# PARA_NUM_BANKS > 1 regression (ISSUE-003): each bank count needs its own
# compile (see NUM_BANKS/PVALUE_FLAGS above), so this builds and runs the
# matching directed test once per bank count rather than looping ALL_TESTS
# against a single build like run_all_* does.
run_multibank:
	@mkdir -p logs
	@pass=0; fail=0; unknown=0; \
	printf "%-45s %s\n" "TEST (NUM_BANKS)" "RESULT"; \
	printf "%-45s %s\n" "---------------------------------------------" "------"; \
	for spec in "2:multibank_concurrency_check_2banks_axi_sram_test" \
	            "4:multibank_concurrency_check_4banks_axi_sram_test"; do \
	  nb=$${spec%%:*}; t=$${spec#*:}; \
	  $(MAKE) build NUM_BANKS=$$nb >logs/build_banks$$nb.log 2>&1; \
	  if [ $$? -ne 0 ]; then \
	    printf "%-45s %s\n" "$$t (build)" "FAIL"; fail=$$((fail+1)); continue; \
	  fi; \
	  VERDI_HOME=$(VERDI_HOME) DESIGNWARE_HOME=$(DESIGNWARE_HOME) VERA_PLATFORM=$(VERA_PLATFORM) \
	    ./simv +vmm_test=$$t -l logs/$$t.log >/dev/null 2>&1; \
	  rc=$$?; \
	  if [ $$rc -ne 0 ]; then \
	    result="FAIL"; fail=$$((fail+1)); \
	  elif grep -q "Simulation PASSED" logs/$$t.log; then \
	    result="PASS"; pass=$$((pass+1)); \
	  else \
	    result="UNKNOWN"; unknown=$$((unknown+1)); \
	  fi; \
	  printf "%-45s %s\n" "$$t" "$$result"; \
	done; \
	echo "Summary: PASS=$$pass FAIL=$$fail UNKNOWN=$$unknown"; \
	test $$fail -eq 0 -a $$unknown -eq 0

clean:
	rm -rf simv simv.daidir csrc ucli.key *.log *.vpd *.vcd DVEfiles novas* *.fsdb
