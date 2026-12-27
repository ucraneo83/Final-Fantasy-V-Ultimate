#!/bin/bash
# Make the test savestates for the current build of a ROM (a savestate holds
# the cpu inside the old code: remake them after every build).
# Usage: test/make_states.sh <rom> <outdir> [prefix]
#   <prefix>_worldmap.mss  New Game, prologue (A every 1.5 s), world map on Boko
#   <prefix>_meteor.mss    ridden into the meteor area (a normal map)
#   <prefix>_battle1.mss   event battle 1 forced there (needs FORCE_LOOP and
#                          FORCE_ROUTINE: the field loop and _c0bde6 of this
#                          build, from obj/field-*.lst; skipped if unset)
set -e
ROM=$1; DIR=$2; P=${3:-state}
MESENH=${MESENH:-/home/user/emu/harness/mesenh}
MESEN_HOME=${MESEN_HOME:-/home/user/emu/home}
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$DIR/log"
SEQ=$(python3 -c "print(','.join(['160:a','1000:start','1100:a','1200:a','1300:a','1400:a','1500:a','1600:start','1700:a','1800:a']+[f'{f}:a' for f in range(2000,19500,90)]))")
OUT="$DIR/log" END=20002 SEQ="$SEQ" SAVE="20000:$DIR/${P}_worldmap.mss" \
  "$MESENH" "$MESEN_HOME" "$ROM" "$HERE/probe.lua" 900 > /dev/null 2>&1
OUT="$DIR/log" LOAD="$DIR/${P}_worldmap.mss" END=2402 HOLD=390 \
  SEQ="10:up,600:right,1000:up,1400:left,1800:up" SAVE="2400:$DIR/${P}_meteor.mss" \
  "$MESENH" "$MESEN_HOME" "$ROM" "$HERE/probe.lua" 300 > /dev/null 2>&1
if [ -n "$FORCE_LOOP" ] && [ -n "$FORCE_ROUTINE" ]; then
  OUT="$DIR/log" LOAD="$DIR/${P}_meteor.mss" END=262 \
    FORCEBATTLE="20:01:$FORCE_LOOP:$FORCE_ROUTINE" SAVE="260:$DIR/${P}_battle1.mss" \
    "$MESENH" "$MESEN_HOME" "$ROM" "$HERE/probe.lua" 200 > /dev/null 2>&1
fi
ls -la "$DIR"/${P}_*.mss
