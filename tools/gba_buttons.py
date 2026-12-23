#!/usr/bin/env python3
"""The L and R tabs of Advance's menus, for the Ultimate build: two 16 x 16
sprites, src/ex/menu_u.asm (MenuTabs_ext).

usage: gba_buttons.py <gba rom> <out>

They are in the block of the menu's sprite tiles the shop's marks are in
(tools/gba_shop.py): the tabs, and a shadow drawn a pixel right of and below
them as another sprite; here in one. Their greys become the hand's
(sprite palette 7). Out: 2 rows of 4 tiles of 4 bits: L and R side by side.
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gba_miss import lz77  # noqa: E402

BLOCK = 0x3ECF48                        # Advance (US)
L, R, SHADOW = 0x188, 0x208, 0x388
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


def main():
    d = lz77(open(sys.argv[1], "rb").read(), BLOCK)
    px = [a + b for a, b in zip(button(d, L), button(d, R))]
    out = bytearray()
    for ty in (0, 8):
        for tx in range(0, 32, 8):
            for lo, hi in ((0, 1), (2, 3)):
                for y in range(8):
                    for b in (lo, hi):
                        out.append(sum((px[ty + y][tx + x] >> b & 1) << 7 - x for x in range(8)))
    open(sys.argv[2], "wb").write(out)


if __name__ == "__main__":
    main()
