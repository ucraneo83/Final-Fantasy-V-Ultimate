#!/usr/bin/env python3
"""Who writes each guarded RAM range: the "guard" lines of probe.lua logs
(GUARD option), each writer's pc named by the nearest symbol and its segment
(rom/ff5-ult.dbg, rom/ff5-ult.map).

Usage: python3 test/guard_report.py <log.txt or directory> ... > report.txt
"""
import bisect
import os
import re
import sys

syms = []
for line in open("rom/ff5-ult.dbg"):
    m = re.match(r'sym\s+id=\d+,name="([^"]+)".*val=0x([0-9A-F]+)', line)
    if m and "type=lab" in line and not m.group(1).startswith("@"):
        v = int(m.group(2), 16)
        if v >= 0xC00000:
            syms.append((v, m.group(1)))
syms.sort()
keys = [v for v, _ in syms]
segs = []
for line in open("rom/ff5-ult.map"):
    m = re.match(r"^(\w+)\s+([0-9A-F]{6})\s+([0-9A-F]{6})\s+[0-9A-F]{6}\s+\d+\s*$", line)
    if m:
        segs.append((int(m.group(2), 16), int(m.group(3), 16), m.group(1)))


def name(pc):
    if pc < 0xC00000:                       # a mirror of rom code: $C0-$FF
        pc |= 0xC00000 if (pc & 0xFFFF) >= 0x8000 else 0
    i = bisect.bisect_right(keys, pc) - 1
    sym = f"{syms[i][1]}+{pc - syms[i][0]:X}" if i >= 0 else "?"
    seg = next((s for a, b, s in segs if a <= pc <= b), "?")
    if pc < 0xC00000:
        seg = "ram code"
    return sym, seg


logs = []
for a in sys.argv[1:]:
    if os.path.isdir(a):
        for root, _, files in os.walk(a):
            logs += [os.path.join(root, f) for f in files if f == "log.txt"]
    else:
        logs.append(a)
by = {}
for lg in logs:
    case = os.path.basename(os.path.dirname(lg))
    for line in open(lg, errors="replace"):
        m = re.match(r"guard (\w+-\w+) pc=(\w+) addr=(\w+) f=(\d+)", line)
        if m:
            k = (m.group(1), int(m.group(2), 16))
            by.setdefault(k, []).append((case, m.group(3), int(m.group(4))))
cur = None
for (rng, pc), hits in sorted(by.items()):
    if rng != cur:
        print(f"\n== {rng}")
        cur = rng
    sym, seg = name(pc)
    cases = sorted({c for c, _, _ in hits})
    print(f"  {pc:06X} {sym:40s} {seg:24s} e.g. {hits[0][1]} ({', '.join(cases)})")
