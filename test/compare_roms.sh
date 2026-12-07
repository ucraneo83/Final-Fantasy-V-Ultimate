#!/bin/bash
# Run two ROMs with the same input and compare their screenshots frame by frame.
# Usage: test/compare_roms.sh <rom a> <rom b> <outdir>
# Settings (END, STEP, SEQ, ...) are passed to test/probe.lua through the
# environment. MESENH (default ~/emu/harness/mesenh) and MESEN_HOME
# (default ~/emu/home) locate the headless runner.
set -e
A=$1; B=$2; OUTDIR=$3
MESENH=${MESENH:-$HOME/emu/harness/mesenh}
MESEN_HOME=${MESEN_HOME:-$HOME/emu/home}
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$OUTDIR/a" "$OUTDIR/b" "$MESEN_HOME"
OUT="$OUTDIR/a" "$MESENH" "$MESEN_HOME" "$A" "$HERE/probe.lua" 600 > /dev/null 2>&1
OUT="$OUTDIR/b" "$MESENH" "$MESEN_HOME" "$B" "$HERE/probe.lua" 600 > /dev/null 2>&1
n=0; d=0
for f in "$OUTDIR"/a/*.png; do
  n=$((n + 1))
  if ! cmp -s "$f" "$OUTDIR/b/$(basename "$f")"; then
    d=$((d + 1)); echo "differs: $(basename "$f")"
  fi
done
echo "$n screenshots, $d differ"
[ "$d" -eq 0 ]
