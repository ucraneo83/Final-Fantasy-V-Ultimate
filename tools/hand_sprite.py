#!/usr/bin/env python3
"""The menus' and battle's hand without its shadow on the floor, for the
Ultimate build. The shadow is black: over a window's frame it reads as a hole
in the frame. The hand's own outline is closed below instead.

usage: hand_sprite.py <battle_sprites2.3bpp> <out.3bpp>

The hand is 16 x 16: tiles 10, 11 above 26, 27 (3bpp, colour 1 = black).
Its last row is 11; rows 12-15 are the shadow.
"""
import sys

TILES = ((26, 0), (27, 8))      # tile, x of its left column
ROW = 4                         # sprite row 12 in the lower tiles
OUTLINE = range(4, 9)           # columns below the hand's last row


def clean(row, x):
    """colours of sprite row 12 + row at column x"""
    return 1 if row == 0 and x in OUTLINE else 0


if __name__ == "__main__":
    s = bytearray(open(sys.argv[1], "rb").read())
    for t, x0 in TILES:
        for y in range(ROW, 8):
            for o in (2 * y, 2 * y + 1, 16 + y):
                s[t * 24 + o] = 0
            s[t * 24 + 2 * y] = sum(clean(y - ROW, x0 + k) << 7 - k for k in range(8))
    open(sys.argv[2], "wb").write(s)
