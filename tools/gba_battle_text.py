"""English battle messages and battle dialogue from the FF5 Advance script.

Writes battle_text_en.asm (build/gba, never committed: GBA text) with
BattleMsgEnPtrs (256) and BattleDlgEnPtrs (238), 16-bit addresses in the
include's bank, strings in the FF5 Ultimate encoding ending with $00.

GBA indices: battle messages 2546 + id: the 99 the Japanese game uses and
Advance's own to $90 (Finisher, Predict, ...); battle dialogue 2691 + id
(234-237: Advance's new ones, Omega Mk.II's armor and Enuo's Void).
Variables: GBA {0C0}-{0C2} -> $10 n (number n of the message), {0C3} -> $12
(item), {0C4} -> $15 (ability), {0C5} -> $13 (spell), {0C6} -> $11 (who
gained a level), {0B3} -> $16 (Bartz), {0C7} -> em dash. The battle window shows
one line: a GBA line break becomes a space.

ProphecyEn: the crystal prophecy that scrolls over the stars after the last
battle (btlgfx _c1f82b, 40 lines of one string each, $01 between them, $00
at the end): Advance's texts 3149-3157, a GBA line break a new line, blank
lines where the Japanese text has them.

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
        0xC4: b"\x15", 0xC5: b"\x13", 0xC6: b"\x11", 0xB3: b"\x16"}

WANT = {47: 0x11, 48: 0x11, 49: 0x15, 50: 0x13, 51: 0x15}      # as the Japanese messages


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
            # who gained a level, what was gained (the codes were once swapped:
            # "Other gained a level!")
            if label == "BattleMsgEn" and i in WANT:
                assert WANT[i] in data, (i, data.hex())
            out.append(f"{label}_{i}:")
            out.append("        .byte   " + ",".join(f"${b:02x}" for b in bytes(data) + b"\x00"))
    # the crystal prophecy: Advance's lines put where the Japanese text has
    # its lines (the 40 lines scroll through a ring of 16: a line put where
    # the Japanese has a blank shows again, dimmed, 13-15 lines later)
    sp = ff5u_charmap.FIXED[" "]

    def gl(t):
        lines, cur = [], []
        for c in gba_text.codes(g, ptrs[t]):
            if c == 0x8E:
                lines.append(cur)
                cur = []
            elif c < 0x8D:
                cur.append(gc[c])
            elif c == 0xC7:
                cur.append(ff5u_charmap.EM_DASH)
        out_ = []
        for ln in lines + [cur]:
            while ln and ln[-1] == sp:
                ln = ln[:-1]
            out_.append(ln)
        return out_
    sp = ff5u_charmap.FIXED[" "]
    p2 = gl(3150)                        # 4 lines -> 3: the first two joined
    p2 = [p2[0] + [sp] + p2[1]] + p2[2:]
    place = {1: gl(3149), 4: p2, 13: gl(3152), 15: gl(3153), 17: gl(3154),
             19: gl(3155), 22: gl(3156), 28: gl(3157)}
    lines = [[] for _ in range(40)]
    for at, para in place.items():
        for k, ln in enumerate(para):
            assert not lines[at + k], at
            lines[at + k] = ln
    data = bytearray()
    for k, ln in enumerate(lines):
        data += bytes(ln) + (b"\x01" if k < 39 else b"\x00")
    out.append("ProphecyEn:")
    out.append("        .byte   " + ",".join(f"${b:02x}" for b in data))
    open(sys.argv[2], "w").write("\n".join(out) + "\n")


if __name__ == "__main__":
    main()
