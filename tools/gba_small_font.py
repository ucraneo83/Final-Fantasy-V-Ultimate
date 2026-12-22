"""The English 8x8 menu font: the Japanese small font with its letter tiles
redrawn from the FF5 Advance menu font, at the FF5 Ultimate codes.

The output is copyrighted font data, made at build into build/gba from the
user's ROMs and never committed.

Japanese small font (src/gfx/small_font_jp.2bpp, ripped): 256 tiles, 2bpp,
colour 1 = background, 3 = letter. Tiles $00-$1F (window and gauge pieces),
$E0-$E2, $E3-$F4 (icons) and $F6-$FE are kept; every GBA glyph is drawn at
its FF5U code (tools/ff5u_charmap.py), letter in colour 3, the GBA shadow in
colour 2 (black, as Advance's: the menu palettes), centred in the 8-pixel cell.
The Japanese icons were drawn with that colour grey: those mostly white keep
their shape in white with it as the dark side; those mostly grey (hammers,
rings...) are drawn the other way round.

Usage: python3 -I gba_small_font.py <gba> <small_font_jp.2bpp> <out.2bpp>
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gba_font      # noqa: E402
import ff5u_charmap  # noqa: E402

MENU_FONT = 0x3EF854


def tile(rows, width):
    px = [[1] * 8 for _ in range(8)]
    x0 = max(0, (8 - width) // 2)
    for r, row in enumerate(rows[:8]):
        for x, p in enumerate(row[:width]):
            if x0 + x < 8 and p:
                px[r][x0 + x] = 3 if p == 1 else 2
    out = bytearray()
    for r in range(8):
        lo = hi = 0
        for x in range(8):
            lo |= (px[r][x] & 1) << (7 - x)
            hi |= (px[r][x] >> 1) << (7 - x)
        out += bytes([lo, hi])
    return bytes(out)


ICONS = [*range(0x3A, 0x41), *range(0x9A, 0xB7), *range(0xE0, 0xF5)]


def icon(t):
    px = [(t[2 * y] >> 7 - x & 1) | (t[2 * y + 1] >> 7 - x & 1) << 1 for y in range(8) for x in range(8)]
    grey, white = px.count(2), px.count(3)
    if grey > white:
        px = [{2: 3, 3: 2}.get(p, p) for p in px]
    return bytes(sum((px[8 * y + x] >> b & 1) << 7 - x for x in range(8)) for y in range(8) for b in (0, 1))


def main():
    g = open(sys.argv[1], "rb").read()
    font = bytearray(open(sys.argv[2], "rb").read())
    height, glyphs = gba_font.read_font(g, MENU_FONT)
    assert height == 8
    codes = ff5u_charmap.glyph_codes(g, len(glyphs))
    for i, (w, rows) in enumerate(glyphs):
        c = codes[i]
        if c < 0x20 or (0xE3 <= c <= 0xF4) or (0xF6 <= c <= 0xFE):
            continue
        font[c * 16:(c + 1) * 16] = tile(rows, w)
    glyph = {codes[i] for i in range(len(glyphs))}
    for c in ICONS:
        if c in (0xAD, 0xE5):           # black magic: a dark orb
            continue
        if c not in glyph or 0xE3 <= c <= 0xF4:
            font[c * 16:(c + 1) * 16] = icon(font[c * 16:(c + 1) * 16])
    # the battle's small "HP"/"MP" label halves (the Japanese font's $5D-$5F,
    # where the FF5U codes put the letters m, h, p): kept at the spare codes
    # LABEL_CODES for the battle's BG2 labels (gba_names.py BtlLabelTiles)
    jp = open(sys.argv[2], "rb").read()
    for src, dst in zip((0x5D, 0x5E, 0x5F), ff5u_charmap.LABEL_CODES):
        font[dst * 16:(dst + 1) * 16] = jp[src * 16:(src + 1) * 16]
    open(sys.argv[3], "wb").write(font)


if __name__ == "__main__":
    main()
