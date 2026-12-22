#!/usr/bin/env python3
"""The shop's marks from Advance (better, worse, the same), for the Ultimate
build: 3 sprite tiles and their colours, src/ex/shop_u.asm.

usage: gba_shop.py <gba rom> <out>

Out: 3 tiles of 4 bits in the SNES's format (up, down, equal), then the 16
colours of their palette. In Advance they are in a block of the menu's sprite
tiles in the console's own LZ77 format.
"""
import struct
import sys

import os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gba_miss import lz77  # noqa: E402

BLOCK, PALETTE = 0x3ECF48, 0x3ED388     # Advance (US)
MARKS = (0x5E8, 0x7A8, 0x7E8)           # up, down, equal


def tile4(t):
    px = [(t[i // 2] >> 4 * (i & 1)) & 15 for i in range(64)]
    assert set(px) <= {0, 1, 6, 7, 8}, "not a mark"
    pl = [[sum((px[y * 8 + x] >> p & 1) << 7 - x for x in range(8)) for y in range(8)]
          for p in range(4)]
    return bytes(v for a, b in ((0, 1), (2, 3)) for y in range(8) for v in (pl[a][y], pl[b][y]))


gba = open(sys.argv[1], "rb").read()
d = lz77(gba, BLOCK)
open(sys.argv[2], "wb").write(b"".join(tile4(d[o:o + 32]) for o in MARKS)
                              + gba[PALETTE:PALETTE + 32])
