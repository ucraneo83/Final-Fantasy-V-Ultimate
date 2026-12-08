"""Make a PRGPOKE string (test/probe.lua) that replaces a field dialogue with
English test text in the FF5 Ultimate encoding (tools/ff5u_charmap.py,
"|" = new line, text ends with $00).

Usage: python3 -I test/dlg_poke.py <ff5a.gba> <ff5-ult.sfc> <dialogue index> "<text>"
Example (the king's first line in the prologue is $15):
  PRGPOKE=$(python3 -I test/dlg_poke.py vanilla_gba/ff5a.gba rom/ff5-ult.sfc 0x15 \
            "King Tycoon: You know I do, dear.|I need you to protect the castle.")
"""
import os
import struct
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools"))
import ff5u_charmap  # noqa: E402

FONT = 0x3ED9B0          # GBA dialogue font
DLG_PTRS = 0x082220      # DlgPtrs (C8/2220), 16-bit offsets from Dlg (CA/0000)
DLG = 0x0A0000


def main():
    g = open(sys.argv[1], "rb").read()
    rom = open(sys.argv[2], "rb").read()
    idx = int(sys.argv[3], 0)
    cc = ff5u_charmap.char_codes(g)
    out = bytearray()
    for ch in sys.argv[4]:
        out += b"\x01" if ch == "|" else bytes([cc[ch]])
    out += b"\x00"
    ptr = struct.unpack_from("<H", rom, DLG_PTRS + 2 * idx)[0]
    print("%X=%s" % (DLG + ptr, out.hex()))


if __name__ == "__main__":
    main()
