"""The FF5 Ultimate text encoding: one code table for dialogue, menus and battle.

The Japanese engine writes some characters as fixed codes (digits are code +
$53, the menus draw labels such as HP, MP and TIME with the big-symbol
capitals at $D3-$E6), so those keep their Japanese codes:
  $53-$5C 0-9, $5D-$5F m h p, $C5 -, $C7 em dash, $C9 !, $CB ?, $CD %,
  $CE /, $CF :, $D2 ., $D3 A, $D4 B, $D5 X, $D6 Y, $D7 L, $D8 R, $D9 E,
  $DA H, $DB M, $DC P, $DD S, $DE C, $DF T, $E2 +, $F5 U,
  $FF space (the Japanese blank).
Every other GBA glyph takes the next free code below $E0 (the kana codes are
free in English), from $60 up: battle uses tiles $10-$4F of the 8x8 font as a
work area. $00-$1F stay control codes (dialogue) and icons (menus);
the menu font keeps its arrows ($E0 $E1), item and magic icons ($E3-$F4) and
gauge pieces ($F6-$FE), so no letter goes there.

The GBA glyph numbers are those of the FF5 Advance fonts (all three share one
ASCII map); the table is made from the user's GBA ROM, so it holds no data of
its own.
"""
import struct

FONT = 0x3ED9B0

FIXED = {
    "0": 0x53, "1": 0x54, "2": 0x55, "3": 0x56, "4": 0x57,
    "5": 0x58, "6": 0x59, "7": 0x5A, "8": 0x5B, "9": 0x5C,
    "m": 0x5D, "h": 0x5E, "p": 0x5F,
    "-": 0xC5, "!": 0xC9, "?": 0xCB, "%": 0xCD, "/": 0xCE, ":": 0xCF,
    ".": 0xD2, "A": 0xD3, "B": 0xD4, "X": 0xD5, "Y": 0xD6, "L": 0xD7,
    "R": 0xD8, "E": 0xD9, "H": 0xDA, "M": 0xDB, "P": 0xDC, "S": 0xDD,
    "C": 0xDE, "T": 0xDF, "+": 0xE2, "U": 0xF5, " ": 0xFF,
}
GLYPH_EM_DASH = 85
EM_DASH = 0xC7

# letters go to $60-$C4 and the odd codes first: battle blanks the 8x8 font's
# tiles $10-$4F and uses them as a work area (the Japanese dakuten kana there
# are drawn as base kana + mark), so $20-$52 is only a last resort
FREE = ([c for c in range(0x60, 0xC5)] + [0xC6, 0xC8, 0xCA] +
        [c for c in range(0x20, 0x53)])
# spare codes of the 8x8 font for the battle's BG2 labels: "Defend" (4 tiles),
# "Row" (3), and the MP box's "Uses" (4) and "MP" (2), drawn as the
# proportional fonts draw them (gba_small_font.py, gba_names.py
# BtlLabelTiles). The first three held the Japanese small "HP"/"MP" label
# halves until build 32; the rest are the last of the last-resort letter codes
# (glyph_codes gives them out from $20 up)
LABEL_CODES = (0xCC, 0xD0, 0xD1, 0x4D, 0x4E, 0x4F, 0x50, 0x47, 0x48, 0x49, 0x4A, 0x4B, 0x4C)
LABEL_TEXT = ((2940, 4), (2939, 3), ("Uses", 4), ("MP", 2))     # Advance's text or a word, tiles


def ascii_map(g, font=FONT):
    """GBA glyph number -> ASCII character (first ASCII code mapped to it)."""
    amap = {}
    for ch in range(0x7F):
        code = struct.unpack_from("<H", g, font + 8 + 2 * ch)[0]
        if code == 0xFFFF:
            break
        amap.setdefault(code, ch)
    return amap


def glyph_codes(g, count=141, font=FONT):
    """GBA glyph number -> FF5U code."""
    amap = ascii_map(g, font)
    codes, used = {}, set()
    for i in range(count):
        ch = amap.get(i)
        if i == GLYPH_EM_DASH:
            codes[i] = EM_DASH
        elif ch is not None and chr(ch) in FIXED:
            codes[i] = FIXED[chr(ch)]
        else:
            continue
        used.add(codes[i])
    free = iter(c for c in FREE if c not in used)
    for i in range(count):
        if i not in codes:
            codes[i] = next(free)
    return codes


def char_codes(g, font=FONT):
    """ASCII character -> FF5U code (for test text and names)."""
    amap = ascii_map(g, font)
    gc = glyph_codes(g, font=font)
    out = {}
    for i, ch in amap.items():
        if ch >= 0x20 and i in gc:
            out.setdefault(chr(ch), gc[i])
    out[" "] = 0xFF
    return out
