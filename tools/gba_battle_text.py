"""English battle messages and battle dialogue from the FF5 Advance script.

Writes battle_text_en.asm (build/gba, never committed: GBA text) with
BattleMsgEnPtrs (256) and BattleDlgEnPtrs (238), 16-bit addresses in the
include's bank, strings in the FF5 Ultimate encoding ending with $00.

GBA indices: battle messages 2546 + id: the 99 the Japanese game uses and
Advance's own to $90 (Finisher, Predict, ...); battle dialogue 2691 + id
(234-237: Advance's new ones, Omega Mk.II's armor and Enuo's Void).
Variables: GBA {0C0}-{0C2} -> $10 n (number n of the message), {0C3} -> $12
(item), {0C4} -> $11 (character), {0C5} -> $13 (spell), {0C6} -> $15
(ability), {0B3} -> $16 (Bartz), {0C7} -> em dash. The battle window shows
one line: a GBA line break becomes a space.

Usage: python3 -I gba_battle_text.py <gba> <out.asm>
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gba_text      # noqa: E402
import ff5u_charmap  # noqa: E402

LISTS = (("BattleMsgEn", 256, lambda i: 2546 + i if i < 145 else None),
         ("BattleDlgEn", 238, lambda i: 2691 + i))
VARS = {0xC0: b"\x10\x00", 0xC1: b"\x10\x01", 0xC2: b"\x10\x02", 0xC3: b"\x12",
        0xC4: b"\x11", 0xC5: b"\x13", 0xC6: b"\x15", 0xB3: b"\x16"}


def main():
    g = open(sys.argv[1], "rb").read()
    ptrs = gba_text.strings(g)
    gc = ff5u_charmap.glyph_codes(g)
    out = ["; English battle text (tools/gba_battle_text.py; GBA text, not committed)"]
    for label, n, fn in LISTS:
        out.append(f"{label}Ptrs:")
        out += [f"        .addr   {label}_{i}" for i in range(n)]
        for i in range(n):
            j = fn(i)
            data = bytearray()
            if j is not None:
                for c in gba_text.codes(g, ptrs[j]):
                    if c < 0x8D:
                        data.append(gc[c])
                    elif c == 0x8E:
                        data.append(0xFF)           # one line: a space
                    elif c == 0xC7:
                        data.append(ff5u_charmap.EM_DASH)
                    elif c in VARS:
                        data += VARS[c]
            while data.endswith(b"\xff"):
                data = data[:-1]
            out.append(f"{label}_{i}:")
            out.append("        .byte   " + ",".join(f"${b:02x}" for b in bytes(data) + b"\x00"))
    open(sys.argv[2], "w").write("\n".join(out) + "\n")


if __name__ == "__main__":
    main()
