"""Convert a FF5 Advance font into the SNES dialogue renderer's format.

The output is copyrighted font data: it is written under build/ at build time
from the user's GBA ROM and never committed.

GBA FONT block (same TOSE engine as FF6 Advance):
  +0 "FONT", +4 u8 height (12 dialogue, 8 menu), +5 u8 bits per pixel (2),
  +6 u16 glyph count, +8 u16 ASCII->glyph map (0x00-0x7E, 0xFFFF ends it),
  +0x108 u32 glyph offsets (from the block start). Each glyph: 2 bytes before
  its offset - 4: u8 width (advance, pixels), u8 bytes per row; then, from
  offset - 2, `height` rows of that many bytes, 4 pixels per byte, low bits
  first; pixel 1 = letter, 2 = shadow.

SNES dialogue glyph (field renderer, LoadGlyph): 24 bytes, 16x12 pixels,
1 bpp: 12 bytes for the left 8 columns (one per row, bit 7 = leftmost), then
12 bytes for the right 8 columns. Only the letter pixels are kept (the
Japanese window draws no shadow).

Codes follow the FF5 Ultimate encoding (tools/ff5u_charmap.py); codes
$20-$FF are written, unused ones blank; $FF (space) gets the space's width.

Usage: python3 -I gba_font.py <gba> <glyphs.bin> <widths.bin> [font offset]
"""
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ff5u_charmap  # noqa: E402

DLG_FONT = 0x3ED9B0
FIRST, LAST = 0x20, 0xFF
# blank letters of 16 and 8 pixels: the indent of a page with a portrait
# (tools/gba_dlg_import.py; codes no glyph and no menu letter uses here)
INDENT = {0xF0: 16, 0xF1: 8}


def read_font(g, f):
    assert g[f:f + 4] == b"FONT"
    height, bpp, count = g[f + 4], g[f + 5], struct.unpack_from("<H", g, f + 6)[0]
    assert bpp == 2
    glyphs = []
    for i in range(count):
        off = f + struct.unpack_from("<I", g, f + 0x108 + 4 * i)[0]
        width, bpr = g[off - 4], g[off - 3]
        rows = []
        for r in range(height):
            px = []
            for b in g[off - 2 + r * bpr:off - 2 + (r + 1) * bpr]:
                px += [(b >> (2 * k)) & 3 for k in range(4)]
            rows.append(px)
        glyphs.append((width, rows))
    return height, glyphs


def snes_glyph(rows):
    left, right = bytearray(12), bytearray(12)
    for r, px in enumerate(rows[:12]):
        for x, p in enumerate(px[:16]):
            if p == 1:
                if x < 8:
                    left[r] |= 0x80 >> x
                else:
                    right[r] |= 0x80 >> (x - 8)
    return bytes(left + right)


def main():
    g = open(sys.argv[1], "rb").read()
    font = int(sys.argv[4], 0) if len(sys.argv) > 4 else DLG_FONT
    height, glyphs = read_font(g, font)
    assert height == 12, "the dialogue renderer needs a 12-row font"
    codes = ff5u_charmap.glyph_codes(g, len(glyphs), font)
    by_code = {c: i for i, c in codes.items()}
    assert not set(INDENT) & set(by_code)
    gfx, widths = bytearray(), bytearray()
    for code in range(FIRST, LAST + 1):
        i = by_code.get(code)
        if i is not None:
            w, rows = glyphs[i]
            gfx += snes_glyph(rows)
            widths.append(w)
        else:
            gfx += bytes(24)
            widths.append(INDENT.get(code, 0))
    open(sys.argv[2], "wb").write(gfx)
    open(sys.argv[3], "wb").write(widths)


if __name__ == "__main__":
    main()
