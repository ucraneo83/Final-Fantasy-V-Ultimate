#!/usr/bin/env python3
"""The sound and song commands of the 1940 story events both games have: ours
in the rom beside Advance's, translated (tools/gba_events.py). They must be the
same but for KEPT. No emulator; reads the user's GBA rom, keeps nothing of it.

Usage: python3 test/event_sounds.py [rom.sfc rom.dbg gba.gba]   (after a build)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "tools")]
import gba_events as ge
import story_events as se
from w65 import symbols

SOUND = (0xB4, 0xB5, 0xD0, 0xD5)        # song, sound, sound command, sound with volume
KEPT = {115: "two sounds Advance dropped", 921: "the thunder's volume, dropped by Advance",
        185: "Advance's own song for a longer scene", 1310: "the same ambient sound, renumbered"}
# their map tiles hold bytes that read as commands: the scripts are longer here
TILES = (432, 440, 441, 467, 1612, 1939)


def sounds(b):
    out, i = [], 0
    while i < len(b):
        n = se.SLEN.get(b[i], 1)
        if b[i] in SOUND:
            out.append(b[i:i + n].hex())
        if b[i] == 0xFF:
            break
        i += n
    return out


def main():
    a = sys.argv[1:] or ["rom/ff5-ult.sfc", "rom/ff5-ult.dbg", "vanilla_gba/ff5a.gba"]
    rom, sy = open(a[0], "rb").read(), symbols(a[1])
    adv = ge.Advance(open(a[2], "rb").read())
    maps = [tuple(map(int, x.split()[:2])) for x in open("assets/dlg_map.txt") if not x.startswith("#")]
    tr = ge.Translator(adv, maps)
    ptrs = sy["EventScriptPtrs"] - 0xC00000
    n = bad = 0
    for e in range(ge.SNES_EVENTS):
        if not adv.map[e] or e in KEPT or e in TILES:
            continue
        at = int.from_bytes(rom[ptrs + 3 * e:ptrs + 3 * e + 3], "little") & 0x3FFFFF
        ours, his = sounds(rom[at:at + 5000]), sounds(tr.script(adv.scripts[adv.map[e] - 1], f"event {e}"))
        n += 1
        if ours != his:
            bad += 1
            print("event", e, "ours", ours[:12], "Advance", his[:12])
    print(f"{n} events: {bad} with other sound commands")
    return bool(bad)


if __name__ == "__main__":
    sys.exit(main())
