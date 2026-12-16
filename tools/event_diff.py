#!/usr/bin/env python3
"""Usage (from the repo root, after the build): tools/event_diff.py > build/story/event_diff.txt

Compare Advance's version of each SNES event (0..SNES_EVENTS-1), translated to
SNES commands, with the SNES script; list the events whose flag/job/battle/map
commands differ (the edits the import currently drops)."""
import os
import sys
sys.path.insert(0, "tools")
import gba_events as ge  # noqa: E402
import story_events as se  # noqa: E402

g = open("vanilla_gba/ff5a.gba", "rb").read()
adv = ge.Advance(g)
dlg_map = []
for line in open("assets/dlg_map.txt"):
    if not line.startswith("#"):
        p = line.split()
        dlg_map.append((int(p[0]), int(p[1])))
tr = ge.Translator(adv, dlg_map)
snes = ge.snes_table("event_script", ge.SNES_EVENTS)


def ops(b):
    out, i = [], 0
    while i < len(b):
        op = b[i]
        n = se.SLEN.get(op, 1)
        a = b[i + 1:i + n]
        if len(a) < n - 1:
            break
        if op in (0xa2, 0xa3, 0xa4, 0xa5, 0xde, 0xdf, 0xc6, 0xbd, 0xe2, 0xca, 0xcb,
                  0xaa, 0xab, 0xac, 0xb7, 0xcd, 0xe0, 0xe1, 0xe3, 0xec):
            out.append(b[i:i + n].hex())
        if op == 0xff:
            break
        i += n
    return out


ident = differ = 0
rows = []
decided = set(ge.ADV_EVENTS) | set(ge.EVENT_PATCHES) | set(ge.KEPT_SNES)
for e in range(ge.SNES_EVENTS):
    v = adv.map[e]
    if not v:
        continue
    try:
        a = tr.script(adv.scripts[v - 1], f"event {e}")
    except Exception as ex:  # noqa: BLE001
        rows.append(f"{e}: translate error {ex}")
        continue
    if a == snes[e]:
        ident += 1
        continue
    differ += 1
    oa, os_ = ops(a), ops(snes[e])
    if oa != os_ and e not in decided:
        rows.append(f"{e}: snes {' '.join(os_)}\n      adv  {' '.join(oa)}")
print(f"identical {ident}, differ {differ}; decided in gba_events.py: {len(decided)}; "
      f"undecided with flags/jobs/battles/maps/items/calls: {len(rows)}")
print("\n".join(rows))
