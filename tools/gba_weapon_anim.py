#!/usr/bin/env python3
"""Advance's ten new weapons in battle (build 53): how they swing and hit.

Each weapon has a record (ROM 0x119848, 12 bytes a weapon, the SNES's 9 first:
weapon picture, its colours, script, hit picture, its colours, init function,
flags, sound, second record). Advance's are the SNES's for all but its new
weapons $6F-$78, whose records are empty on the SNES. They use nine new sets of
colours, $80-$88 (pointers at 0x1184B0: 8 bytes, then the colours).

The numbers of the two pictures in the new records are not used by Advance and
partly wrong: it has a picture of its own for every weapon (LZ77, pointers at
0x117F78, and 0x118214 for the hit). Each new weapon's is the same as an old
one's, and that one's number is the SNES's picture. In hit picture $0A (weapons
$15 and $16 on the SNES, $71 and $72 here) Advance has colours 4 and 6 the other
way round: its new weapons' colours for that hit are exchanged for our tiles, in
sets of their own after $88.

Advance made the SNES's colours brighter for its screen; a colour of the new
sets that it also uses in the old ones is given back its SNES value.

Writes (build/gba, GBA data, never committed):
  weapon_anim_u.inc  the ten records
  weapon_pal_u.inc   the nine sets, 8 colours each, and the exchanged ones

Usage: python3 -I gba_weapon_anim.py <gba> <attack_pal dir> <outdir>
"""
import os
import struct
import sys

PROP, PALS = 0x119848, 0x1184B0
PICS = ((0, 0x117F78), (3, 0x118214))    # the byte of the record, the pictures
WEAPONS = 0xA7
FIRST, LAST = 0x6F, 0x78
OLD, NEW = 0x80, 0x89
EXCHANGED = 0x0A                        # the hit picture with 4 and 6 exchanged


def main():
    rom = open(sys.argv[1], "rb").read()
    snes, out = sys.argv[2], sys.argv[3]

    def colours(i):
        at = struct.unpack_from("<I", rom, PALS + 4 * i)[0] - 0x08000000 + 8
        return struct.unpack_from("<8H", rom, at)

    back = {}                           # Advance's colour -> the SNES's, how often
    for i in range(OLD):
        old = struct.unpack("<8H", open(os.path.join(snes, f"pal_{i:04x}.pal"), "rb").read(16))
        for a, s in list(zip(colours(i), old))[1:]:
            back.setdefault(a, {}).setdefault(s, 0)
            back[a][s] += 1
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import gba_effects as effects
    effects.g = rom

    def picture(table, w):
        at = effects.ptr(table + 4 * w)
        return bytes(effects.lz77(at)) if rom[at] == 0x10 else None

    def record(w):
        rec = bytearray(rom[PROP + 12 * w:PROP + 12 * w + 9])
        for k, table in PICS:
            new = picture(table, w)
            twins = {rom[PROP + 12 * o + k] for o in range(WEAPONS)
                     if not FIRST <= o <= LAST and picture(table, o) == new}
            assert new and len(twins) == 1, (hex(w), k, twins)
            rec[k] = twins.pop()
        return rec
    line = lambda b: "        .byte   " + ",".join(f"${v:02x}" for v in b) + "\n"
    extra = []                          # the sets with 4 and 6 exchanged
    with open(os.path.join(out, "weapon_anim_u.inc"), "w") as f:
        f.write("; Advance's new weapons (tools/gba_weapon_anim.py; GBA data, not committed)\n")
        for w in range(FIRST, LAST + 1):
            rec = record(w)
            if rec[3] == EXCHANGED:
                extra.append(rec[4])
                rec[4] = NEW + len(extra) - 1
            f.write(line(rec))
    with open(os.path.join(out, "weapon_pal_u.inc"), "w") as f:
        sets = {}
        f.write("; colour sets from $80 (tools/gba_weapon_anim.py; GBA data, not committed)\n")
        for i in range(OLD, NEW):
            c = [max(back[v].items(), key=lambda t: t[1])[0] if v in back else v for v in colours(i)]
            f.write(line(struct.pack("<8H", *c)))
            sets[i] = c
        for i in extra:
            c = sets[i]
            f.write(line(struct.pack("<8H", *c[:4], c[6], c[5], c[4], c[7])))


if __name__ == "__main__":
    main()
