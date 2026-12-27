#!/usr/bin/env python3
"""The title menu's sprites for the Ultimate build (src/ex/title_u.asm): its
words in Advance's dialogue font and Advance's hand; and the ribbon "ULTIMATE"
below the logo (our own drawing, assets/title_ribbon.txt: the letters).

usage: gba_title.py <gba rom> <out>

Out: a sheet of 128 x 64 pixels as 128 tiles of 4 bits (SNES), a row of 16
tiles more, four palettes of 16 colours: Advance's menu sprites', the same with
grey letters, the ribbon's two; the ribbon's 36 sprites (4 bytes each) and
their 9 bytes of high bits.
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
# word, x, y in the sheet, width: sprites of 16 x 16
WORDS = (("PRESS ANY BUTTON", 0, 0, 112), ("New Game", 0, 16, 64),
         ("Load Game", 64, 16, 64), ("Extra", 0, 32, 48))
HAND_AT = (48, 32)
# the ribbon: its place on the screen, its size; a blend of black and BLUE in
# two palettes of 13 steps, for the blocks at the ends and in the middle
RIBBON, WIDE, HIGH, BLUE = (40, 104), 176, 24, (2, 11, 27)
MIDDLE = range(3, 8)                    # blocks of 16 pixels
# where its 11 big and 22 small tiles go: big ones in the sheet, small ones in
# two blocks left there and in the row of 16
BIG_AT = [(16 * i, 48) for i in range(8)] + [(64, 32), (80, 32), (96, 32)]
SMALL_AT = [(112 + 8 * (i & 1), 8 * (i >> 1)) for i in range(4)] + [(112, 32), (120, 32)]


def ribbon(px, row):
    """draws it -> its palettes, sprites and their high bits"""
    here = os.path.dirname(os.path.abspath(__file__))
    letters = open(os.path.join(here, "..", "assets", "title_ribbon.txt")).read().split("\n")
    level = [min(1, min(x, WIDE - 1 - x) / (WIDE / 2 - 1)) for x in range(WIDE)]
    pals, steps = [], []
    for part in (False, True):          # white, the letters' shadow, 13 blues
        v = [level[x] for x in range(WIDE) if (x // 16 in MIDDLE) == part]
        s = [min(v) + (max(v) - min(v)) * i / 12 for i in range(13)]
        steps.append(s)
        pals.append([0, 0x7FFF, 0] + [sum(int(round(c * k)) << 5 * n for n, c in enumerate(BLUE)) for k in s])
    pic = [[0] * WIDE for _ in range(HIGH)]
    for y in range(HIGH):
        for x in range(WIDE):
            s = steps[x // 16 in MIDDLE]
            c = 3 + min(range(13), key=lambda i: abs(s[i] - level[x]))
            if y in (0, HIGH - 1) or x in (0, WIDE - 1):
                c = 1
            pic[y][x] = c
    for shadow in (1, 0):
        for y, line in enumerate(letters):
            for x, ch in enumerate(line):
                if ch == "#":
                    pic[y + shadow][x + shadow] = 2 if shadow else 1
    sprites, high = [], []
    small = [(x, y, 0x80 + x // 8 + 16 * (y // 8), None) for x, y in SMALL_AT] + [(8 * i, 0, 0xB0 + i, row) for i in range(16)]
    for i in range(WIDE // 16):
        x0, y0 = BIG_AT[i]
        for y in range(16):
            px[y0 + y][x0:x0 + 16] = pic[y][16 * i:16 * i + 16]
        sprites.append((RIBBON[0] + 16 * i, RIBBON[1], 0x80 + x0 // 8 + 16 * (y0 // 8), 0x31 | (i in MIDDLE) << 1))
        high.append(2)
    for i in range(WIDE // 8):
        x0, y0, t, to = small[i]
        for y in range(8):
            (to or px)[y0 + y][x0:x0 + 8] = pic[16 + y][8 * i:8 * i + 8]
        sprites.append((RIBBON[0] + 8 * i, RIBBON[1] + 16, t, 0x30 | (to is None) | (i // 2 in MIDDLE) << 1))
        high.append(0)
    while len(sprites) < 36:
        sprites.append((0, 0xF0, 0, 0))
        high.append(0)
    return pals, bytes(v for s in sprites for v in s), bytes(
        sum(high[i + k] << 2 * k for k in range(4)) for i in range(0, 36, 4))


def tiles(px):
    out = bytearray()
    for t in range(len(px) * len(px[0]) // 64):
        w = len(px[0]) // 8
        for a, b in ((0, 1), (2, 3)):
            for y in range(8):
                row = px[t // w * 8 + y][t % w * 8:t % w * 8 + 8]
                for p in (a, b):
                    out.append(sum((v >> p & 1) << 7 - k for k, v in enumerate(row)))
    return bytes(out)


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
    more = [[0] * 128 for _ in range(8)]
    pals, sprites, high = ribbon(px, more)
    pal = list(struct.unpack_from("<16H", g, PALETTE))
    grey = list(pal)
    grey[LETTER] = GREY
    open(sys.argv[2], "wb").write(tiles(px) + tiles(more) + struct.pack("<64H", *pal, *grey, *pals[0], *pals[1])
                                  + sprites + high)


main()
