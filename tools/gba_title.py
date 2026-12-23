#!/usr/bin/env python3
"""The title menu's sprites for the Ultimate build (src/ex/title_u.asm): its
words in Advance's dialogue font and Advance's hand.

usage: gba_title.py <gba rom> <out>

Out: a sheet of 128 x 64 pixels as 128 tiles of 4 bits (SNES), then two
palettes of 16 colours: Advance's menu sprites' and the same with grey letters.
"""
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gba_font  # noqa: E402
from gba_miss import lz77  # noqa: E402

BLOCK, PALETTE = 0x3ECF48, 0x3ED388     # Advance (US): menu sprites
HAND = 8 + 39 * 32                      # 4 tiles, 16 x 16
LETTER, SHADOW, GREY = 1, 6, 0x3DEF
# the number in the title's corner, one more for every ROM handed out: which one
# a play-tester has
BUILD = 30
# word, x, y in the sheet, width: sprites of 16 x 16
WORDS = (("PRESS ANY BUTTON", 0, 0, 112), ("New Game", 0, 16, 64),
         ("Load Game", 64, 16, 64), ("Extra", 0, 32, 48),
         (f"Build {BUILD}", 0, 48, 64))
HAND_AT = (48, 32)


def main():
    g = open(sys.argv[1], "rb").read()
    _, glyphs = gba_font.read_font(g, gba_font.DLG_FONT)
    code = {chr(c): struct.unpack_from("<H", g, gba_font.DLG_FONT + 8 + 2 * c)[0]
            for c in range(0x20, 0x7F)}
    px = [[0] * 128 for _ in range(64)]
    for text, x0, y0, room in WORDS:
        wide = sum(glyphs[code[ch]][0] for ch in text)
        assert wide <= room, (text, wide)
        x = x0 + ((room - wide) // 2 if room == 112 else 0)
        for ch in text:
            w, rows = glyphs[code[ch]]
            for r, row in enumerate(rows):
                for c, p in enumerate(row):
                    if p and x + c < x0 + room:
                        px[y0 + 2 + r][x + c] = LETTER if p == 1 else SHADOW
            x += w
    hand = lz77(g, BLOCK)[HAND:HAND + 128]
    for t in range(4):
        for i in range(64):
            px[HAND_AT[1] + t // 2 * 8 + i // 8][HAND_AT[0] + t % 2 * 8 + i % 8] = \
                hand[t * 32 + i // 2] >> 4 * (i & 1) & 15
    for y in range(12, 16):             # without its shadow (hand_sprite.py)
        for x in range(16):
            px[HAND_AT[1] + y][HAND_AT[0] + x] = SHADOW if y == 12 and 4 <= x < 9 else 0
    out = bytearray()
    for t in range(128):
        for a, b in ((0, 1), (2, 3)):
            for y in range(8):
                row = px[t // 16 * 8 + y][t % 16 * 8:t % 16 * 8 + 8]
                for p in (a, b):
                    out.append(sum((v >> p & 1) << 7 - k for k, v in enumerate(row)))
    pal = list(struct.unpack_from("<16H", g, PALETTE))
    grey = list(pal)
    grey[LETTER] = GREY
    open(sys.argv[2], "wb").write(bytes(out) + struct.pack("<32H", *pal, *grey))


main()
