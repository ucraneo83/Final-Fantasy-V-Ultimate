"""English menu labels (the 139 SNES MenuText strings) from the FF5 Advance script.

Writes an assembly include (build/gba, never committed: it holds GBA text)
with MenuTextEnPtrs (16-bit addresses) and the strings in the FF5 Ultimate
encoding, each ending with $00.

MENU maps each SNES label to its GBA wording:
  int          one GBA text entry
  [a, b, ...]  a SNES string holding several fields ("Battle Mode  Active  Wait"):
               each field (a run of characters between full-width spaces in
               the Japanese string) gets the next GBA entry, placed at the
               field's Japanese column with the column code $1E n
               (src/ex/vwf_menu.asm); an entry may be a literal str or None
  "text"       our own wording (no GBA equivalent)
  b"..."       raw bytes kept as they are (gauge graphics)
The GBA labels follow the SNES order (GBA = SNES + 4309 for most), split
where a SNES string has several fields.

Usage: python3 -I gba_menu_text.py <gba> <menu_text_jp.json> <out.asm>
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gba_text      # noqa: E402
import ff5u_charmap  # noqa: E402

MENU = {
    0: "",
    1: 4306, 2: [4307, 4308, 4309], 3: [4310, 4311], 4: [4312, 4313],
    5: 4314, 6: 4315, 7: 4316, 8: 4317, 9: 4318, 10: 4319, 11: 4320, 12: 4321,
    13: 4322, 14: [4323], 15: 4324, 16: 4325, 17: 4326, 18: 4327, 19: 4328,
    20: 4329, 21: 4330, 22: 4331, 23: 4332, 24: 4333, 25: 4334, 26: 4335,
    27: 4336, 28: 4337, 29: 4338, 30: 4339, 31: 4340, 32: 4341, 33: 4342,
    34: 4343, 35: 4344, 36: 4345, 37: 4346, 38: 4347, 39: 4348, 40: 4349,
    41: 4350, 42: 4351, 43: 4352, 44: [4353], 45: "", 46: "Achievements", 47: "", 48: ":",
    49: 4358, 50: 4359, 51: 4360, 52: 4361, 53: 4362, 54: 4363, 55: 4364,
    56: 4365, 57: 4366, 58: 4367, 59: 4368, 60: 4369, 61: 4370, 62: 4371,
    63: 4372, 64: 4373, 65: 4374,
    # the kinds of magic as Advance's Magic screen lists them (its battle
    # command names: White, Black, Time, Summon, Blue; 81 Spellblade). The
    # SNES writes "white" + "magic" and "magic" + "sword": the Ultimate
    # scripts draw one label (menu-main.asm, MagicKindsU)
    66: 2986, 67: 2992, 68: 2998, 69: 3004,
    70: 3013, 71: 4380, 72: [4381, 4382], 73: 4383, 74: 4384, 75: 4385,
    76: 4386, 77: 4387, 78: 4433, 79: "", 80: 4467, 81: 2980, 82: 4392,
    # 85 ("would you like to sell?") goes on 83's and 84's line: one text each
    83: ("join", 4393, 4395), 84: ("join", 4394, 4395), 85: "", 86: 4396, 87: 4397, 88: 4398, 89: 4399,
    90: 4400, 91: [(0, 4401), (11, "Extra")], 92: [4402, 4404, 4403], 93: 4405, 94: 4483, 95: 4484,
    96: [4408, 4409], 97: [4410, 4411, 4412, 4413, 4414, 4415],
    98: [(0, 4416), (11, 4417), (18, 4418)],
    99: [(0, 4485), (11, 4420), (18, 4421)], 100: [(0, 4431), (11, 4333), (18, 4575)],
    101: [4425, 4426], 102: [4427, 4428, 4429], 103: 4430, 104: [(0, 4486), (11, 4421), (18, 4420)],
    105: 4511, 106: 4435, 107: [4436, 4437], 108: 4438,
    109: 4439, 110: 4440, 111: 4441, 112: None, 113: 4443, 114: 4444,
    115: "A", 116: "B", 117: "X", 118: "Y", 119: "L", 120: "R", 121: 4451,
    122: [(0, 4452), (4, 4453), (8, 4454), (12, 4455), (17, 4456), (21, 4457)],
    # the save prompt as Advance's Save screen words it (its string 5583,
    # two lines); the SNES's three lines hold 8 cells each
    123: 4458, 124: 4459, 125: 4460, 126: 4461, 127: (5583, 0), 128: (5583, 1),
    129: "", 130: 4465, 131: 4466, 132: 4467, 133: 4468, 134: 4469,
    135: 4470, 136: ["Equip"],  # GBA "Can Equip:" is wider than the 4-tile field
    137: 4472, 138: 4473,
}



# labels after the japanese table's (ids 139-): Config's Music Player row (P6)
# 140 Unequip All (the Equip screen: the SNES writes "all" + "unequip"),
# 141 Abilities learned: (Status: the SNES writes "learned" + "ability")
# 142 Magic Defense (the SNES writes "magic" + "defense")
# 143 the same as 141 without its colon (it is drawn in a cell of its own, at
# the end of the label's length in letters: past the window at column 16)
EXTRA = ["Music Player", 4575, 4480, 4522, "Abilities learned"]

def fields(jp):
    """(column, text) of each run of characters in a Japanese label."""
    out, col, cur, start = [], 0, "", 0
    s = jp.replace("{0}", "")
    i = 0
    while i < len(s):
        if s[i] == "{":                     # escape like {0x0A}: one byte
            j = s.index("}", i)
            ch, i = s[i:j + 1], j + 1
        else:
            ch, i = s[i], i + 1
        if ch == "　":
            if cur:
                out.append((start, cur))
                cur = ""
            col += 1
            continue
        if not cur:
            start = col
        cur += ch
        col += 1
    if cur:
        out.append((start, cur))
    return out


def main():
    g = open(sys.argv[1], "rb").read()
    jp = json.load(open(sys.argv[2], encoding="utf8"))["text"]
    dec = gba_text.load_table(g)
    ptrs = gba_text.strings(g)
    gc = ff5u_charmap.glyph_codes(g)
    cc = ff5u_charmap.char_codes(g)

    def gba(idx):
        out = bytearray()
        for c in gba_text.codes(g, ptrs[idx]):
            if c < 0x8D:
                out.append(gc[c])
        return bytes(out).rstrip(b"\xff")

    def gba_line(idx, n):
        """line n of a GBA entry of several lines (code $8E between them)"""
        out, k = bytearray(), 0
        for c in gba_text.codes(g, ptrs[idx]):
            if c == 0x8E:
                k += 1
            elif c < 0x8D and k == n:
                out.append(gc[c])
        return bytes(out).rstrip(b"\xff")

    def lit(s):
        return bytes(cc[ch] for ch in s)

    def part(p):
        if isinstance(p, tuple) and p[0] == "join":
            return lit(" ").join(gba(i).strip(b"\xff") for i in p[1:])
        if isinstance(p, tuple):
            return gba_line(*p)
        return b"" if p is None else gba(p) if isinstance(p, int) else lit(p)

    def field(text, jp_text):
        """the text with its Japanese field's cell count before it ($1D n,
        vwf_menu.asm): the label clears that field and no more"""
        n = len(re.sub(r"\{[^}]*\}", "x", jp_text))
        return bytes([0x1D, n]) + text if text and n else text

    lines = ["; English menu labels (tools/gba_menu_text.py; GBA text, not committed)",
             "MenuTextEnPtrs:"]
    lines += [f"        .addr   MenuTextEn_{i}" for i in range(len(jp) + len(EXTRA))]
    for i, s in enumerate(jp):
        spec = MENU[i]
        if spec is None:                    # keep the japanese bytes (graphics)
            data = bytes(int(x, 16) for x in __import__("re").findall(r"\{0x([0-9A-F]{2})\}", s))
        elif isinstance(spec, list):
            data = bytearray()
            fl = fields(s)
            for k, p in enumerate(spec):
                if isinstance(p, tuple):
                    col, p = p
                else:
                    col = fl[k][0] if k < len(fl) else 0
                if k or col:
                    data += bytes([0x1E, col])  # column code (vwf_menu.asm)
                data += field(part(p), fl[k][1] if k < len(fl) else "")
            data = bytes(data)
        else:
            fl = fields(s)
            data = field(part(spec), fl[0][1] if fl else "")
        lines.append(f"MenuTextEn_{i}:")
        body = ",".join(f"${b:02x}" for b in data + b"\x00")
        lines.append(f"        .byte   {body}")
    for i, s in enumerate(EXTRA):       # Ultimate's own labels, after them
        lines.append(f"MenuTextEn_{len(jp) + i}:")
        lines.append("        .byte   " + ",".join(f"${b:02x}" for b in part(s) + b"\x00"))
    open(sys.argv[3], "w").write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
