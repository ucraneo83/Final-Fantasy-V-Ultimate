"""Advance's dialogue portraits for the SNES field (FF5 Ultimate, R3).

Advance draws the speaker's portrait at the left of the dialogue window: a
32 x 40 sprite (script codes $0A5-$0B2: Bartz, Lenna, Galuf, Faris, Krile,
Boko, Cid, Mid, Dorgann, Kelger, Xezat, King Tycoon, Gilgamesh, Exdeath).
Its table at 0x1446E8 holds six pointers a portrait: three tile sets (LZ77,
20 tiles of 4bpp, 4 a row) and three palettes (16 colours): the dialogue's,
a grey one and a blue one. Only the first is used here.

Output (build/gba, never committed: GBA graphics), 800 bytes a portrait:
  384 bytes  the upper tile row of six 16 x 16 sprites (2 x 3, 12 tiles)
  384 bytes  their lower tile row (the sprites of the last row: blank)
   32 bytes  the palette
The SNES draws them as sprites (src/ex/face_u.asm): the two tile rows go to
the sprite tiles $1E0-$1EB and $1F0-$1FB.

Usage: python3 -I gba_portraits.py <gba> <out.bin>
"""
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gba_monsters  # noqa: E402

TABLE, COUNT = 0x1446E8, 14
W, H = 4, 5


def main():
    g = open(sys.argv[1], "rb").read()
    out = bytearray()
    for c in range(COUNT):
        pt, pp = (struct.unpack_from("<I", g, TABLE + 4 * (6 * c + k))[0] - 0x08000000
                  for k in (0, 3))
        d = gba_monsters.lz77(g, pt)
        n = d[4] | d[5] << 8
        assert n == W * H, (c, n)
        tiles = [gba_monsters.snes4(d[8 + 32 * t:40 + 32 * t]) for t in range(n)]

        def tile(x, y):
            return tiles[y * W + x] if y < H else bytes(32)
        rows = [bytearray(), bytearray()]
        for s in range(6):
            cx, cy = s % 2, s // 2
            for r in range(2):
                for k in range(2):
                    rows[r] += tile(2 * cx + k, 2 * cy + r)
        assert g[pp:pp + 8] == bytes([3, 0, 0, 0, 16, 0, 0, 0])
        out += rows[0] + rows[1] + g[pp + 8:pp + 40]
    assert len(out) == 800 * COUNT
    open(sys.argv[2], "wb").write(out)


if __name__ == "__main__":
    main()
