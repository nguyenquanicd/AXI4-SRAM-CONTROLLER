#!/bin/bash
# Build one configuration with Verilator and run it.  usage: ./run_spec1.sh <tag> <mode> <rounds> <seed> [defines...]
# Environment: SPEC_COV=1 adds line/toggle coverage (SPEC_DAT=<file>), PLUS=<extra plusargs>, KEEP=1 keeps the build,
# BUILD_JOBS=<n> compile jobs (default 2).
V=$(cd "$(dirname "$0")" && pwd); IP=$(cd "$V/.." && pwd)
command -v cygpath >/dev/null && { V=$(cygpath -m "$V"); IP=$(cygpath -m "$IP"); }
export VERILATOR_ROOT=${VERILATOR_ROOT:-C:/Tools/oss-cad-suite/share/verilator}
CXX_BIN=${CXX_BIN:-/c/Users/PC/Tools/msys64/ucrt64/bin}
PYTHON=${PYTHON:-$(command -v python)}; command -v cygpath >/dev/null && PYTHON=$(cygpath -m "$PYTHON")
export PATH=$CXX_BIN:/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH:$(dirname "$CXX_BIN")/../usr/bin
BLD=${TMPDIR:-/tmp}/ax4_spec; mkdir -p "$BLD"; command -v cygpath >/dev/null && BLD=$(cygpath -m "$BLD")
RTL=$(grep -v '^//\|^+incdir' $IP/rtl/filelist.f | tr -d '\r' | sed "s#^#$IP/rtl/#")
tag=$1; mode=$2; rounds=$3; seed=$4; shift 4
COV=""; cp=""
if [ -n "$SPEC_COV" ]; then COV="--coverage-line --coverage-toggle"; cp="+verilator+coverage+file+$SPEC_DAT"; fi
d=$BLD/$tag
if ! verilator_bin --binary --timing $COV -j ${BUILD_JOBS:-2} -Wno-fatal -Wno-lint -Wno-style --top-module tb_axi_sram -I$IP/rtl -I$V \
     -DCHECK_CRED -DSPEC "$@" $RTL $V/m_vlsi_sram4_iv.sv $V/tb_axi_sram4.sv -CFLAGS -D_GLIBCXX_USE_CXX11_ABI=0 \
     -MAKEFLAGS PYTHON3=$PYTHON --Mdir $d -o sim > $BLD/$tag.build.log 2>&1; then
  echo "BUILD_FAIL"; grep -E "%Error|error:" $BLD/$tag.build.log | head -12; exit 1; fi
timeout ${SIM_TIMEOUT:-1800} $d/sim +MODE=$mode +ROUNDS=$rounds +SEED=$seed $PLUS $cp < /dev/null; rc=$?
[ -z "$KEEP" ] && rm -rf $d $BLD/$tag.build.log
exit $rc
