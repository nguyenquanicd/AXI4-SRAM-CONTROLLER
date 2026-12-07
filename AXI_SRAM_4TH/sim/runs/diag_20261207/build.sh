#!/bin/bash
# usage: build.sh <tag> [defines...]  (pilot coverage build of the existing testbench, scratch only)
S=C:/Users/PC/AppData/Local/Temp/claude/s/485786430679/scratchpad/cov0
IP=C:/HQuan/102_MyGithub/AXI4-SRAM-CONTROLLER/AXI_SRAM_4TH
export VERILATOR_ROOT=C:/Tools/oss-cad-suite/share/verilator
export PATH=/c/Users/PC/Tools/msys64/ucrt64/bin:/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:/c/Users/PC/Tools/msys64/usr/bin:$PATH
tag=$1; shift
FILES=$(grep -v '^//\|^+incdir' $IP/rtl/filelist.f | tr -d '\r' | sed "s#^#$IP/rtl/#")
verilator_bin --binary --timing --coverage-line --coverage-toggle -j 4 -Wno-fatal -Wno-lint -Wno-style \
  --top-module tb_axi_sram -I$IP/rtl -DCHECK_CRED "$@" \
  -CFLAGS -D_GLIBCXX_USE_CXX11_ABI=0 -MAKEFLAGS PYTHON3=C:/Users/PC/AppData/Local/Programs/Python/Python312/python.exe \
  --Mdir $S/$tag $FILES $S/m_vlsi_sram4_iv.sv $IP/verification/tb_axi_sram4.sv -o sim
