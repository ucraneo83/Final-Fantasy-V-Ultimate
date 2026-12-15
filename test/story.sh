#!/bin/bash
# Run test/probe.lua on a ROM with the addresses of its build filled in from
# the ROM's .dbg (FIELD story warps, FORCEBATTLE): FIELDLOOP, LOADMAP,
# EXECEVENT, NOEVENT, SHOWDLG, BATTLE (_c0bde6) are exported for probe.lua and for the
# caller's FORCEBATTLE strings.
# SRM=<file> puts that battery save in place first (Saves/<rom name>.srm),
# SRM=none removes it (a New Game at the title); unset: left as it is.
# Usage: [OUT=... LOAD=... FIELD=... SEQ=... SRM=...] test/story.sh <rom> [timeout_s]
ROM=$1; T=${2:-600}
DBG=${ROM%.sfc}.dbg
MESENH=${MESENH:-$HOME/emu/harness/mesenh}
MESEN_HOME=${MESEN_HOME:-$HOME/emu/home}
HERE=$(cd "$(dirname "$0")" && pwd)
sym() { grep -m1 -E "^sym.*name=\"$1\"," "$DBG" | sed -E "s/.*val=0x([0-9A-F]+).*/\1/"; }
export FIELDLOOP=${FIELDLOOP:-$(sym FieldLoop)} LOADMAP=$(sym LoadMapNoFade)
export EXECEVENT=$(sym ExecEvent) NOEVENT=$(sym NoEvent) BATTLE=$(sym _c0bde6)
export SHOWDLG=$(sym ShowDlg) BTLNMI=$(sym _c119ea)
SAVEF="$MESEN_HOME/Saves/$(basename "${ROM%.*}").srm"
if [ "$SRM" = none ]; then rm -f "$SAVEF"; elif [ -n "$SRM" ]; then cp "$SRM" "$SAVEF"; fi
mkdir -p "${OUT:-.}"
exec "$MESENH" "$MESEN_HOME" "$ROM" "$HERE/probe.lua" "$T"
