"""Find SNES FF5 data segments inside the FF5 Advance ROM (from FF3 Ultimate).

For every segment in the SNES linker map, take 16-byte probes at a few points
and search the GBA ROM for them. Prints where each segment's data is found.

Usage: python3 -I gba_find_tables.py <snes.sfc> <snes.map> <gba.gba>
"""
import re
import sys

snes = open(sys.argv[1], "rb").read()
gba = open(sys.argv[3], "rb").read()

segs = []
in_list = False
for line in open(sys.argv[2]):
    if line.startswith("Segment list"):
        in_list = True
        continue
    if in_list:
        m = re.match(r"(\w+)\s+([0-9A-F]{6})\s+([0-9A-F]{6})\s+([0-9A-F]{6})", line)
        if m:
            name, start, end, size = m.group(1), int(m.group(2), 16), int(m.group(3), 16), int(m.group(4), 16)
            if start >= 0xC00000 and size >= 48:
                segs.append((name, start - 0xC00000, size))
        elif line.startswith("Exports") or line.startswith("Imports"):
            break

PROBE = 16


def find_all(probe, limit=4):
    out, pos = [], 0
    while len(out) < limit:
        i = gba.find(probe, pos)
        if i < 0:
            break
        out.append(i)
        pos = i + 1
    return out


for name, ofs, size in segs:
    if "code" in name:
        continue
    results = []
    for frac in (0, 0.25, 0.5, 0.75):
        p = ofs + int((size - PROBE) * frac)
        probe = snes[p:p + PROBE]
        if len(set(probe)) < 4:  # skip blank/repetitive data
            results.append("-")
            continue
        hits = find_all(probe)
        rel = p - ofs
        results.append(",".join(f"{h - rel:07X}" for h in hits) if hits else "none")
    print(f"{name:28s} snes {ofs + 0xC00000:06X} size {size:6X}  gba start@: {' | '.join(results)}")
