#!/usr/bin/env python3
"""The Sealed Temple settling on the sea floor (Advance's event effect $1B),
for the Ultimate build: src/ex/temple_u.asm.

usage: gba_temple.py <gba rom> <tiles out> <inc out>

Advance's two sprite sets of the scene (temple, bubbles, dust; the eyes) are
LZ77 blocks with an 8-byte header, and lists of frames made of its console's
sprites (3 halfwords each, tiles in a row). Here every frame becomes a list of
8 x 8 sprites, empty and equal tiles once. The shadow is drawn here: Advance
uses its airship's.

inc: TemplePal (3 x 16 colours: temple and dust, bubbles, eyes; the shadow's
colour is the first palette's last), TempleFrames (offsets), the frames
(count, then x, y, tile, palette and flips), and the steps (frame, time) of
the bubbles, the dust and the eyes.
"""
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gba_miss import lz77  # noqa: E402

SETS = ((0x31DA58, 0x31DD40, 0), (0x31DBAC, 0x31DC7C, 2))     # frames, tiles, palette
PALS = (0x31E0E4 + 8, 0x31E0E4 + 40, 0x31E0BC + 8)            # (8 bytes of header)
SIZES = {(0, 0): (1, 1), (0, 1): (2, 2), (0, 2): (4, 4), (1, 0): (2, 1), (1, 1): (4, 1), (1, 2): (4, 2),
         (2, 0): (1, 2), (2, 1): (1, 4), (2, 2): (2, 4)}


def u16(d, a):
    return struct.unpack_from("<H", d, a)[0]


def signed(v, bits):
    return v - (1 << bits) if v >> (bits - 1) & 1 else v


def pixels(t):
    return tuple(t[i // 2] >> 4 * (i & 1) & 15 for i in range(64))


def tile4(px):
    pl = [[sum((px[y * 8 + x] >> p & 1) << 7 - x for x in range(8)) for y in range(8)] for p in range(4)]
    return bytes(v for a, b in ((0, 1), (2, 3)) for y in range(8) for v in (pl[a][y], pl[b][y]))


def main():
    g = open(sys.argv[1], "rb").read()
    tiles, frames, steps = [], [], []

    def tile(px):
        if px not in tiles:
            tiles.append(px)
        return tiles.index(px)

    for a, gfx, pal in SETS:
        d = lz77(g, gfx)[8:]
        first, nf, na = len(frames), u16(g, a + 4), u16(g, a + 6)
        ft, at = u16(g, a + 8), u16(g, a + 10)
        for k in range(nf):
            q = a + 2 * u16(g, a + 2 * ft + 2 * k)
            out = []
            for i in range(u16(g, q)):
                a0, a1, a2 = struct.unpack_from("<3H", g, q + 2 + 6 * i)
                w, h = SIZES[a0 >> 14, a1 >> 14]
                assert not a1 & 0x3000, "a flipped sprite"
                for n in range(w * h):
                    t = 32 * ((a2 & 1023) + n)
                    px = pixels(d[t:t + 32].ljust(32, b"\0"))
                    if a2 >> 12 > 1:                          # the bubble's first dot: a palette of the
                        px = tuple(v and v + 8 for v in px)   # field's own, its colour 1 is white
                    if any(px):
                        out.append((signed(a1 & 511, 9) + n % w * 8, signed(a0 & 255, 8) + n // w * 8,
                                    tile(px), pal + (a2 >> 12 != 0)))
            frames.append(out)
        for k in range(na):
            q = a + 2 * u16(g, a + 2 * at + 2 * k)
            steps.append([(first + u16(g, q + 6 + 4 * i), u16(g, q + 8 + 4 * i)) for i in range(g[q + 4])])
    # the shadow: the half the original shows, the other half is its mirror image
    half = tuple(15 if x >= (8, 8, 5, 3, 3, 5, 8, 8)[y] else 0 for y in range(8) for x in range(8))
    n = tile(half)
    shadow = len(frames)
    frames.append([(0, 0, n, 0), (8, 0, n, 0x40)])
    assert len(tiles) <= 128, len(tiles)
    open(sys.argv[2], "wb").write(b"".join(map(tile4, tiles)))
    o = ["; tools/gba_temple.py", f"TEMPLE_TILES    = {len(tiles)}", f"TEMPLE_SHADOW   = {shadow}", "TemplePal:"]
    for k, p in enumerate(PALS):
        c = [u16(g, p + 2 * i) for i in range(16)]
        if k == 0:
            c[15] = 0x18C6                                    # the shadow
        if k == 1:
            c[9] = 0x7FFF
        o.append("        .word   " + ",".join(f"${v:04x}" for v in c))
    o.append("TempleFrames:")
    o += [f"        .word   TempleFr{k} - TempleFrames" for k in range(len(frames))]
    for k, f in enumerate(frames):
        o.append(f"TempleFr{k}: .byte {len(f)}" + "".join(
            f",${x & 255:02x},${y & 255:02x},${t:02x},${p:02x}" for x, y, t, p in f))
    steps[3] = [(f, t + 1) for f, t in steps[3]]              # the dust: seen a frame longer than its list
    for name, s in zip(("Still", "Bubble1", "Bubble2", "Dust", "Eyes"), steps):
        o.append(f"Temple{name}: .byte " + "".join(f"{f},{t}," for f, t in s) + "$ff")
    open(sys.argv[3], "w").write("\n".join(o) + "\n")


main()
