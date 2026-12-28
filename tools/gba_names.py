"""English name tables for FF5 Ultimate, from the FF5 Advance script.

The output is copyrighted text, made at build into build/gba from the user's
ROMs and never committed.

1. <table>_ult.dat for each Japanese fixed-length name table, same size and
   layout: an entry that starts with an icon ({sword}, {dagger}, ...) or
   {pad} keeps that byte; the GBA name follows in the FF5 Ultimate encoding,
   padded with $FF. A GBA name longer than the field is shortened (spaces
   dropped, then vowels and letters taken from the longest word) until
   proportional text shows the full names.
2. names_en.asm: full GBA names (no icon, $00 at the end) for the item and
   spell lists and the other lists (16-bit pointer tables ItemNameEnPtrs,
   MagicNameEnPtrs, AttackNameEnPtrs, ...), for dialogue ({item}, {spell})
   and battle text; and VwfLongTbl: every shortened name with
   its full name, sorted by the proportional renderer's run hash
   (src/ex/vwf_menu.asm: h = length, then h = h * 33 + code, 16 bits), so the
   menus show the full name wherever it fits the field.

GBA script indices (tools/gba_text.py dump): items 3311 + id, spells
4579 + id, attacks 4666 + id (0-151; Advance reused the unused slots
152-168 for new attacks), monsters 4859 + id, monster attacks 2482 + id,
status 5787 + id, battle commands 2936 + id, passive abilities 2443 + id,
Beastmaster animals 5609 + id, shops 5601 + id; jobs 3597-3616 then Mime
3621 and Freelancer 3622 (Advance put its four new jobs between them);
characters Bartz 2934, Lenna 2930, Galuf 2931, Faris 2932, Krile 2933.

Usage: python3 -I gba_names.py <gba> <src/text dir> <out dir>
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gba_text      # noqa: E402
import ff5u_charmap  # noqa: E402

TABLES = {
    # name: (gba index for entry i, or a function)
    # $79-$7C (unused SNES weapon slots): Advance's items $100-$103
    # (Buckshot, Blastshot, Blitzshot, Medal of Smiting), P4
    "item_name": lambda i: 3311 + (0x100 + i - 0x79 if 0x79 <= i <= 0x7C else i),
    "magic_name": lambda i: 4579 + i,
    "attack_name": lambda i: 4666 + i if i < 152 else ATTACK_OLD.get(i),
    "monster_name": lambda i: 4859 + i,
    "monster_special_name": lambda i: 2482 + i,
    "status_name": lambda i: 5787 + i,
    # commands $57-$62 (Advance's new jobs) are at 2936 + id - 4
    "battle_cmd_name": lambda i: 2936 + i if i < 0x57 else 2936 + i - 4,
    "passive_ability_name": lambda i: 2443 + i,
    # $61-$6A: Advance's Predict outcomes (its names $9D-$A6, P4)
    "special_ability_name": lambda i: 5609 + (0x9D + i - 0x61 if 0x61 <= i <= 0x6A else i),
    "job_name": lambda i: 3597 + i if i < 20 else {20: 3621, 21: 3622}[i],
    "char_name": lambda i: [2934, 2930, 2931, 2932, 2933][i],
    # the shop title window has 5 cells: short forms of the last four
    "shop_name": lambda i: (5601, 5602, 5603, 5604, "Access.", "Ninja", "Chemist", "Echigo")[i],
}
# The icons of Advance's items: their entries in the Japanese ROM are unused
# and all carry the sword. By kind (byte 2 of the item's data, byte 0 for the
# slot), as the original's items of that kind; none ($ff) for the ammunition
# and the medal, like the potions.
ITEM_ICON = {
    0x6F: 0xE7, 0x70: 0xE7,                 # dagger: Gladius, Kagenui
    0x71: 0xE3, 0x72: 0xE3,                 # sword: Ultima Weapon, Apocalypse
    0x73: 0xE8, 0x74: 0xE9, 0x75: 0xEA,     # spear, axe, katana
    0x76: 0xEB, 0x77: 0xEC, 0x78: 0xED,     # rod, staff, bow
    0x79: 0xFF, 0x7A: 0xFF, 0x7B: 0xFF, 0x7C: 0xFF,
    0xD1: 0xF2, 0xD2: 0xF2, 0xD3: 0xF1,     # helm: Royal Crown, Grand Helm; shield
    0xD4: 0xF3, 0xD5: 0xF3, 0xD6: 0xF3,     # armor
    0xD7: 0xF4, 0xD8: 0xF4, 0xD9: 0xF4, 0xDA: 0xF4,     # accessories
}
# attack names 152-168 (unused or reused in the Japanese ROM); Advance put
# new attacks there, so these keep an English name of their own or repeat
# the entry they duplicate
ATTACK_OLD = {152: "End", 153: "Skill", 154: "Howl", 155: "Circle",
              # 156-168: attacks $F3-$FF, empty in the SNES (its names here
              # repeat other attacks): Advance's Dark Arts and Predict ranks
              **{i: 4666 + i for i in range(156, 169)}}


# names wider than an item list's 64 pixels in the menu font -> a form
# that fits (the 8-letter short name stays the last resort)
MIDDLE = {"Sorceror's Mantle": "Sorcer. Mantle", "Assassin's Dagger": "Assassin Dagger",
          "Dragon's Whisker": "Dragon Whisker", "Sasuke's Katana": "Sasuke Katana",
          "Medal of Smiting": "Smiting Medal",
          # one pixel wider than the battle commands' 5 cells
          "Spellblade": "Spellbld."}


# short forms of 5 letters that would be another name's too ("Blzzr" was both
# Blizzard and Blizzara: the lists showed the last one for both)
SHORT = {("Blizzara", 5): "Blzra", ("Thundara", 5): "Thnda", ("Poisona", 5): "Psona"}


class Pairs(dict):
    """short -> full names: a short form belongs to one name"""
    def __setitem__(self, short, full):
        if self.get(short, full) != full:
            raise SystemExit(f"gba_names: one short form for two names: "
                             f"{bytes(short).hex()} (add it to SHORT)")
        super().__setitem__(short, full)


def shorten(s, n):
    if len(s) <= n:
        return s
    if (s, n) in SHORT:
        return SHORT[s, n]
    words = s.split(" ")
    if len("".join(words)) <= n:
        return "".join(words) if len(words) < 3 else "".join(words)
    words = list(words)
    while len("".join(words)) > n:
        k = max(range(len(words)), key=lambda j: len(words[j]))
        w = words[k]
        if len(w) <= 2:
            break
        m = None
        for j in range(len(w) - 1, 0, -1):
            if w[j] in "aeiou":
                m = j
                break
        if m is None:
            m = len(w) - 1
        words[k] = w[:m] + w[m + 1:]
    return "".join(words)[:n]


def main():
    g = open(sys.argv[1], "rb").read()
    src, out = sys.argv[2], sys.argv[3]
    dec = gba_text.load_table(g)
    ptrs = gba_text.strings(g)
    cc = ff5u_charmap.char_codes(g)

    def gba_str(idx):
        if isinstance(idx, str):
            return idx
        return gba_text.decode(g, ptrs[idx], dec).strip()

    def enc(s):
        return bytes(cc.get(ch, 0xFF) for ch in s)

    full = {}
    pairs = Pairs()
    job_pairs = {}
    for name, fn in TABLES.items():
        js = json.load(open(os.path.join(src, f"{name}_jp.json"), encoding="utf8"))
        size = js["item_size"]
        jpdat = open(os.path.join(src, f"{name}_jp.dat"), "rb").read()
        data = bytearray()
        names = []
        for i, jp in enumerate(js["text"]):
            entry = jpdat[i * size:(i + 1) * size]
            idx = fn(i)
            en = gba_str(idx) if idx is not None else ""
            en = re.sub(r"\{[0-9A-F]{3}\}", "", en)
            names.append(en)
            icon = jp.startswith("{") and len(entry) and (entry[0] >= 0xE3 or entry[0] == 0xFF)
            if name == "attack_name" and 156 <= i <= 168:
                icon = False        # Advance's Dark Arts and Predict ranks
            head = entry[:1] if icon else b""
            if name == "item_name" and i in ITEM_ICON:
                head = bytes([ITEM_ICON[i]])
            room = size - len(head)
            short = shorten(en, room)
            body = enc(short)
            pad = b"\x00" if name == "shop_name" else b"\xff"  # (ends the text)
            data += head + body + pad * (room - len(body))
            if short != en and short:
                pairs[body] = enc(en)
                if name == "job_name":
                    job_pairs[body] = enc(en)
        assert len(data) == len(jpdat), name
        open(os.path.join(out, f"{name}_ult.dat"), "wb").write(data)
        # Advance's new commands ($60-$62) and passives ($A1-$A6) (P3a): the
        # 99 command and 39 passive names in the fixed layout, for bank D1's
        # free space (*_ult_ex.dat); their full names follow in the lists
        # Advance's new monsters (P4): names 384-404, ids up to 511
        extra = {"battle_cmd_name": range(len(js["text"]), 0x63),
                 "passive_ability_name": range(len(js["text"]), 0x27),
                 "monster_name": range(len(js["text"]), 512)}.get(name, ())
        if extra:
            for i in extra:
                en = gba_str(fn(i)) if name != "monster_name" or i <= 404 else ""
                short = shorten(en, size)
                body = enc(short)
                data += body + b"\xff" * (size - len(body))
                if short != en:
                    pairs[body] = enc(en)
                names.append(en)
            open(os.path.join(out, f"{name}_ult_ex.dat"), "wb").write(data)
        if name == "special_ability_name":
            # Advance's records 105-179 (P4): its name table is shifted
            # against the records there: Combine shots ($6B-$9A) and Oath's
            # demons ($9B-$9E) by 2; Predict's outcomes ($61-$6A) are names
            # $9D-$A6, Condemn's effects ($A0-$A7) names $AA-$B1 and
            # Predict's ranks ($B0-$B2) attack names 166-168
            def special_new(r):
                if 0x61 <= r <= 0x6A:
                    return 5609 + r - 0x61 + 0x9D
                if 0x6B <= r <= 0x9E:
                    return 5609 + r - 2
                if 0xA0 <= r <= 0xA7:
                    return 5609 + r + 0x0A
                if 0xB0 <= r <= 0xB2:
                    return 4666 + 166 + r - 0xB0
                return None
            for r in range(len(names), 180):
                k = special_new(r)
                en = re.sub(r"\{[0-9A-F]{3}\}", "", gba_str(k)) if k else ""
                names.append(en)
        if name == "job_name":
            # Advance's four jobs as Ultimate jobs 22-25 (P3a): 26 names of
            # 8 bytes in JobName26, full names appended
            for idx in (3617, 3618, 3619, 3620):
                en = gba_str(idx)
                short = shorten(en, size)
                body = enc(short)
                data += body + b"\xff" * (size - len(body))
                if short != en:
                    pairs[body] = enc(en)
                    job_pairs[body] = enc(en)
                names.append(en)
            job26 = bytes(data)
        full[name] = names

    lines = ["; full English names (tools/gba_names.py; GBA text, not committed)"]
    for name, label in (("item_name", "ItemNameEn"), ("magic_name", "MagicNameEn"),
                        ("attack_name", "AttackNameEn"), ("job_name", "JobNameEn"),
                        ("battle_cmd_name", "BattleCmdNameEn"),
                        ("passive_ability_name", "PassiveNameEn"),
                        ("special_ability_name", "SpecialNameEn"),
                        ("monster_special_name", "MonsterSpecialNameEn"),
                        ("monster_name", "MonsterNameEn"),
                        ("status_name", "StatusNameEn")):
        lines.append(f"{label}Ptrs:")
        lines += [f"        .addr   {label}_{i}" for i in range(len(full[name]))]
        for i, s in enumerate(full[name]):
            body = ",".join(f"${b:02x}" for b in enc(s) + b"\x00")
            lines.append(f"{label}_{i}:")
            lines.append(f"        .byte   {body}")
    # Condemn's list (battle school 10, IDs $A0-$A7): names of 9 bytes as
    # the attack names, drawn instead of them for that school (P4)
    # the battle's BG2 label tiles (btlgfx _ceff95: 48 codes of the 8x8 font
    # copied to BG2 at battle start): "Defend" and "Row" (the pop-ups beside the
    # commands; their tiles are drawn by gba_small_font.py), icons,
    # digits, "/", "Uses" and "MP" (the spell list's MP box; drawn there too). The three tiles
    # after the digits were the small "MP" over the box's numbers: blank, as
    # the party window's "HP" (it touched the taller digits)
    lc = bytes(ff5u_charmap.LABEL_CODES)
    lab = (lc[0:4] + b"\0" * 4 + lc[4:7] + b"\xff" + b"\0" * 4 +
           bytes(range(1, 9)) + b"\xff" + bytes(range(0x53, 0x5D)) + b"\xff" * 3 +
           enc("/") + lc[7:13] + b"\x51\x52\x00")
    assert len(lab) == 48, len(lab)
    # names in saves of the SNES game (the 2005 English patch's letters: A-Z
    # $60-$79, a-z $7A-$93) -> FF5U codes, for old saves loaded (0: keep)
    old = bytearray(256)
    for k in range(26):
        old[0x60 + k] = cc[chr(0x41 + k)]
        old[0x7A + k] = cc[chr(0x61 + k)]
    lines.append("OldNameU:")
    for k in range(0, 256, 16):
        lines.append("        .byte   " + ",".join(f"${b:02x}" for b in old[k:k + 16]))
    # key item names (the menu's Rare list, 32 slots of 8 like the Japanese
    # KeyItemName): slot n is GBA text 5550 + n (Galuf's Bangle = 8 ...
    # Splinter = 31); full names through VwfLongTbl where they fit
    lines.append("KeyItemNameU:")
    for n in range(32):
        en = gba_str(5550 + n)
        short = shorten(en, 8) if en else ""
        body = enc(short)
        if en and short != en:
            pairs[body] = enc(en)
        lines.append("        .byte   " + ",".join(f"${b:02x}" for b in body + b"\xff" * (8 - len(body))))
    # the battle Item window's labels over the weapons in hand (btlgfx
    # _d83016::_4: the Japanese "migite", 11 blanks, "hidarite"): Advance's
    # "Right Hand" and "Left Hand" (texts 4336, 4337), the second in its column.
    # A run joins two words in 9 cells: a longer label goes as its short form,
    # drawn in full through VwfLongTbl
    hands = []
    for t in (4336, 4337):
        en = gba_str(t)
        body = enc(shorten(en, 9))
        if len(en) > 9:
            pairs[body] = enc(en)
        hands.append(body)
    hands = hands[0] + bytes([0x05, 14 - len(hands[0])]) + hands[1]
    open(os.path.join(out, "btl_hands_u.inc"), "w").write(
        f"BTL_HANDS_LEN = {len(hands)}\n        .byte   " + ",".join(f"${b:02x}" for b in hands) + "\n")
    lines.append("BtlLabelTiles:")
    lines.append("        .byte   " + ",".join(f"${b:02x}" for b in lab))
    lines.append("CondemnName9:")
    for i in range(8):
        en = gba_str(5609 + 0xAA + i)
        short = shorten(en, 9)
        body = enc(short)
        if short != en:
            pairs[body] = enc(en)
        lines.append("        .byte   " + ",".join(f"${b:02x}" for b in body + b"\xff" * (9 - len(body))))
    lines.append("JobName26:")
    for i in range(26):
        lines.append("        .byte   " + ",".join(f"${b:02x}" for b in job26[8 * i:8 * i + 8]))
    # map titles: SNES title index i (map property byte 2) -> GBA 5811 + i;
    # 164-197 are Advance's new areas (maps 512-546, P5.2). One line of 192
    # pixels: the longest ("Sealed Temple - Underground Passage", 199) lose
    # the spaces around the dash
    lines.append("MapTitleEnPtrs:")
    lines += [f"        .addr   MapTitleEn_{i}" for i in range(198)]
    for i in range(198):
        t = gba_text.decode(g, ptrs[5811 + i], dec)
        t = re.sub(r"\{08E\}", "", t)
        t = re.sub(r"\{[0-9A-F]{3}\}", "", t).strip()
        if len(t) > 34:
            t = t.replace(" - ", "-")
        lines.append(f"MapTitleEn_{i}:")
        lines.append("        .byte   " + ",".join(f"${b:02x}" for b in enc(t) + b"\x00"))

    # shortened -> full names for the proportional menus
    def run_hash(b):
        h = len(b)
        for c in b:
            h = (h * 33 + c) & 0xFFFF
        return h
    # fields shorter than the table cut the short name (the main menu draws
    # job names in 7 cells of an 8-character table): their prefixes too
    # only where seen (job names), and never a prefix that is a name itself
    real = {enc(n) for names in full.values() for n in names}
    for short, long_ in list(job_pairs.items()):
        cut = short[:-1]
        if len(cut) >= 3 and cut not in pairs and cut not in real:
            pairs[cut] = long_
    # a middle form for the names a little too wide for the 8 cells of the
    # item lists (64 pixels), tried after the full name and before the
    # 8-letter one: a second entry of the same short name
    clash = [k for k in pairs if k in real]
    assert not clash, f"a short form is another name: {[c.hex() for c in clash]}"
    items = []
    MIDDLE_ENC = {enc(k): enc(v) for k, v in MIDDLE.items()}
    for short, long_ in pairs.items():
        items.append((short, long_))
        mid = MIDDLE_ENC.get(long_)
        if mid:
            items.append((short, mid))
    items.sort(key=lambda kv: run_hash(kv[0]))
    fulls = {}
    for _, long_ in items:
        fulls.setdefault(long_, len(fulls))
    lines.append("VwfLongCount:")
    lines.append(f"        .word   {len(items)}")
    lines.append("VwfLongTbl:")
    for k, (short, long_) in enumerate(items):
        lines.append(f"        .word   ${run_hash(short):04x}")
        lines.append(f"        .addr   VwfLongS_{k}, VwfLongF_{fulls[long_]}")
    for k, (short, long_) in enumerate(items):
        lines.append(f"VwfLongS_{k}:")
        lines.append("        .byte   " + ",".join(f"${b:02x}" for b in short + b"\x00"))
    for long_, k in fulls.items():
        lines.append(f"VwfLongF_{k}:")
        lines.append("        .byte   " + ",".join(f"${b:02x}" for b in long_ + b"\x00"))
    open(os.path.join(out, "names_en.asm"), "w").write("\n".join(lines) + "\n")

    # name entry grid (menu _c0f414): 10 rows of 10, each row as 5 + 5
    rows = ["ABCDE", "abcde", "FGHIJ", "fghij", "KLMNO", "klmno", "PQRST", "pqrst",
            "UVWXY", "uvwxy", "Z-'.!", "z&?,/", "01234", "56789",
            "     ", "     ", "     ", "     ", "     ", "     "]
    grid = ["; name entry letters (tools/gba_names.py)"]
    for r in rows:
        grid.append("        .byte   " + ",".join(f"${cc[ch]:02x}" for ch in r))
    # the FF5U code of "v" for the menus' job level label ("Lv", _c0ea74)
    grid.append(f"MenuCharV = ${cc['v']:02x}")
    # "Sell" (the shop, _c0f514)
    grid += [f"MenuTxtSell{k} = ${cc[ch]:02x}" for k, ch in enumerate("Sell")]
    # "Any" (_c0f7a8: a character who can equip anything)
    grid.append(f"MenuCharN = ${cc['n']:02x}")
    grid.append(f"MenuCharY = ${cc['y']:02x}")
    open(os.path.join(out, "name_grid.inc"), "w").write("\n".join(grid) + "\n")
    # the ending's character scene label (btlgfx _d0dbd4, 9 cells): "Learned:"
    lab = [cc[ch] for ch in "Learned:"] + [0xff]
    open(os.path.join(out, "credits_label.inc"), "w").write(
        "; the ending's \"Learned:\" label (tools/gba_names.py)\n        .byte   "
        + ",".join(f"${b:02x}" for b in lab) + "\n")
    # Mr. Clio's page (btlgfx _c1e999): Advance's labels in 16 cells, ":" and the
    # number ($11 battles, $12 monsters, $14 experience, $10 treasures, $13 saves)
    rows = []
    for k, (n, num) in enumerate(((4566, 0x11), (4567, 0x12), (4568, 0x14), (4569, 0x10), (4570, 0x13))):
        s = gba_str(n).replace("Experience", "EXP")     # ("Average Experience": 18)
        assert len(s) <= 16, s
        row = [cc[ch] for ch in s] + ([0x05, 16 - len(s)] if len(s) < 16 else []) + [0xcf, num]
        rows.append(row + ([0xcd] if num == 0x10 else []) + [0x01 if k < 4 else 0x00])
    open(os.path.join(out, "psychic_stats.inc"), "w").write(
        "; the fortune teller's statistics (tools/gba_names.py)\n"
        + "".join("        .byte   " + ",".join(f"${b:02x}" for b in r) + "\n" for r in rows))
    # the Extra screen (load screen, ex/extra.asm): its labels, $00-ended
    def z(s):
        return ",".join(f"${b:02x}" for b in enc(s) + b"\x00")
    xl = ["; the Extra screen's labels (tools/gba_names.py)",
          f"ExtraTxtTitle:  .byte {z('Extra')}",
          f"ExtraTxtBest:   .byte {z(gba_str(4511))}",
          f"ExtraTxtMusic:  .byte {z('Music Player')}",
          f"ExtraTxtChoose: .byte {z('Choose a file')}",
          f"ExtraTxtFile:   .byte {z('File')}",
          f"ExtraTxtLv:     .byte {z('Lv')}",
          f"ExtraTxtEmpty:  .byte {z(gba_str(4400).capitalize())}"]
    open(os.path.join(out, "extra_u.inc"), "w").write("\n".join(xl) + "\n")
    # the codes the ending's character scenes add to a magic level ("White
    # L1", btlgfx/credits_vwf.asm)
    open(os.path.join(out, "credits_codes.inc"), "w").write(
        "; the ending's character scenes (tools/gba_names.py)\n"
        f"CreditsCharSp = ${cc[' ']:02x}\nCreditsCharL = ${cc['L']:02x}\n")


if __name__ == "__main__":
    main()
