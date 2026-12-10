#!/usr/bin/env python3
"""Config screen texts as Advance's (P6 GBA menu look, ex/config_u.asm).

Advance's Config shows the selected row's name in a window above the list
and its help (one or two lines) below it. Per Config cursor id (0-13): the
name and the help's two lines, from Advance's script (names found by their
English text, help by GBA text index), in FF5U menu codes. The Music Player
row's texts are Ultimate's own (Advance has no such Config row).

Writes build/gba/config_u.inc (Advance text: never commit).
Usage: python3 -I tools/gba_config_u.py <gba rom> <outdir>
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ff5u_charmap  # noqa: E402
import gba_text      # noqa: E402

# cursor id -> (name, help): a GBA text (its English, or its index), or
# "=..." for a text of our own
ROWS = {
    1: ("Battle Mode", 3122), 2: ("Battle Speed", 3125),
    3: ("Battle Message", 3127), 4: ("Command Settings", 3140),
    5: ("ATB Gauge", 3143), 6: ("Reequip", 3146),
    7: ("Cursor Position", 3132), 8: ("Auto-Dash", 3129),
    9: ("Bestiary", 3139),
    10: ("=Music Player", "=Listen to the music of the game."),
    11: ("Window Color", 3138), 12: ("Window Color", 3138),
    13: ("Window Color", 3138),
}
MORE_LESS = "Right: More    Left: Less"


def main():
    rom, outdir = sys.argv[1:3]
    g = open(rom, "rb").read()
    ptrs = gba_text.strings(g)
    dec = gba_text.load_table(g)
    cc = ff5u_charmap.char_codes(g)
    known = set()
    for k in range(len(ptrs)):
        try:
            known.add(gba_text.decode(g, ptrs[k], dec))
        except Exception:
            pass

    def text(x):
        if isinstance(x, int):
            return gba_text.decode(g, ptrs[x], dec)
        if x.startswith("="):
            return x[1:]
        if x not in known:
            raise SystemExit(f"gba_config_u: no GBA text {x!r}")
        return x

    body = []

    def label(lab, s):
        bad = [ch for ch in s if ch not in cc]
        if bad:
            raise SystemExit(f"gba_config_u: no menu glyph for {bad} in {s!r}")
        body.append(f"{lab}:")
        body.append("        .byte   " + ",".join(f"${c:02x}" for c in [cc[ch] for ch in s] + [0]))

    names, help_a, help_b = [], [], []
    for i in range(14):
        if i not in ROWS:
            names.append("CfgEmpty")
            help_a.append("CfgEmpty")
            help_b.append("CfgEmpty")
            continue
        n, h = ROWS[i]
        lines = text(h).split("{08E}")
        label(f"CfgName{i}", text(n))
        label(f"CfgHelpA{i}", lines[0].strip())
        names.append(f"CfgName{i}")
        help_a.append(f"CfgHelpA{i}")
        if len(lines) > 1:
            label(f"CfgHelpB{i}", " ".join(s.strip() for s in lines[1:]))
            help_b.append(f"CfgHelpB{i}")
        else:
            help_b.append("CfgEmpty")
    label("CfgEmpty", "")
    label("CfgTxtR", "R")
    label("CfgTxtG", "G")
    label("CfgTxtB", "B")
    label("CfgTxtMoreLess", MORE_LESS)
    out = ["; Config names and help (tools/gba_config_u.py; GBA text: never commit)",
           "CfgNamePtrs:"] + [f"        .addr   {x}" for x in names]
    out += ["CfgHelpAPtrs:"] + [f"        .addr   {x}" for x in help_a]
    out += ["CfgHelpBPtrs:"] + [f"        .addr   {x}" for x in help_b]
    open(os.path.join(outdir, "config_u.inc"), "w").write("\n".join(out + body) + "\n")


if __name__ == "__main__":
    main()
