"""English item, job and ability descriptions from the FF5 Advance script.

Writes desc_en.asm (build/gba, never committed: GBA text) with
ItemDescEnPtrs (256, by item id: Advance describes every item, the Japanese
game only some, through an index of its own), JobDescEnPtrs (26: the 22
SNES jobs, then Advance's four) and AbilityDescEnPtrs (129: commands 0-77,
passive abilities 78-116, Advance's commands $57-$62 117-128), 16-bit addresses in the bank of the include.
Text in the FF5 Ultimate encoding, each line ending with $00, the text with
one more; word-wrapped to the windows' width in pixels of the proportional
menu font (the GBA line breaks are dropped). A line with more letters than
the narrowest window has cells starts with $1d n (ex/vwf_menu.asm): its text
takes n cells, fewer than it has letters. A text
with more lines than its window has stops the build: cut after 27 letters,
44 of them lost their end until build 55.
ItemDescShopEnPtrs: the same items in the shop's narrower window.

GBA indices: items 5264 + id; jobs 3571-3590, Mime 3595, Freelancer 3596;
commands 3032 + id; passive abilities 2404 + id.

Usage: python3 -I gba_desc.py <gba> <menu_vwf_font.bin> <out.asm>
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gba_text      # noqa: E402
import ff5u_charmap  # noqa: E402

WIDTH = 28 * 8         # the description windows' cells, and the shop's
WIDTH_SHOP = 23 * 8
LINES_SHOP = 3

LISTS = (
    # $79-$7C: Advance's items $100-$103 (P4, as gba_names.py)
    ("ItemDescEn", 256, 2, lambda i: 5264 + (0x100 + i - 0x79 if 0x79 <= i <= 0x7C else i)),
    # jobs 22-25: Advance's Necromancer, Oracle, Cannoneer, Gladiator (P3a)
    ("JobDescEn", 26, 2, lambda i: 3571 + i if i < 20 else
     {20: 3595, 21: 3596, 22: 3591, 23: 3592, 24: 3593, 25: 3594}[i]),
    # slots 111-116: passives $A1-$A6; 117-128: commands $57-$62 (3032 + id - 9)
    ("AbilityDescEn", 129, 3, lambda i: 3032 + i if i < 78 else
     2404 + i - 78 if i < 117 else 3032 + (i - 117 + 0x57) - 9),
)


def main():
    g = open(sys.argv[1], "rb").read()
    font = open(sys.argv[2], "rb").read()       # 17 bytes a code: width, rows
    dec = gba_text.load_table(g)
    ptrs = gba_text.strings(g)
    cc = ff5u_charmap.char_codes(g)

    def width(s):
        return sum(font[cc.get(ch, 0xFF) * 17] for ch in s)

    def wrap(text, px):
        lines, cur = [], ""
        for w in text.split():
            new = f"{cur} {w}" if cur else w
            if cur and width(new) > px:
                lines.append(cur)
                cur = w
            else:
                cur = new
        return lines + [cur]

    def encode(name, lines, most):
        if len(lines) > most:
            raise SystemExit(f"gba_desc: {name} has {len(lines)} lines, its window {most}: {lines}")
        data = bytearray()
        for ln in lines:
            assert len(ln) <= 62, ln            # (the renderer's string: 64 codes)
            if len(ln) > WIDTH_SHOP // 8:
                data += bytes([0x1D, (width(ln) + 6) // 8])
            data += bytes(cc.get(ch, 0xFF) for ch in ln)
            data.append(0x00)
        data.append(0x00)
        return "        .byte   " + ",".join(f"${b:02x}" for b in data)

    out = ["; English descriptions (tools/gba_desc.py; GBA text, not committed)"]
    shop_ptrs, shop = ["ItemDescShopEnPtrs:"], []
    for label, n, most, fn in LISTS:
        out.append(f"{label}Ptrs:")
        out += [f"        .addr   {label}_{i}" for i in range(n)]
        for i in range(n):
            s = gba_text.decode(g, ptrs[fn(i)], dec)
            s = re.sub(r"\{[0-9A-F]{3}\}", " ", s)
            lines = wrap(s, WIDTH)
            out += [f"{label}_{i}:", encode(f"{label} {i}", lines, most)]
            if label == "ItemDescEn":
                if max(map(width, lines)) <= WIDTH_SHOP:
                    shop_ptrs.append(f"        .addr   {label}_{i}")
                else:
                    shop_ptrs.append(f"        .addr   ItemDescShop_{i}")
                    shop += [f"ItemDescShop_{i}:",
                             encode(f"shop item {i}", wrap(s, WIDTH_SHOP), LINES_SHOP)]
    open(sys.argv[3], "w").write("\n".join(out + shop_ptrs + shop) + "\n")


if __name__ == "__main__":
    main()
