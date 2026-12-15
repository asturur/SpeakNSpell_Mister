#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# sync_fix lives in sys_top alongside the board-specific IP.
sed -n '/^module sync_fix/,/^endmodule/p' sys/sys_top.v > "$tmp/sync_fix.v"
verilator --binary --timing -j 4 -CFLAGS -std=c++20 -MAKEFLAGS PYTHON3=python3 \
    --Mdir "$tmp/obj" --top-module mixer_tb \
    -Wno-TIMESCALEMOD -Wno-PINMISSING -Wno-IMPLICITSTATIC -Wno-WIDTH \
    rtl/panel_rom.sv rtl/vfd_video.sv rtl/jtframe_resync.v rtl/grillo_video.sv \
    sys/arcade_video.v sys/video_mixer.sv sys/gamma_corr.sv sys/video_freezer.sv \
    sys/scandoubler.v sys/hq2x.sv "$tmp/sync_fix.v" sim/mixer_tb.sv
"$tmp/obj/Vmixer_tb"
