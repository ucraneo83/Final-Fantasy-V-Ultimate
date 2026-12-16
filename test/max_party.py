#!/usr/bin/env python3
"""Print a probe POKE list that maxes the party for long play tests.

All four characters: level 99, 9999 HP, 999 MP, every job (the 22 SNES jobs and
Advance's four) at its last level, every ability of every job learned, all
magic learned, job Freelancer with Gil Toss / Fight / Black / Item, and
9,999,999 gil (Gil Toss hits every enemy; GOD=1 keeps the gil full).
CMDS="13,05,3d,02" (hex command ids) picks the commands: the first one is what
plain A presses use (Black $3D first: A A A casts Fire; Omniscient answers
anything but magic with Return).

Usage: test/max_party.py <frame>   (run from the repo, after `make ff5-ult`)
"""
import os
import re
import sys

FRAME = sys.argv[1] if len(sys.argv) > 1 else "20"
CMDS = [int(x, 16) for x in os.environ.get("CMDS", "13,05,3d,02").split(",")]

jobs = open("build/gba/jobs_ult.asm").read()
counts = [int(x) for x in re.search(r"JobAbilityCount:\s*\.byte\s+([\d,]+)", jobs).group(1).split(",")]
lists = {}
for m in re.finditer(r"JobAbilityList_(\d+):\n((?:\s+\.(?:word|byte).*\n)*)", jobs):
    lists[int(m.group(1))] = [int(b, 16) for b in re.findall(r"\.byte\s+\$([0-9a-f]+)", m.group(2))]
assert len(counts) == 26 and all(len(lists[j]) == counts[j] for j in range(26))

src = open("src/battle/battle-main.asm").read()
tbl = src[src.index("AbilityBitTblU:"):]
tbl = tbl[:tbl.index("\n\n")]
bits = [tuple(int(v) for v in m) for m in re.findall(r"\.byte\s+(\d+),\s*(\d+)", tbl)]


def slot(a):                     # AbilitySlot_ext
    if a & 0x80:
        return (a & 0x7f) + 0x4e
    return a + 117 - 0x57 if a >= 0x57 else a


pokes = {}
def put(addr, *vals):
    for i, v in enumerate(vals):
        pokes[addr + i] = v & 0xff

learned = [0] * 20
slots = set()
for j in range(26):
    for a in lists[j]:
        s = slot(a)
        byte, bit = bits[s]
        learned[byte] |= 0x80 >> bit
        slots.add(s)

for c in range(4):
    f = 0x500 + 0x50 * c
    put(f + 1, 21)                                   # Freelancer
    put(f + 2, 99)
    put(f + 3, 0x7f, 0x96, 0x98)                     # exp 9,999,999
    put(f + 6, 9999, 9999 >> 8, 9999, 9999 >> 8)
    put(f + 10, 999, 999 >> 8, 999, 999 >> 8)
    put(f + 0x16, *CMDS)
    put(f + 0x3d, 0x66, 0x66, 0x66)                  # spell levels 1-6, every kind
    for j in range(22):
        put(0x843 + 0x2c * c + 2 * j, 0, counts[j] << 4)
    for j in range(22, 26):
        put(0xff42 + 8 * c + 2 * (j - 22), 0, counts[j] << 4)
    put(0x8f7 + 20 * c, *learned)
    put(0x8f3 + c, len(slots))
put(0x947, 0x7f, 0x96, 0x98)
put(0x950, *([0xff] * 12))

print(",".join(f"{FRAME}:{a:x}={v:02x}" for a, v in sorted(pokes.items())))
