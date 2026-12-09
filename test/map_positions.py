#!/usr/bin/env python3
"""Valid start positions for test/map_sweep.lua: for each map, the destination of
an entrance trigger that leads to it (read from a built ROM).

Usage: python3 test/map_positions.py rom/ff5-ult.sfc <EntranceTriggerPtrs address, hex> > pos.txt
(the address is in rom/ff5-ult.dbg / .map, e.g. F31800).
"""
import sys

rom = open(sys.argv[1], "rb").read()
base = int(sys.argv[2], 16) - 0xC00000
maps = (rom[base] | rom[base + 1] << 8) // 2 - 1
dest = {}
for m in range(maps):
    s = rom[base + 2 * m] | rom[base + 2 * m + 1] << 8
    e = rom[base + 2 * m + 2] | rom[base + 2 * m + 3] << 8
    for o in range(s, e, 6):
        t = base + o
        mp = (rom[t + 2] | rom[t + 3] << 8) & 0x3FF
        if mp >= 5 and mp not in dest:
            dest[mp] = (rom[t + 4], rom[t + 5])
for m, (x, y) in sorted(dest.items()):
    print(m, x, y)
