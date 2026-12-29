#!/usr/bin/env python3
"""The bestiary's count at the end of a battle: Advance's routine (0x080E308C)
and ours (BestEnd_ext) run on the same battles, without an emulator.

For each of the formations, and for random sets of slots killed, hidden with no
HP, fled and caught, won, left, ended by itself or lost: the entries that went
up must be the same. Then BestKill_ext and BestHide_ext on slots with and
without HP. Reads the user's GBA rom; nothing of it is kept.

Usage: python3 test/bestiary_count.py [rom.sfc rom.dbg gba.gba]
"""
import os
import random
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "tools")]
import gba_bestiary as B
from thumb import Thumb
from w65 import W65, symbols

a = sys.argv[1:] or ["rom/ff5-ult.sfc", "rom/ff5-ult.dbg", "vanilla_gba/ff5a.gba"]
rom, SY, gba = open(a[0], "rb").read(), symbols(a[1]), open(a[2], "rb").read()
LIVE = 0x2000                           # $31:6000 in the save ram
KILLS = LIVE + 0x40
DEAD, CAUGHT, HID = LIVE + 0x35C, LIVE + 0x35D, LIVE + 0x35E
ENT = B.entries(gba)
FORM, FORMS = 0x14FAA8, 0x27F
THIS, OBJ, SAV = 0x02000000, 0x02030000, 0x02036000


def form(f):
    """the monsters of formation f, as the battle numbers them"""
    at = FORM + 28 * f
    boss = 512 if gba[at + 23] & 0x20 else 0
    return [0xFFFF if m in (0xFF, 0xFFFF) else m + boss for m in struct.unpack_from("<8H", gba, at + 4)]


def advance(f, ids, over, worm, dead, hid, fled, caught):
    t = Thumb(gba, bytes(0x8000), bytes(0x40000))
    w = lambda at, v, n: t.ew.__setitem__(slice(at - 0x02000000, at - 0x02000000 + n), v.to_bytes(n, "little"))
    w(THIS + 0x1EA4, OBJ, 4)
    w(OBJ + 0x4360, SAV, 4)
    w(OBJ + 0x24, f, 2)
    w(THIS + 0x1107C, over, 1)
    w(THIS + 0x110FA, worm, 1)
    for i, m in enumerate(ids):
        w(THIS + 0x103CA + 2 * i, m, 2)
    for at, v in ((0x1D5F4, dead), (0x1D5F5, fled), (0x1D5F6, caught), (0x1D5F7, hid & 0xAA), (0x1D5F8, hid & 0x55)):
        w(THIS + at, v, 1)
    t.call(0x080E308C, THIS)
    # by the game's own getter's index: 0-280 as they are, 512 + k after them
    out = {}
    base = SAV + 0x1A06 - 0x02000000
    for e, _ in enumerate(ENT, 1):
        n = 0
        for g in RAW[e - 1]:
            t2 = t.call(0x08071FA0, 0, g)
            n += struct.unpack_from("<H", t.ew, base + 2 * (t.R[0] & 0xFFFF))[0] & 0x7FFF
        if n:
            out[e] = n
    return out


RAW = []
for e in range(B.ENTRIES):
    mid, _a, fl, _b = struct.unpack_from("<HHHH", gba, B.TABLE + 8 * e)
    ids = [mid]
    if fl & 0x8000:
        p, cnt = struct.unpack_from("<IH", gba, B.GROUPS + 8 * (fl & 0x3F))
        ids = [struct.unpack_from("<H", gba, p - 0x08000000 + 4 * k)[0] for k in range(cnt)]
    RAW.append([i & 0x7FFF for i in ids])


def ours(f, ids, over, worm, dead, hid, fled, caught):
    c = W65(rom)
    r, s = c.ram, c.sram
    r[0x4F0:0x4F2] = f.to_bytes(2, "little")
    r[0x7BDE], r[0x7C4C] = over, worm
    for i, m in enumerate(ids):
        m = 0xFFFF if m == 0xFFFF else B.snes_id(m)
        r[0x4020 + 2 * i:0x4022 + 2 * i] = m.to_bytes(2, "little")
        r[0x7CAE + i] = fled >> (7 - i) & 1
    s[DEAD], s[HID], s[CAUGHT] = dead, hid, caught
    c.call(SY["BestEnd_ext"], M=False, X=True, far=True)
    return {e: n for e in range(1, B.ENTRIES + 1) if (n := s[KILLS + 2 * e - 2] | s[KILLS + 2 * e - 1] << 8)}


SPECIAL = (405, 452, 457, 464, 474, 481, 495, 501, 511, 599)


def main():
    rnd = random.Random(5)
    bad = n = 0
    for f in range(FORMS):
        ids = form(f)
        if any(m != 0xFFFF and B.snes_id(m) is None for m in ids) or all(m == 0xFFFF for m in ids):
            continue
        cases = [(0x80, 0, 0xFF, 0, 0, 0)]
        for _ in range(24 if f in SPECIAL else 1):
            cases.append((rnd.choice((0x80, 0x80, 1, 0x20, 0x20, 0x40)), int(rnd.random() < .05),
                          rnd.randrange(256), rnd.randrange(256) & rnd.randrange(256),
                          rnd.randrange(256) & rnd.randrange(256), 1 << rnd.randrange(8) if rnd.random() < .3 else 0))
        for c in cases:
            n += 1
            x, y = advance(f, ids, *c), ours(f, ids, *c)
            if x != y:
                bad += 1
                if bad < 12:
                    print("battle", f, "over/worm/dead/hid/fled/caught", c, "Advance", x, "ours", y)
    marks = 0
    for i in range(8):
        for hp in (0, 1, 0x100, 9999):
            for name, at in (("BestKill_ext", DEAD), ("BestHide_ext", HID)):
                c = W65(rom)
                c.ram[0x2206 + 0x80 * i:0x2208 + 0x80 * i] = hp.to_bytes(2, "little")
                kill = name == "BestKill_ext"
                c.call(SY[name], a=1 if kill else 0, x=2 * i if kill else i, M=kill, X=True, far=True)
                marks += 1
                want = 0 if hp else 0x80 >> i
                if c.sram[at] != want or (not kill and (c.ram[0x7C0A] != 0x80 >> i or c.a >> 8)):
                    bad += 1
                    print(name, "slot", i, "hp", hp, hex(c.sram[at]), hex(c.a))
    print(f"{n} battles, {marks} marks: {bad} different")
    return bool(bad)


if __name__ == "__main__":
    sys.exit(main())
