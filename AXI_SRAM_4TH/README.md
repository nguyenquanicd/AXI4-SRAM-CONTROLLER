# AXI_SRAM_4TH

## Contents / Mục lục

- [1. Overview / Tổng quan](#1-overview--tổng-quan)
- [2. Features / Tính năng](#2-features--tính-năng)
- [3. Parameters / Tham số](#3-parameters--tham-số)
- [4. Block diagram / Sơ đồ khối](#4-block-diagram--sơ-đồ-khối)
- [5. Directory structure / Cấu trúc thư mục](#5-directory-structure--cấu-trúc-thư-mục)
- [6. Verification status / Trạng thái kiểm tra](#6-verification-status--trạng-thái-kiểm-tra)
- [7. Documents / Tài liệu](#7-documents--tài-liệu)
- [8. Author and revision / Tác giả và phiên bản](#8-author-and-revision--tác-giả-và-phiên-bản)

## 1. Overview / Tổng quan

**EN:** AXI_SRAM_4TH is a bridge from one AXI4 manager to on-chip SRAM, with one clock and one reset. It is derived from [AXI_SRAM_3RD](../AXI_SRAM_3RD/REVIEW.md) and adds read-modify-write (RMW) for SRAM macros without write strobes, error correction with the word address in the code, and optional safety mechanisms. With the default parameters it behaves like AXI_SRAM_3RD; the only port change is four added alarm outputs. The RTL is verified by simulation. Static timing analysis, clock and reset domain crossing checks, gate-level simulation and synthesis with a real library have not been run.

**VI:** AXI_SRAM_4TH là cầu nối từ một AXI4 manager tới SRAM trên chip, dùng một clock và một reset. IP phát triển từ [AXI_SRAM_3RD](../AXI_SRAM_3RD/REVIEW.md) và thêm read-modify-write (RMW) cho macro SRAM không có write strobe, sửa lỗi ECC có đưa địa chỉ word vào mã, và các cơ chế an toàn tùy chọn. Với tham số mặc định, IP hoạt động như AXI_SRAM_3RD; thay đổi duy nhất về port là bốn ngõ ra cảnh báo. RTL đã được kiểm tra bằng mô phỏng. Chưa chạy phân tích timing tĩnh, kiểm tra clock/reset domain crossing, mô phỏng gate-level và tổng hợp với thư viện thật.

> **EN:** The ASIL-B and ASIL-D names describe the mechanisms and a measured fault-injection result. They are not an ISO 26262 certification.
>
> **VI:** Tên ASIL-B và ASIL-D chỉ mô tả các cơ chế và kết quả tiêm lỗi đo được, không phải chứng nhận ISO 26262.

## 2. Features / Tính năng

| Group / Nhóm | Feature / Tính năng | Status / Trạng thái |
|---|---|---|
| Interface | AXI4 subordinate with INCR, WRAP and FIXED bursts up to 256 beats, narrow transfers and `WSTRB` | Implemented |
| Interface | Unaligned INCR and FIXED start addresses are accepted | Implemented |
| Interface | SLVERR and no SRAM write for an `AxSIZE` wider than the bus, the reserved burst type and a misaligned WRAP | Implemented |
| Interface | AR transaction queue, depth set by `PARA_AR_QUEUE_DEPTH` | Implemented |
| Function | Parallel SRAM banks, a power of 2; tested with 1, 2 and 4 | Implemented |
| Function | RMW for macros without write strobes: 3 cycles per partial beat, or 2 cycles with `PARA_RMW_FAST=1` (ECC off) | Implemented |
| Function | SEC-DED ECC that covers the word address; an uncorrectable error returns SLVERR and is not written back | Implemented |
| Safety, level 1 | ECC, FIFO entry and pointer parity, head-state parity, RMW phase and return-path checks, read-credit check, arbitration watchdog | Implemented |
| Safety, level 2 | Per-byte FIFO parity, lockstep copies of the control logic, duplicated ECC encoder and decoder with checked use flags | Implemented |
| Safety | Alarm outputs `o_safe_ce`, `o_safe_ue`, `o_safe_flt` and `o_safe_src[7:0]`; the last two are sticky until reset | Implemented |
| Interface | Exclusive and locked access; detection of a 4 KB crossing or a wrong `WLAST` | Not supported |
| Safety | Input to clear the sticky alarms; background scrubbing of the SRAM | Not supported |
| Integration | Reset synchroniser, scan ports, memory BIST interface | Not supported |

### Performance / Hiệu năng

| Item / Mục | Result / Kết quả |
|---|---|
| Single write, read latency | 3 cycles, 5 cycles |
| Single partial write (RMW) | 5 cycles; 4 with `PARA_RMW_FAST=1` |
| Full-word burst streams | about 1 beat per cycle |
| Partial-write stream | about 0.33 beat per cycle; 0.5 with `PARA_RMW_FAST=1` |
| Logic depth (yosys estimate, not timing analysis; budget 18 levels) | default 15, FAST 18, level 1 with 2 banks 20, level 2 with 1 bank 19, level 2 with 2 banks 20 |

Sources / Nguồn: [design description](doc/DESIGN.md) sections 4 and 8, [bug fix report](doc/BUG_FIX_REPORT.md) section 7.

### Known limits / Giới hạn đã biết

**EN:** Safety levels 1 and 2 need ECC, a code word of at most 32 bits and 32-bit data; an `initial $error` reports other settings in simulation only. The safety configurations listed above exceed the logic-depth budget of 18, so timing must be confirmed with a real library. In a 4-state simulator at level 2, reading a word that was never written makes `o_safe_src[7]` unknown, so the SRAM must be initialised first. All limits are in section 11 of the [design description](doc/DESIGN.md).

**VI:** Mức an toàn 1 và 2 cần bật ECC, code word tối đa 32 bit và dữ liệu 32 bit; `initial $error` chỉ báo cấu hình sai khi mô phỏng. Các cấu hình an toàn nêu trên vượt ngân sách độ sâu logic 18 mức, nên phải xác nhận timing bằng thư viện thật. Với trình mô phỏng 4 trạng thái ở mức 2, đọc một word chưa từng ghi làm `o_safe_src[7]` thành không xác định, vì vậy phải khởi tạo SRAM trước. Toàn bộ giới hạn nằm ở mục 11 của [tài liệu thiết kế](doc/DESIGN.md).

## 3. Parameters / Tham số

Top module / Module top: `m_vlsi_axi4_sram`

| Parameter / Tham số | Default / Mặc định | Valid values / Giá trị hợp lệ | Description / Mô tả |
|---|---|---|---|
| `PARA_DATA_WD` | `32` | 8, 16, 32, 64; at most 32 at safety level 1 or 2 | AXI data width in bits; the system testbench covers 32 and 64 |
| `PARA_ADDR_WD` | `32` | Not stated in the design description | AXI address width in bits |
| `PARA_ID_WD` | `4` | Not stated in the design description | AXI ID width in bits |
| `PARA_LEN_WD` | `8` | 8 for AXI4 | Width of `AxLEN` |
| `PARA_FIFO_DEPTH` | `8` | Power of 2 | Default depth of the W, R and B FIFOs |
| `PARA_NUM_BANKS` | `1` | Power of 2; others stop the elaboration | Number of parallel SRAM banks |
| `PARA_WFIFO_DEPTH` | `PARA_FIFO_DEPTH` | Power of 2 | Depth of the W FIFO |
| `PARA_RFIFO_DEPTH` | `PARA_FIFO_DEPTH` | Power of 2; at least 4 for 1 beat per cycle | Depth of the R FIFO |
| `PARA_BFIFO_DEPTH` | `PARA_FIFO_DEPTH` | Power of 2 | Depth of the B FIFO |
| `PARA_INC_WD` | `12` | 12 for the 4 KB rule; `PARA_ADDR_WD` for no window | Address bits that may change inside a burst |
| `PARA_AR_QUEUE_DEPTH` | `4` | 0 = no queue; 4 is the tested depth | Depth of the AR transaction queue |
| `PARA_SRAM_BYTE_WE` | `1` | 0, 1 | 1: the macro has write strobes. 0: no strobes, a partial write becomes an RMW |
| `PARA_RMW_FAST` | `0` | 0, 1; 1 needs ECC off | 0: 3-cycle RMW with a registered merge. 1: 2-cycle RMW |
| `PARA_SRAM_IDX_WD` | `10` | `PARA_ECC_GRAN` + index width at most 128 | Word-address bits that the macro decodes; part of the ECC |
| `PARA_ECC_EN` | `0` | 0, 1 | 1: SEC-DED ECC, check bits stored next to the data |
| `PARA_ECC_GRAN` | `32` | 8, 16, 32, 64; divides `PARA_DATA_WD`; at most 32 at safety level 1 or 2 | Data bits per ECC code word |
| `PARA_SAFETY_LEVEL` | `0` | 0, 1, 2; 1 and 2 need `PARA_ECC_EN=1` | 0: none (QM). 1: ASIL-B style mechanisms. 2: ASIL-D style mechanisms |
| `PARA_SAFE_TMO` | `64` | Tested with 17, 32, 64 and 200 | Arbitration watchdog limit in cycles, level 1 or 2 |

## 4. Block diagram / Sơ đồ khối

Not available / Chưa có: the repository holds no block diagram of this version. / Repository chưa có hình sơ đồ khối của phiên bản này.

**EN:** Two beat generators (`m_vlsi_axbeat`) turn the AW and AR bursts into beats, and FIFOs buffer the W, R and B channels. The arbiters (`m_vlsi_arbiter`, `m_vlsi_bank_arb`) share each SRAM bank between reads, writes and RMW, which `m_vlsi_rmw_ctl` sequences. `m_vlsi_sram_ctrl` drives the SRAM banks and holds the ECC encoder, the decoder and the RMW merge. `m_vlsi_safe_mon` collects the alarms.

**VI:** Hai bộ tạo beat (`m_vlsi_axbeat`) tách burst AW và AR thành từng beat, các FIFO đệm kênh W, R và B. Các bộ phân xử (`m_vlsi_arbiter`, `m_vlsi_bank_arb`) chia mỗi bank SRAM cho đọc, ghi và RMW; `m_vlsi_rmw_ctl` điều khiển trình tự RMW. `m_vlsi_sram_ctrl` điều khiển các bank SRAM và chứa bộ mã hóa, giải mã ECC cùng phần ghép RMW. `m_vlsi_safe_mon` gom các cảnh báo.

## 5. Directory structure / Cấu trúc thư mục

```text
AXI_SRAM_4TH/
├── doc/           # Documents / Tài liệu
├── rtl/           # Synthesizable RTL / RTL tổng hợp được
├── sim/           # Verification report, plans, evidence / Báo cáo kiểm tra, kế hoạch, bằng chứng
├── verification/  # Testbench, tests and coverage / Testbench, test và coverage
└── README.md
```

## 6. Verification status / Trạng thái kiểm tra

**EN:** The results below are for the current RTL, which includes fix F36, and were measured on 2026-12-25 and 2026-12-26. The repository owner reviewed the verification on 2026-12-26. The [integrity hold record](sim/INTEGRITY_HOLD.md) has not been updated since that review. Fault-injection figures published before 2026-12-07 were false and are explained there.

**VI:** Các kết quả dưới đây là của RTL hiện tại, đã gồm bản sửa F36, đo ngày 2026-12-25 và 2026-12-26. Chủ repository đã review phần kiểm tra ngày 2026-12-26. [Hồ sơ integrity hold](sim/INTEGRITY_HOLD.md) chưa được cập nhật sau lần review đó. Các số liệu tiêm lỗi công bố trước ngày 2026-12-07 là sai và được giải thích trong hồ sơ này.

### 6.1 Verification tools / Công cụ kiểm tra

| Tool / Công cụ | Version / Phiên bản | Used for / Dùng cho |
|---|---|---|
| Verilator | 5.055 devel | Simulation, fault injection, mutation test, coverage, lint |
| yosys with the slang plugin | oss-cad-suite; version not recorded | 4-state simulation, logic-depth estimate |
| Icarus Verilog | 14 devel | Earlier regression and mutation runs (2026-12-08) |

### 6.2 Environment and test specification / Môi trường và đặc tả kiểm tra

**EN:** `tb_axi_sram4.sv` is a self-checking AXI4 testbench with a reference memory, an SRAM model and fault injection. Two ECC unit tests check the code itself. The scripts need `bash`, Verilator, a C++ compiler and Python; tool paths can be set with `VERILATOR_ROOT`, `CXX_BIN` and `PYTHON`.

**VI:** `tb_axi_sram4.sv` là testbench AXI4 tự kiểm tra, có bộ nhớ tham chiếu, model SRAM và chức năng tiêm lỗi. Hai unit test kiểm tra riêng mã ECC. Các script cần `bash`, Verilator, trình biên dịch C++ và Python; đường dẫn công cụ đặt bằng `VERILATOR_ROOT`, `CXX_BIN` và `PYTHON`.

```sh
cd verification
./run_regress4_vl.sh   # regression, 39 runs           -> results/vl/regress.txt
./run_mutants4_vl.sh   # mutation test                 -> results/mut_vl/mutants.txt
./run_sp22_vl.sh       # illegal safety configurations -> results/sp22_vl/summary.txt
./run_cov4.sh          # coverage and fault injection  -> results/cov/
```

**EN:** `run_spec.sh` runs the specification campaign. Verilator 5.055 rejects a declaration order in `tb_spec_inject.svh`, so its builds need the option `-Wno-USEBEFOREDECL`, which the script does not set yet.

**VI:** `run_spec.sh` chạy campaign theo đặc tả. Verilator 5.055 báo lỗi thứ tự khai báo trong `tb_spec_inject.svh`, nên khi build cần tùy chọn `-Wno-USEBEFOREDECL`; script hiện chưa đặt tùy chọn này.

Test specification / Đặc tả kiểm tra: [verification plan](sim/docs/00_plan/verification_plan.md), [specification test plan](sim/docs/00_plan/spec_testplan.md).

### 6.3 Test suite summary / Tóm tắt test suite

| Test group / Nhóm test | Purpose / Mục đích | Tests / Số test | Pass | Fail | Evidence / Bằng chứng |
|---|---|---|---|---|---|
| Regression | Random traffic, faults, safety and reset in each configuration | 39 runs | 39 | 0 | [BUG_FIX_REPORT.md](doc/BUG_FIX_REPORT.md), 2026-12-26 |
| Specification campaign | Checks written from the behaviour specification; 92 more checks do not apply to their configuration | 243 checks in 26 configurations | 243 | 0 | [BUG_FIX_REPORT.md](doc/BUG_FIX_REPORT.md), 2026-12-26 |
| Mutation test, mutants | Each mutant must be detected | 23 | 23 | 0 | [BUG_FIX_REPORT.md](doc/BUG_FIX_REPORT.md), 2026-12-26 |
| Mutation test, controls | The unchanged RTL must pass the same runs | 8 | 8 | 0 | [BUG_FIX_REPORT.md](doc/BUG_FIX_REPORT.md), 2026-12-26 |
| Illegal safety configurations (SP-22) | Wrong settings are reported, legal ones are not | 8 | 8 | 0 | [BUG_FIX_REPORT.md](doc/BUG_FIX_REPORT.md), 2026-12-26 |
| Random power-up | No false alarm with random initial flop values | 6 configurations | 6 | 0 | [BUG_FIX_REPORT.md](doc/BUG_FIX_REPORT.md), 2026-12-26 |
| Fault injection, level 1 | Dangerous single-bit upsets that are detected | 3379 upsets | 3379 | 0 | [BUG_FIX_REPORT.md](doc/BUG_FIX_REPORT.md), 2026-12-26 |
| Fault injection, level 2 | Dangerous single-bit upsets that are detected | 3360 upsets | 3360 | 0 | [BUG_FIX_REPORT.md](doc/BUG_FIX_REPORT.md), 2026-12-26 |

**EN:** Fault injection covers 47 hand-picked state sites, 49 at level 2, not every flop. Level 0 has no safety mechanism; there 19 of 1141 dangerous upsets were detected, by the ECC.

**VI:** Phép tiêm lỗi bao phủ 47 điểm trạng thái được chọn thủ công, 49 điểm ở mức 2, không phải mọi flop. Mức 0 không có cơ chế an toàn; ở đó ECC phát hiện 19 trên 1141 lỗi nguy hiểm.

### 6.4 Coverage results / Kết quả coverage

| Metric / Chỉ số | Result / Kết quả | Target / Mục tiêu | Report and date / Báo cáo và ngày |
|---|---|---|---|
| Line, branches included, without fault runs | 98.5 % (191 of 194) | Above 90 % ([plan](sim/docs/00_plan/verification_plan.md)) | [BUG_FIX_REPORT.md](doc/BUG_FIX_REPORT.md), 2026-12-26 |
| Toggle, without fault runs | 95.9 % (8605 of 8974) | Above 90 % ([plan](sim/docs/00_plan/verification_plan.md)) | [BUG_FIX_REPORT.md](doc/BUG_FIX_REPORT.md), 2026-12-26 |
| Line and toggle, all runs | 100 % and 97.9 % | Above 90 % ([plan](sim/docs/00_plan/verification_plan.md)) | [BUG_FIX_REPORT.md](doc/BUG_FIX_REPORT.md), 2026-12-26 |
| Functional and FSM | Not available / Chưa có: not measured | - | - |

**EN:** The three lines missing without fault runs are the watchdog time-out, which the safety tests reach. No coverage was waived.

**VI:** Ba dòng còn thiếu khi không tính các lượt tiêm lỗi là phần time-out của watchdog; các test an toàn có chạy tới phần này. Không có coverage nào được miễn trừ.

## 7. Documents / Tài liệu

| Document / Tài liệu | Content / Nội dung |
|---|---|
| [DESIGN.md](doc/DESIGN.md) | Design description: parameters, ports, RMW, ECC, safety, timing, limits |
| [BUG_FIX_REPORT.md](doc/BUG_FIX_REPORT.md) | Defects F1 to F36, their fixes and the newest verification results |
| [verification_report.md](sim/docs/verification_report.md) | Full verification report of 2026-12-08; does not include F29 to F36 |
| [verification_plan.md](sim/docs/00_plan/verification_plan.md) | Verification plan |
| [spec_testplan.md](sim/docs/00_plan/spec_testplan.md) | Test plan derived from the behaviour specification |
| [INTEGRITY_HOLD.md](sim/INTEGRITY_HOLD.md) | Record of the false fault-injection figures and the open hold |
| [REVIEW.md](../AXI_SRAM_3RD/REVIEW.md) | Review and description of the baseline AXI_SRAM_3RD |
| License / Giấy phép | Not available / Chưa có: the repository holds no license file |
| External standard / Chuẩn ngoài | AMBA AXI4 (Arm) |

## 8. Author and revision / Tác giả và phiên bản

**Author / Tác giả:** VLSI Technology ([github.com/nguyenquanicd](https://github.com/nguyenquanicd))

The repository has no version tags; the table lists the commits. / Repository chưa có tag phiên bản; bảng liệt kê theo commit.

| Revision / Phiên bản | Date / Ngày | Description / Nội dung |
|---|---|---|
| `fe5a9ee` | 2026-12-05 | First version, with RMW, ECC and safety options |
| `83399ad` | 2026-12-08 | Unprotected safety state and a false alarm fixed |
| `f1ed21e` | 2026-12-08 | Beat counter added to the lockstep compare (F28) |
| `2e9c55b` | 2026-12-25 | Findings of the implementation review fixed (F29 to F35) |
| `4449a49` | 2026-12-25 | Use flags of the ECC copy compares checked (F36) |
| `721e309` | 2026-12-26 | Results of the checks repeated after F36 |
