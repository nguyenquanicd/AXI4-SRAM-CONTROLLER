#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export AXI_SRAM_HOME="$ROOT_DIR"

cd "$ROOT_DIR"

verilator --lint-only --sv -Wall \
  --top-module m_vlsi_axi4_sram \
  -f rtl/filelist.f \
  "$@"
