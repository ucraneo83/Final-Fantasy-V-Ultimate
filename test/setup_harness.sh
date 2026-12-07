#!/bin/bash
# Build the headless Mesen2 harness used by the tests (about 10 minutes).
# Usage: test/setup_harness.sh [emu dir, default /home/user/emu]
#
# Needs clang, SDL2 and X11 headers (apt-get install -y libsdl2-dev libx11-dev).
# The GBA BIOS is not included: copy your own gba_bios.bin to
# <emu dir>/home/Firmware/gba_bios.bin (the SNES tests do not need it).
set -e
EMU=${1:-/home/user/emu}
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$EMU/harness" "$EMU/home/Firmware"
if [ ! -d "$EMU/Mesen2" ]; then
  git clone --depth 1 https://github.com/SourMesen/Mesen2 "$EMU/Mesen2"
fi
make -C "$EMU/Mesen2" core -j"$(nproc)" LTO=false
LIB="$EMU/Mesen2/InteropDLL/obj.linux-x64"
M="$EMU/Mesen2"
clang++ -std=c++17 -O2 -I "$M" -I "$M/Core" -I "$M/Utilities" "$HERE/mesenh.cpp" \
  -o "$EMU/harness/mesenh" "$LIB/MesenCore.so" -Wl,-rpath,"$LIB" -pthread
echo "harness: $EMU/harness/mesenh (home: $EMU/home)"
