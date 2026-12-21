#!/usr/bin/env python3
"""The field's yes/no window in English: "Yes" and "No" in Advance's dialogue
font drawn into the window graphics (tiles $EA-$EF and $FA-$FF, where the
Japanese build has its kana), for the Ultimate build.

usage: gba_yesno.py <gba rom> <window_jp.4bpp> <out.4bpp>

The tiles hold words 16 high: "Yes" in $EA-$EC (top) and $FA-$FC (bottom),
"No" below its Y in $ED-$EE and $FD-$FE (src/field/field-main.asm, _c090f7),
and the gil window's "Gil" in $EF, $DD and $FF, $DE (_c09237). Colours: 1 background, 3 ink, as the
Japanese glyph tiles.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ff5u_charmap  # noqa: E402
import gba_font  # noqa: E402

FIRST = 0xD0            # window_*.4bpp holds tiles $D0-$FF


def width(text, ascii_map, glyphs):
    gl = {chr(c): i for i, c in ascii_map.items()}
    return sum(glyphs[gl[ch]][0] for ch in text)


def word(text, ascii_map, glyphs, w, x, h=16):
    img = [[1] * w for _ in range(h)]
    gl = {chr(c): i for i, c in ascii_map.items()}
    assert x >= 0 and x + width(text, ascii_map, glyphs) <= w + 1, text
    for ch in text:
        cw, rows = glyphs[gl[ch]]
        for r, px in enumerate(rows):
            for c in range(cw):
                if c < len(px) and px[c] == 1 and 0 <= x + c < w and r + 2 < h:
                    img[r + 2][x + c] = 3
        x += cw
    return img


def put_tile(gfx, tile, img, x0, y0):
    t = bytearray(32)
    for y in range(8):
        for x in range(8):
            v = img[y0 + y][x0 + x]
            for b in range(4):
                if v >> b & 1:
                    t[(16 if b >= 2 else 0) + 2 * y + (b & 1)] |= 0x80 >> x
    o = 32 * (tile - FIRST)
    gfx[o:o + 32] = t


def main():
    g = open(sys.argv[1], "rb").read()
    gfx = bytearray(open(sys.argv[2], "rb").read())
    _, glyphs = gba_font.read_font(g, gba_font.DLG_FONT)
    amap = ff5u_charmap.ascii_map(g)
    x = min((24 - width("Yes", amap, glyphs)) // 2, 17 - width("No", amap, glyphs))
    for text, x, top, bottom in (
            ("Yes", x, (0xEA, 0xEB, 0xEC), (0xFA, 0xFB, 0xFC)),
            ("No", x, (0xED, 0xEE), (0xFD, 0xFE)),
            ("Gil", 17 - width("Gil", amap, glyphs), (0xEF, 0xDD), (0xFF, 0xDE))):
        img = word(text, amap, glyphs, 8 * len(top), x)
        for k in range(len(top)):
            put_tile(gfx, top[k], img, 8 * k, 0)
            put_tile(gfx, bottom[k], img, 8 * k, 8)
    open(sys.argv[3], "wb").write(gfx)


if __name__ == "__main__":
    main()
