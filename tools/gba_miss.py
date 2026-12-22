#!/usr/bin/env python3
"""The battle's "MISS" sprite from Advance, for the Ultimate build: the
Japanese one is two tiles (68 and 69) of battle_sprites1, before the digits.

usage: gba_miss.py <gba rom> <battle_sprites1_jp.3bpp> <out.3bpp>

Advance keeps its two tiles apart, in the console's own LZ77 format: an 8 byte
header and 2 tiles of 4 bits, in the same colours (1 outline, 7 fill).
"""
import struct
import sys

MISS = 0x241340         # Advance (US)
TILE = 68


def lz77(g, o):
    size = struct.unpack_from("<I", g, o)[0]
    assert size & 0xFF == 0x10, "no LZ77 block at %x" % o
    out, p = bytearray(), o + 4
    while len(out) < size >> 8:
        flags = g[p]
        p += 1
        for i in range(8):
            if len(out) >= size >> 8:
                break
            if flags & 0x80 >> i:
                a, b = g[p], g[p + 1]
                p += 2
                for _ in range((a >> 4) + 3):
                    out.append(out[-((a & 15) << 8 | b) - 1])
            else:
                out.append(g[p])
                p += 1
    return bytes(out)


def tile3(t):
    px = [(t[i // 2] >> 4 * (i & 1)) & 15 for i in range(64)]
    assert set(px) <= {0, 1, 7}, "not the MISS tiles"
    pl = [[sum((px[y * 8 + x] >> p & 1) << 7 - x for x in range(8)) for y in range(8)]
          for p in range(3)]
    return bytes(v for y in range(8) for v in (pl[0][y], pl[1][y])) + bytes(pl[2])


if __name__ == "__main__":
    gba, src, out = sys.argv[1:]
    d = lz77(open(gba, "rb").read(), MISS)
    assert len(d) == 72
    s = bytearray(open(src, "rb").read())
    s[TILE * 24:(TILE + 2) * 24] = tile3(d[8:40]) + tile3(d[40:72])
    open(out, "wb").write(s)
