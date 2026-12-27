#!/bin/bash
# Story checkpoint states (R1a) for the current build of a ROM. A savestate
# holds the cpu inside this build's code: remake them after every build.
#
# Usage: test/story_states.sh <rom> <outdir> [name ...]   (no names: all)
#
#   ng_worldmap  New Game, the prologue played (A every 1.5 s), world map on Boko
#   ng_meteor    ridden into the meteor site (map 122, on Boko)
#   ng_lenna     the goblin battle, name entry ("Bartz"), Lenna joins: field
#   w3_world     the user's SNES save (side quests, slot 4): World 3, level 39
#   w3_lethe     w3_world, then Advance's way in by its own events (tablets 3
#                and 4, Kuzar, the sea floor, the submarine's door): Lethe
#                Court - Docks (map 542)
#   w3_rift_end  w3_world on the Rift's last floor (map 509) below the final
#                scene's trigger (30,20): walk up to start it
#
# Needs SAVES (default ~/ff5-saves) with "22 Side Quests.srm" for the w3_*
# states. Each state is checked: the map and position are logged in
# <outdir>/<name>.txt with a screenshot <outdir>/<name>.png.
set -e
ROM=$(readlink -f "$1"); DIR=$(readlink -f "$2"); shift 2
HERE=$(cd "$(dirname "$0")" && pwd)
SAVES=${SAVES:-$HOME/ff5-saves}
TMP=$DIR/run
mkdir -p "$DIR" "$TMP"
WANT=" $* "
want() { [ "$WANT" = "  " ] || [[ "$WANT" == *" $1 "* ]]; }

# run <name> <end frame> [env assignments...]: one probe run that saves
# <name>.mss at the end; then a check run logs the map, position, party
run() {
  local name=$1 end=$2; shift 2
  rm -rf "$TMP/$name"; mkdir -p "$TMP/$name"
  env OUT="$TMP/$name" END=$((end + 2)) SAVE="$end:$DIR/$name.mss" "$@" \
    "$HERE/story.sh" "$ROM" 1200 > /dev/null 2>&1
  [ -s "$DIR/$name.mss" ] || { echo "$name: no state"; return 1; }
  rm -rf "$TMP/chk"; mkdir -p "$TMP/chk"
  OUT="$TMP/chk" LOAD="$DIR/$name.mss" END=60 DUMP=ad6:4,adc:1,500:1,550:1,5a0:1,5f0:1 \
    "$HERE/story.sh" "$ROM" 120 > /dev/null 2>&1
  python3 - "$TMP/chk/log.txt" > "$DIR/$name.txt" <<'EOF'
import sys
d = {}
for l in open(sys.argv[1]):
    if l.startswith("dump"):
        a, v = l[5:].split(":", 1)
        d[int(a, 16)] = [int(x, 16) for x in v.split()]
m = d[0xad6]
print(f"map {m[0] | m[1] << 8} at {m[2]},{m[3]} vehicle {d[0xadc][0]} "
      f"party {' '.join('%02x' % d[a][0] for a in (0x500, 0x550, 0x5a0, 0x5f0))}")
EOF
  cp "$TMP/chk/end_00060.png" "$DIR/$name.png"
  echo "$name: $(cat "$DIR/$name.txt")"
}

if want ng_worldmap; then
  SEQ=$(python3 -c "print(','.join(['160:a','1000:start','1100:a','1200:a','1300:a','1400:a','1500:a','1600:start','1700:a','1800:a']+[f'{f}:a' for f in range(2000,19500,90)]))")
  run ng_worldmap 20000 SRM=none SEQ="$SEQ"
fi
if want ng_meteor; then
  run ng_meteor 2400 LOAD="$DIR/ng_worldmap.mss" HOLD=390 \
    SEQ="10:up,600:right,1000:up,1400:left,1800:up"
fi
if want ng_lenna; then
  # leave Boko at (16,21) (event 40), then step onto the goblins' trigger
  # (27,21: event 44): the battle (WIN), the dialogue, the name entry (when
  # the menu state $0143 is $0D: right to End, A: the default "Bartz"), Lenna
  # joins, "Over there!". A every 44 frames (45 = 9 x 5 falls on the frame
  # the battle's key wait skips)
  SEQ=$(python3 -c "print(','.join(['100:up','140:a','180:a','240:a','300:a','520:right']+[f'{f}:a' for f in range(600,7000,44)]))")
  run ng_lenna 7000 LOAD="$DIR/ng_meteor.mss" FIELD="10:w:122:16:22;@220;w:122:26:21" \
    WIN=1 SEQ="$SEQ" ONCE="0143=0d:60:right:75:a"
fi
if want w3_world; then
  run w3_world 1770 SRM="$SAVES/22 Side Quests.srm" SEQ="160:a,880:start,920:a,1170:a,1300:a"
fi
if want w3_lethe; then
  # the way into Advance's areas by its own events (R2a): the third and
  # fourth tablets (Sealed Castle, map 310: $0217, $0218; the earlier
  # tablets' flags cleared, the room's $010F set after the warp), Kuzar
  # (map 319: $021D), the sea floor in the submarine (map 4, vehicle 4:
  # $021B $021C, the scene ends on the submarine's bridge, map 343), then a
  # step onto its door (13,12): Lethe Court - Docks (map 542)
  SEQ=$(python3 -c "
p=['200:up']+[f'{f}:a' for f in range(300,1500,44)]
p+=['1700:up']+[f'{f}:a' for f in range(1800,3000,44)]
p+=['3200:up']+[f'{f}:a' for f in range(3300,4200,44)]
p+=['4400:up']+[f'{f}:a' for f in range(4500,7300,44)]
p+=[f'{f}:a' for f in range(7800,9500,44)]
print(','.join(p))")
  F="10:w:310:48:52;f-083;f-08e;f+091;f-100;f-101;f-102;f+10f"
  F="$F;@1500;w:310:48:52;f-091;f+093;f-100;f-101;f-102;f+10f"
  F="$F;@3000;w:319:13:13"
  F="$F;@4200;w:4:161:244;p:adc=04;@7400;w:343:13:13;k:up"
  run w3_lethe 9490 LOAD="$DIR/w3_world.mss" FIELD="$F" SEQ="$SEQ"
fi
if want w3_rift_end; then
  run w3_rift_end 400 LOAD="$DIR/w3_world.mss" FIELD="10:w:509:30:22"
fi
