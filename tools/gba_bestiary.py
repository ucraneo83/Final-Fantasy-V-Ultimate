"""Advance's bestiary for FF5 Ultimate (P6): which entry each monster counts in.

Advance's bestiary table (ROM 0x12EB94, 323 records of 8 bytes, read by its
list builder at 0x070390): u16 monster id, u16 ?, u16 flags (bit 15: a group,
index = bits 0-5 into 0x12F5CC: u32 pointer + u16 count of 4-byte records,
u16 monster id each), u16 ?. Advance's ids: 0-255 ordinary, 256-280 its new
ordinary monsters, 512 + k boss records. Ultimate's (SNES) ids: the same
below 256, 470 + n for its new ordinary monsters (tools/gba_monsters.py),
256 + k for the SNES bosses (k < $80), 384 + k - $80 for Advance's.

Writes (build/gba, GBA data, never committed):
  bestiary_u.inc   BestMonEntry: 512 words, the entry (1-323) of each
                   Ultimate monster id, 0 if none
                   BestEntryMon: 323 words, the first monster of each entry
                   (its name, picture and stats in the detail screen)
                   BEST_ENTRIES = 323

Usage: python3 -I gba_bestiary.py <gba> <outdir>
"""
import os
import struct
import sys

TABLE = 0x12EB94
GROUPS = 0x12F5CC
ENTRIES = 323


def snes_id(g):
    g &= 0x7FFF
    if g < 256:
        return g
    if 256 <= g < 281:
        return 470 + g - 256
    if 512 <= g < 512 + 0x80:
        return 256 + g - 512
    if 512 + 0x80 <= g < 512 + 0xD6:
        return 384 + g - 512 - 0x80
    return None


def entries(rom):
    out = []
    for e in range(ENTRIES):
        mid, _a, fl, _b = struct.unpack_from("<HHHH", rom, TABLE + 8 * e)
        ids = [mid]
        if fl & 0x8000:
            p, cnt = struct.unpack_from("<IH", rom, GROUPS + 8 * (fl & 0x3F))
            ids = [struct.unpack_from("<H", rom, p - 0x08000000 + 4 * k)[0] for k in range(cnt)]
        out.append([s for s in (snes_id(i) for i in ids) if s is not None])
    return out


def main():
    rom = open(sys.argv[1], "rb").read()
    outdir = sys.argv[2]
    ent = entries(rom)
    mon = [0] * 512
    for e, ids in enumerate(ent):
        for s in ids:
            if mon[s] == 0:
                mon[s] = e + 1
    lines = ["; Advance's bestiary (tools/gba_bestiary.py; GBA data, not committed)",
             f"BEST_ENTRIES = {ENTRIES}", "BestMonEntry:"]
    for k in range(0, 512, 16):
        lines.append("        .word   " + ",".join(f"${v:04x}" for v in mon[k:k + 16]))
    lines.append("BestEntryMon:")
    first = [ids[0] if ids else 0xFFFF for ids in ent]
    for k in range(0, ENTRIES, 16):
        lines.append("        .word   " + ",".join(f"${v:04x}" for v in first[k:k + 16]))
    open(os.path.join(outdir, "bestiary_u.inc"), "w").write("\n".join(lines) + "\n")
    missing = sum(1 for ids in ent if not ids)
    print(f"gba_bestiary: {ENTRIES} entries, {sum(1 for v in mon if v)} monsters, {missing} without one")


if __name__ == "__main__":
    main()
