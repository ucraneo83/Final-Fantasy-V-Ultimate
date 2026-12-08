"""Make a PRGPOKE string (test/probe.lua) that replaces a field dialogue with
English test text in the FF5 Ultimate encoding (letter = GBA glyph + $20,
"|" = new line, text ends with $00).

Usage: python3 -I test/dlg_poke.py <ff5a.gba> <ff5-ult.sfc> <dialogue index> "<text>"
Example (the king's first line in the prologue is $15):
  PRGPOKE=$(python3 -I test/dlg_poke.py vanilla_gba/ff5a.gba rom/ff5-ult.sfc 0x15 \
            "King Tycoon: You know I do, dear.|I need you to protect the castle.")
"""
import struct
import sys

FONT = 0x3ED9B0          # GBA dialogue font
DLG_PTRS = 0x082220      # DlgPtrs (C8/2220), 16-bit offsets from Dlg (CA/0000)
DLG = 0x0A0000


def main():
    g = open(sys.argv[1], "rb").read()
    rom = open(sys.argv[2], "rb").read()
    idx = int(sys.argv[3], 0)
    amap = [struct.unpack_from("<H", g, FONT + 8 + 2 * c)[0] for c in range(0x7F)]
    out = bytearray()
    for ch in sys.argv[4]:
        out += b"\x01" if ch == "|" else bytes([amap[ord(ch)] + 0x20])
    out += b"\x00"
    ptr = struct.unpack_from("<H", rom, DLG_PTRS + 2 * idx)[0]
    print("%X=%s" % (DLG + ptr, out.hex()))


if __name__ == "__main__":
    main()
