#!/usr/bin/env python3
"""Advance's texts draw arrows of the control pad with two codes of their own
($CB down, $CC left): the Ultimate ROM's texts must name those keys there.

  python3 test/text_signs.py [ultimate.sfc [ff5a.gba]]

Until build 46 they said "B" and "X" (Cid on diving, the tip on the rows).
"""
import os, re, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools"))
import ff5u_charmap, gba_text

KEYS = {0xCB: "Down", 0xCC: "Left"}
TABLE = "DlgEnPtrs"


def main():
    rom = sys.argv[1] if len(sys.argv) > 1 else "rom/ff5-ult.sfc"
    data = open(rom, "rb").read()
    g = open(sys.argv[2] if len(sys.argv) > 2 else "vanilla_gba/ff5a.gba", "rb").read()
    code = ff5u_charmap.char_codes(g)
    for line in open(os.path.splitext(rom)[0] + ".dbg"):
        m = re.match(r'sym\t.*name="%s",.*val=0x([0-9A-F]+)' % TABLE, line)
        if m:
            table = int(m[1], 16) - 0xC00000
            break
    else:
        sys.exit(f"no {TABLE} in the .dbg")
    ptrs, bad, seen = gba_text.strings(g), [], 0
    for line in open("assets/dlg_map.txt"):
        if line.startswith("#"):
            continue
        n, j = (int(v) for v in line.split()[:2])
        for c, word in KEYS.items():
            if c not in gba_text.codes(g, ptrs[j]):
                continue
            seen += 1
            a = int.from_bytes(data[table + 3 * n:table + 3 * n + 3], "little") - 0xC00000
            text = data[a:data.index(0, a)]
            if bytes(code[ch] for ch in word) not in text:
                bad.append(f"text {n}: no \"{word}\"")
    print("\n".join(bad) or f"signs: {seen} texts name the right key")
    return bool(bad) or not seen


if __name__ == "__main__":
    sys.exit(main())
