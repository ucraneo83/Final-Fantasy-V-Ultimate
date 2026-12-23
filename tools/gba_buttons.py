#!/usr/bin/env python3
"""The L and R tabs of Advance's menus, for the Ultimate build: two 16 x 16
sprites, src/ex/menu_u.asm (MenuTabs_ext).

usage: gba_buttons.py <gba rom> <tabs out> <buttons out>

They are in the block of the menu's sprite tiles the shop's marks are in
(tools/gba_shop.py): the tabs, and a shadow drawn a pixel right of and below
them as another sprite; here in one. Their greys become the hand's
(sprite palette 7). Out: 2 rows of 4 tiles of 4 bits: L and R side by side.

The second file: Status's A button with "More", then Equip's B button with
": Back" (Advance's words, in its menu font), each 48 x 16: a block of 2 rows
of 4 tiles (the button, the words' first half) and one of 2 rows of 2.
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ff5u_charmap  # noqa: E402
import gba_font  # noqa: E402
import gba_text  # noqa: E402
from gba_miss import lz77  # noqa: E402

BLOCK = 0x3ECF48                        # Advance (US)
L, R, SHADOW = 0x188, 0x208, 0x388
A, B = 0x88, 0x108
MORE, BACK = 4488, 4502                 # texts
MENU_FONT = 0x3EF854
HAND = {1: 2, 2: 3, 3: 4, 4: 6, 5: 7, 6: 1}     # white, four greys, black


def sprite(d, at):
    """16 x 16: tiles 0 1 / 2 3"""
    return [[d[at + (y // 8 * 2 + x // 8) * 32 + y % 8 * 4 + x % 8 // 2] >> 4 * (x & 1) & 15
             for x in range(16)] for y in range(16)]


def button(d, at):
    tab, shadow = sprite(d, at), sprite(d, SHADOW)
    assert set(sum(tab, [])) - {5} == {0, 1, 2, 3, 4, 6} and set(sum(shadow, [])) == {0, 6}, "not the tabs"
    return [[HAND[tab[y][x] or 6] if tab[y][x] or x and y and shadow[y - 1][x - 1] else 0
             for x in range(16)] for y in range(16)]


def tiles(px, x0, x1):
    """2 rows of tiles of 4 bits, columns x0 to x1"""
    out = bytearray()
    for ty in (0, 8):
        for tx in range(x0, x1, 8):
            for lo, hi in ((0, 1), (2, 3)):
                for y in range(8):
                    for b in (lo, hi):
                        out.append(sum((px[ty + y][tx + x] >> b & 1) << 7 - x for x in range(8)))
    return out


# the round buttons have a few greys more: the nearest of the hand's
ROUND = {**HAND, 9: 3, 10: 3, 11: 4, 12: 4, 13: 2}


def labelled(g, d, at, text):
    """a round button and its word: 48 x 16"""
    b = sprite(d, at)
    used = set(sum(b, []))
    assert {0, 1, 2, 3, 6} <= used <= set(ROUND) | {0}, "not a button"
    px = [[ROUND.get(v, 0) for v in r] + [0] * 32 for r in b]
    _, glyphs = gba_font.read_font(g, MENU_FONT)
    codes = ff5u_charmap.glyph_codes(g, len(glyphs))
    wide = {codes[i]: gl for i, gl in enumerate(glyphs)}
    cc = ff5u_charmap.char_codes(g)
    word = gba_text.decode(g, gba_text.strings(g)[text], gba_text.load_table(g)).strip()
    pen = 16
    for ch in word:
        w, rows = wide[cc[ch]]
        for y, row in enumerate(rows[:8]):
            for x, p in enumerate(row[:8]):
                if p == 1:
                    px[y + 2][pen + x] = 2
                elif p == 2 and not px[y + 2][pen + x]:
                    px[y + 2][pen + x] = 1
        pen += max(w, 1)
    assert pen <= 48, (word, pen)
    return tiles(px, 0, 32) + tiles(px, 32, 48)


def main():
    g = open(sys.argv[1], "rb").read()
    d = lz77(g, BLOCK)
    open(sys.argv[2], "wb").write(tiles([a + b for a, b in zip(button(d, L), button(d, R))], 0, 32))
    open(sys.argv[3], "wb").write(labelled(g, d, A, MORE) + labelled(g, d, B, BACK))


if __name__ == "__main__":
    main()
