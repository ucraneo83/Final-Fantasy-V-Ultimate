#!/bin/bash
# Boot a ROM with a battery save, load it from the title (its cursor's slot),
# then press buttons on the field: checks that every build can run. (A
# savestate holds one build's code and must be remade for each; a battery
# save loads in any.)
#
# Usage: OUT=<dir> test/save_run.sh <rom> <save.srm> "<frame:button,...>" "<frame,...>"
#   frames count from the field (frame 0 = 1800 frames after power-on, when
#   the loaded game is on screen); the second list is the screenshots, written
#   as OUT/t_<frame>.png. Other probe.lua settings pass through (FIELD frames
#   are absolute: add 1800).
# Example, the Equip screen: test/save_run.sh rom/ff5-ult.sfc save.srm \
#   "30:x,80:down,94:down,110:a,160:a" "250"
# The emulator's shared battery file is replaced by the save.
ROM=$1; SAVE=$2; KEYS=$3; SHOTS0=$4
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${OUT:-.}
mkdir -p "$OUT"
SEQ="950:down,990:a,1150:a,1200:a"
shift_list() { python3 -c "import sys
print(','.join(':'.join([str(int(p.split(':')[0]) + 1800)] + p.split(':')[1:]) for p in sys.argv[1].split(',') if p))" "$1"; }
[ -n "$KEYS" ] && SEQ="$SEQ,$(shift_list "$KEYS")"
SHOTS=$(shift_list "$SHOTS0")
END=$(echo "$SHOTS" | tr ',' '\n' | sort -n | tail -1)
env OUT="$OUT" SRM="$SAVE" END=$((${END:-1800} + 2)) SEQ="$SEQ" SHOTS="$SHOTS" "$HERE/story.sh" "$ROM" 300 > "$OUT/run.txt" 2>&1
for f in "$OUT"/s_*.png; do
  [ -e "$f" ] || continue
  n=$((10#$(basename "$f" .png | cut -c3-) - 1800))
  mv "$f" "$OUT/t_$(printf %04d $n).png"
done
