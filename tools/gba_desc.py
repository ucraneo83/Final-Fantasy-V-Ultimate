"""English item, job and ability descriptions from the FF5 Advance script.

Writes desc_en.asm (build/gba, never committed: GBA text) with
ItemDescEnPtrs (256, by item id: Advance describes every item, the Japanese
game only some, through an index of its own), JobDescEnPtrs (26: the 22
SNES jobs, then Advance's four) and AbilityDescEnPtrs (129: commands 0-77,
passive abilities 78-116, Advance's commands $57-$62 117-128), 16-bit addresses in the bank of the include.
Text in the FF5 Ultimate encoding, lines separated by $01, ending with $00,
word-wrapped to WRAP characters (the menu's description lines; the GBA line
breaks are dropped).

GBA indices: items 5264 + id; jobs 3571-3590, Mime 3595, Freelancer 3596;
commands 3032 + id; passive abilities 2404 + id.

Usage: python3 -I gba_desc.py <gba> <out.asm>
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gba_text      # noqa: E402
import ff5u_charmap  # noqa: E402

WRAP = 27

LISTS = (
    # $79-$7C: Advance's items $100-$103 (P4, as gba_names.py)
    ("ItemDescEn", 256, lambda i: 5264 + (0x100 + i - 0x79 if 0x79 <= i <= 0x7C else i)),
    # jobs 22-25: Advance's Necromancer, Oracle, Cannoneer, Gladiator (P3a)
    ("JobDescEn", 26, lambda i: 3571 + i if i < 20 else
     {20: 3595, 21: 3596, 22: 3591, 23: 3592, 24: 3593, 25: 3594}[i]),
    # slots 111-116: passives $A1-$A6; 117-128: commands $57-$62 (3032 + id - 9)
    ("AbilityDescEn", 129, lambda i: 3032 + i if i < 78 else
     2404 + i - 78 if i < 117 else 3032 + (i - 117 + 0x57) - 9),
)


def wrap(text, width):
    lines, cur = [], ""
    for w in text.split():
        if not cur:
            cur = w
        elif len(cur) + 1 + len(w) <= width:
            cur += " " + w
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


def main():
    g = open(sys.argv[1], "rb").read()
    dec = gba_text.load_table(g)
    ptrs = gba_text.strings(g)
    cc = ff5u_charmap.char_codes(g)
    out = ["; English descriptions (tools/gba_desc.py; GBA text, not committed)"]
    for label, n, fn in LISTS:
        out.append(f"{label}Ptrs:")
        out += [f"        .addr   {label}_{i}" for i in range(n)]
        for i in range(n):
            s = gba_text.decode(g, ptrs[fn(i)], dec)
            s = re.sub(r"\{[0-9A-F]{3}\}", " ", s)
            data = bytearray()
            for k, ln in enumerate(wrap(s, WRAP)):
                if k:
                    data.append(0x01)
                data += bytes(cc.get(ch, 0xFF) for ch in ln)
            data.append(0x00)
            out.append(f"{label}_{i}:")
            out.append("        .byte   " + ",".join(f"${b:02x}" for b in data))
    open(sys.argv[2], "w").write("\n".join(out) + "\n")


if __name__ == "__main__":
    main()
