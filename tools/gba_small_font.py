"""The English 8x8 menu font: the Japanese small font with its letter tiles
redrawn from the FF5 Advance menu font, at the FF5 Ultimate codes.

The output is copyrighted font data, made at build into build/gba from the
user's ROMs and never committed.

Japanese small font (src/gfx/small_font_jp.2bpp, ripped): 256 tiles, 2bpp,
colour 1 = background, 3 = letter. Tiles $00-$1F (window and gauge pieces),
$E0-$E2, $E3-$F4 (icons) and $F6-$FE are kept; every GBA glyph is drawn at
its FF5U code (tools/ff5u_charmap.py), letter in colour 3, the GBA shadow in
colour 2 (black, as Advance's: the menu palettes), centred in the 8-pixel cell.
Advance's icons have a third shade, grey, which a 2bpp tile has no room for
(its shadow is black): the item and magic icons ($E3-$F4) are Advance's shapes
in solid white with a shadow as the letters'; the three orbs keep their inner
lines. The status icons ($3A-$40) keep the Japanese shapes,
their grey as the dark side (the mostly grey ones the other way round).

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


STATUS = {0xAF: 0x3A, 0xB0: 0x3B, 0xB1: 0x3C, 0xB2: 0x3D, 0xB3: 0x3E, 0xB4: 0x3F, 0xB5: 0x40}
# the item and magic icons: code -> Advance's glyph (by its FF5U code)
ITEM = {0xE3: 0x9C, 0xE4: 0xAC, 0xE5: 0xAD, 0xE6: 0xAE, 0xE7: 0x9A, 0xE8: 0x9B,
        0xE9: 0x9F, 0xEA: 0xA1, 0xEB: 0xA2, 0xEC: 0xA3, 0xED: 0xA4, 0xEE: 0xA5,
        0xEF: 0xA6, 0xF0: 0xA7, 0xF1: 0xA8, 0xF2: 0xA9, 0xF3: 0xAA, 0xF4: 0xAB}
# glyphs drawn shade by shade (1 white, 2 dark, 3 grey) -> letter 1, shadow 2
SHADES = {0xAD: {1: 1, 2: 2, 3: 1}, 0xAC: {1: 1, 2: 1, 3: 2}, 0xAE: {1: 2, 2: 2, 3: 1}}


def shape(code, rows):
    """the glyph's white and grey in white, a shadow right of and below it, not
    in its own gaps (a helmet or an armour would be more black than white)"""
    px = [(list(r) + [0] * 8)[:8] for r in rows[:8]]
    if code in SHADES:
        return [[SHADES[code].get(p, 0) for p in r] for r in px]
    on = [[p in (1, 3) for p in r] for r in px]

    def shadow(x, y):
        beside = x and on[y][x - 1] or y and on[y - 1][x]
        return beside and not (any(on[y][:x]) and any(on[y][x + 1:]))
    return [[1 if on[y][x] else 2 if shadow(x, y) else 0 for x in range(8)] for y in range(8)]


# the battle's gauge (and Config's): the Japanese one has a grey frame, which
# the black shadow colour would make black. As Advance's, a light rounded frame
# and a solid bar; the track inside is dark. $F6-$FE, $0C: 0-8 pixels of bar; $0A,
# $10 the ends, $0B the right end with the window's edge
def gauge():
    out = {}
    for k in range(9):
        out[0xF6 + k] = ["11111111", "33333333", "22222222"] + ["3" * k + "2" * (8 - k)] * 3 + \
                        ["22222222", "33333333"]
    out[0x0C] = out[0xF6]               # (the empty part, battle and Config)
    out[0x0A] = ["11111111", "11111113"] + ["11111132"] * 5 + ["11111113"]
    out[0x10] = ["11111111", "31111111"] + ["23111111"] * 5 + ["31111111"]
    out[0x0B] = ["11111232", "31111232"] + ["23111232"] * 5 + ["31111232"]
    return {c: bytes(sum((int(ch) >> b & 1) << 7 - x for x, ch in enumerate(r)) for r in rows for b in (0, 1))
            for c, rows in out.items()}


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
    for c in range(0x3A, 0x41):
        font[c * 16:(c + 1) * 16] = icon(font[c * 16:(c + 1) * 16])
    by = {c: rows for (_, rows), c in zip(glyphs, map(codes.get, range(len(glyphs))))}
    for c in range(0x9A, 0xB7):
        if c in STATUS:
            font[c * 16:(c + 1) * 16] = font[STATUS[c] * 16:(STATUS[c] + 1) * 16]
        else:
            font[c * 16:(c + 1) * 16] = tile(shape(c, by[c]), 8)
    for c, src in ITEM.items():
        font[c * 16:(c + 1) * 16] = font[src * 16:(src + 1) * 16]
    for c, t in gauge().items():
        font[c * 16:(c + 1) * 16] = t
    # the battle's small "HP"/"MP" label halves (the Japanese font's $5D-$5F,
    # where the FF5U codes put the letters m, h, p): kept at the spare codes
    # LABEL_CODES for the battle's BG2 labels (gba_names.py BtlLabelTiles)
    jp = open(sys.argv[2], "rb").read()
    for src, dst in zip((0x5D, 0x5E, 0x5F), ff5u_charmap.LABEL_CODES):
        font[dst * 16:(dst + 1) * 16] = jp[src * 16:(src + 1) * 16]
    open(sys.argv[3], "wb").write(font)


if __name__ == "__main__":
    main()
