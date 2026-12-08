"""The proportional menu font (src/ex/vwf_menu.asm): the FF5 Advance menu font
by FF5 Ultimate code.

The output is copyrighted font data, made at build into build/gba from the
user's GBA ROM and never committed.

256 records of 17 bytes, by code: width (advance in pixels; 0 = not a
letter: icons, gauges and frames keep their 8x8 tile), then 8 rows of the
letter (bit 7 = leftmost pixel), then 8 rows of the shadow.

Usage: python3 -I gba_menu_vwf_font.py <gba> <out.bin>
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gba_font      # noqa: E402
import ff5u_charmap  # noqa: E402

MENU_FONT = 0x3EF854


def main():
    g = open(sys.argv[1], "rb").read()
    height, glyphs = gba_font.read_font(g, MENU_FONT)
    codes = ff5u_charmap.glyph_codes(g, len(glyphs))
    out = bytearray(256 * 17)
    for i, (w, rows) in enumerate(glyphs):
        c = codes[i]
        rec = bytearray(17)
        rec[0] = max(w, 1) if c != 0xFF else w
        for r in range(8):
            for x, p in enumerate(rows[r][:8]):
                if p == 1:
                    rec[1 + r] |= 0x80 >> x
                elif p == 2:
                    rec[9 + r] |= 0x80 >> x
        out[c * 17:(c + 1) * 17] = rec
    open(sys.argv[2], "wb").write(out)


if __name__ == "__main__":
    main()
