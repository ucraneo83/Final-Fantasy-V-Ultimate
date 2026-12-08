"""Locate SNES FF5 data segments in the FF5 Advance ROM by voting.

For each data segment of the SNES link map, 8-byte probes are taken at many
points; every exact hit in the GBA ROM votes for a segment start (hit -
probe offset). A segment whose entries were partly changed by Advance still
gets most votes at its real start. Prints the best starts with their vote
counts (out of the probes tried).

Usage: python3 -I gba_locate.py <snes.sfc> <snes.map> <gba> [segment ...]
"""
import collections
import re
import sys

PROBE = 8
PROBES = 64


def segments(mapfile):
    segs, in_list = [], False
    for line in open(mapfile):
        if line.startswith("Segment list"):
            in_list = True
            continue
        if in_list:
            m = re.match(r"(\w+)\s+([0-9A-F]{6})\s+([0-9A-F]{6})\s+([0-9A-F]{6})", line)
            if m:
                start, size = int(m.group(2), 16), int(m.group(4), 16)
                if start >= 0xC00000 and size >= 32:
                    segs.append((m.group(1), start - 0xC00000, size))
            elif line.startswith("Exports") or line.startswith("Imports"):
                break
    return segs


def main():
    snes = open(sys.argv[1], "rb").read()
    gba = open(sys.argv[3], "rb").read()
    want = set(sys.argv[4:])
    for name, ofs, size in segments(sys.argv[2]):
        if want and name not in want:
            continue
        if "code" in name or "gfx" in name or name.startswith("song") or "brr" in name:
            continue
        votes = collections.Counter()
        tried = 0
        step = max(1, (size - PROBE) // PROBES)
        for rel in range(0, size - PROBE, step):
            probe = snes[ofs + rel:ofs + rel + PROBE]
            if len(set(probe)) < 3:
                continue
            tried += 1
            pos, n = 0, 0
            while n < 6:
                i = gba.find(probe, pos)
                if i < 0:
                    break
                votes[i - rel] += 1
                pos, n = i + 1, n + 1
        best = votes.most_common(3)
        txt = "  ".join(f"{b:07X}:{v}" for b, v in best) or "-"
        print(f"{name:24s} snes {ofs + 0xC00000:06X} size {size:5X}  probes {tried:3d}  {txt}")


if __name__ == "__main__":
    main()
