"""Decode the FF5 Advance (GBA, US) script from the user's own ROM.

The output is copyrighted game text: write it under build/ (untracked), never commit it.

Format (same TOSE engine as FF6 Advance, see FF3-Ultimate tools/gba_text.py):
  * One TEXT bank at 0x36DD54: u32 ?, "TEXT", u8 ver, u16 count (6009), u8 ?,
    u32 size, then u32 offsets (relative to the bank start) at +0x10.
  * Characters are frequency-ordered codes; 0x00-0x7F take one byte, 0x80-0x7FF
    take two bytes in UTF-8 style (110xxxxx 10xxxxxx). Code 0x0D ends a string.
  * The dialogue font ("FONT" at 0x3ED9B0) begins with an ASCII->code map
    (u16 per char, 0x00-0x7E, at FONT+8): the decode table for every plain
    ASCII glyph. The other two fonts (0x3EED00, 0x3EF854) share the same map.

Codes seen so far (to be confirmed by tracing): 08E newline, 0B7 wait for key,
0D1 end of a speaker's page, 0B3 Bartz's name, 0A5-0AE speaker portraits/names,
0D2 line break in location names, 0C7 dash.

Layout of the bank (indices; from a first survey, see docs/gba_map.md):
  0-~2410     field dialogue          2460-2540   ability names
  ~2540-2940  battle messages and battle dialogue
  2940-3160   commands and their descriptions
  3160-3310   item descriptions part / blanks
  3310-3560   item names              3560-3620   espers/summons, job descriptions
  3600-3640   job names               3640-3760   spell descriptions
  3760-4300   map titles              4300-4560   menu labels
  4560-4860   spell, ability, monster attack names
  4860-5280   monster names           5280-5560   item descriptions
  5560-6009   rare items, load screen, bestiary/music player and location names

Usage: python3 -I gba_text.py <gba> [first] [last]    -> "index<TAB>text" lines on stdout
"""
import struct
import sys

FONT = 0x3ED9B0
BANK = 0x36DD54
END = 0x0D


def load_table(g, font=FONT):
    assert g[font:font + 4] == b"FONT"
    dec = {}
    for ch in range(0x7F):
        code = struct.unpack_from("<H", g, font + 8 + 2 * ch)[0]
        if code == 0xFFFF:
            break
        dec.setdefault(code, ch)
    return dec


def strings(g, bank=BANK):
    assert g[bank + 4:bank + 8] == b"TEXT"
    count = struct.unpack_from("<H", g, bank + 9)[0]
    offs = struct.unpack_from(f"<{count}I", g, bank + 0x10)
    return [bank + o for o in offs]


def codes(g, p, end=END):
    """Yield the codes of the string at p (terminator excluded)."""
    while True:
        b = g[p]
        if b < 0x80:
            c, p = b, p + 1
        elif b >> 5 == 6:
            c, p = (b & 0x1F) << 6 | (g[p + 1] & 0x3F), p + 2
        else:
            raise ValueError(f"bad lead byte {b:#x} at {p:#x}")
        if c == end:
            return
        yield c


def decode(g, p, dec, end=END):
    out = []
    for c in codes(g, p, end):
        ch = dec.get(c)
        if ch is None or ch < 0x20 or ch in (0x7B, 0x7D):
            out.append("{%03X}" % c)
        else:
            out.append(chr(ch))
    return "".join(out)


def main():
    g = open(sys.argv[1], "rb").read()
    assert g[0xAC:0xB0] == b"BZ5E", "not FF5 Advance (USA)"
    dec = load_table(g)
    ptrs = strings(g)
    first = int(sys.argv[2], 0) if len(sys.argv) > 2 else 0
    last = int(sys.argv[3], 0) if len(sys.argv) > 3 else len(ptrs) - 1
    for i in range(first, last + 1):
        print(f"{i}\t{decode(g, ptrs[i], dec)}")


if __name__ == "__main__":
    main()
