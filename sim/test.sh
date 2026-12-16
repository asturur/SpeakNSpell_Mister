#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -f "$tmp/run"; rmdir "$tmp"' EXIT
rtl=$(awk '/VERILOG_FILE/ && $4 ~ /^rtl\// {print $4}' files.qip)
python3 tools/panel_art.py --check
python3 -m unittest sim.test_tools
python3 sim/compare_vsm.py
for tb in pad_tb tms0270_tb grillo_tb vsm_tb panel_rom_tb video_tb \
          speech_probe speech_bus_tb speech_tables_tb speech_output_tb lattice_tb; do
	iverilog -g2012 -Wall -s "$tb" -o "$tmp/run" $rtl "sim/$tb.sv"
	vvp -N "$tmp/run"
done
