#!/bin/bash
#--------------------------------------
# AXI4 SRAM Controller - Source Me File
#--------------------------------------

# Set the AXI4 SRAM Controller home directory
export AXI_SRAM_HOME="$PWD"

# Add RTL directory to search paths
export AXI_SRAM_RTL="$AXI_SRAM_HOME/rtl"

# Source the filelist for simulation/synthesis tools
export AXI_SRAM_FILELIST="$AXI_SRAM_RTL/filelist.f"

# Print status
echo "AXI4 SRAM Controller Environment Loaded"
echo "  AXI_SRAM_HOME    = $AXI_SRAM_HOME"
echo "  AXI_SRAM_RTL     = $AXI_SRAM_RTL"
echo "  Filelist         = $AXI_SRAM_FILELIST"
