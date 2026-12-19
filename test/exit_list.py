#!/usr/bin/env python3
"""Exit list for test/exit_sweep.lua: every exit of the maps given, from the
four tiles around it (a step towards it from each).

Usage: python3 test/exit_list.py 512-546 [more ranges] > exits.txt
(run in the repository after `make rip`: reads the ripped entrance triggers)
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools"))
sys.argv, args = sys.argv[:1], sys.argv[1:]
import story_events as s  # noqa: E402

ents = s.per_map("entrance_trigger", "EntranceTrigger", 6)
maps = []
for a in args:
    lo, _, hi = a.partition("-")
    maps += range(int(lo), int(hi or lo) + 1)
for m in maps:
    for k, r in enumerate(ents[m] if m < len(ents) else []):
        x, y, dest = r[0], r[1], s.u16(r, 2) & 0x3FF
        if x == 0 and y == 0:
            continue                    # unused records
        for dx, dy, btn in ((0, 1, "up"), (0, -1, "down"), (-1, 0, "right"), (1, 0, "left")):
            if 0 <= x + dx < 64 and 0 <= y + dy < 64:
                print(m, x + dx, y + dy, btn, dest, f"{m}_{k}_{btn}")
