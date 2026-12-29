"""Advance's bestiary for FF5 Ultimate (P6): which entry each monster counts in.

Advance's bestiary table (ROM 0x12EB94, 323 records of 8 bytes, read by its
list builder at 0x070390): u16 monster id, u16 ?, u16 flags (bit 15: a group,
index = bits 0-5 into 0x12F5CC: u32 pointer + u16 count of 4-byte records,
u16 monster id each), u16 ?. Advance's ids: 0-255 ordinary, 256-280 its new
ordinary monsters, 512 + k boss records. Ultimate's (SNES) ids: the same
below 256, 470 + n for its new ordinary monsters (tools/gba_monsters.py),
256 + k for the SNES bosses (k < $80), 384 + k - $80 for Advance's.

Writes (build/gba, GBA data, never committed):
  bestiary_u.inc   BestMonEntry: 512 words, the entry (1-323) of each
                   Ultimate monster id, 0 if none
                   BestMonAgain: monster id, entry: the monsters that are in
                   a second entry (Advance counts them in both), $FFFF ends
                   BestEntryMon: 323 words, the first monster of each entry
                   (its name, picture and stats in the detail screen)
                   BEST_ENTRIES = 323
                   BestTxt*: Advance's labels; BestElemPtrs, BestTypeTbl,
                   BestStatTbl: element, creature type and status names
                   (GBA texts 4511-4564, FF5U encoded, $00 at the end)

Usage: python3 -I gba_bestiary.py <gba> <outdir>
"""
import os
import struct
import sys

TABLE = 0x12EB94
GROUPS = 0x12F5CC
ENTRIES = 323


def snes_id(g):
    g &= 0x7FFF
    if g < 256:
        return g
    if 256 <= g < 281:
        return 470 + g - 256
    if 512 <= g < 512 + 0x80:
        return 256 + g - 512
    if 512 + 0x80 <= g < 512 + 0xD6:
        return 384 + g - 512 - 0x80
    return None


def entries(rom):
    out = []
    for e in range(ENTRIES):
        mid, _a, fl, _b = struct.unpack_from("<HHHH", rom, TABLE + 8 * e)
        ids = [mid]
        if fl & 0x8000:
            p, cnt = struct.unpack_from("<IH", rom, GROUPS + 8 * (fl & 0x3F))
            ids = [struct.unpack_from("<H", rom, p - 0x08000000 + 4 * k)[0] for k in range(cnt)]
        out.append([s for s in (snes_id(i) for i in ids) if s is not None])
    return out


# labels, element / type / status names (GBA texts), FF5U encoded with $00
LABELS = [("BestTxtTitle", 4511), ("BestTxtSlain", 4512), ("BestTxtPct", 4513),
          ("BestTxtUnknown", 4514), ("BestTxtNumSlain", 4515), ("BestTxtHP", 4516),
          ("BestTxtMP", 4517), ("BestTxtStr", 4518), ("BestTxtDef", 4519),
          ("BestTxtEva", 4520), ("BestTxtMag", 4521), ("BestTxtMDef", 4522),
          ("BestTxtGil", 4523), ("BestTxtExp", 4524), ("BestTxtSteal", 4525),
          ("BestTxtDrops", 4526), ("BestTxtElem", 4527), ("BestTxtImmune", 4528),
          ("BestTxtWeak", 4529), ("BestTxtAbsorb", 4530), ("BestTxtType", 4539),
          ("BestTxtImmunity", 4540), ("BestTxtNothing", 4564)]
ELEMENTS = [4531, 4532, 4533, 4534, 4535, 4536, 4537, 4538]      # bits 0-7
# creature type bits (MonsterProp + $18): undead $01, magic beast $04,
# aevis $08, dragon $10, desert $40, humanoid $80 (toad $02 and heavy $20
# are not shown, as Advance)
TYPES = [(0x01, 4541), (0x04, 4542), (0x08, 4543), (0x10, 4544), (0x40, 4545), (0x80, 4546)]
# status immunity (MonsterProp + $12/$13/$14 = byte 0/1/2), Advance's order
STATUSES = [(0, 0x04, 4547), (0, 0x01, 4548), (1, 0x04, 4549), (1, 0x80, 4550),
            (0, 0x10, 4551), (0, 0x20, 4552), (0, 0x40, 4553), (0, 0x80, 4554),
            (1, 0x08, 4555), (1, 0x10, 4556), (1, 0x40, 4557), (1, 0x20, 4558),
            (2, 0x04, 4559), (2, 0x10, 4560)]


def gba_texts(rom):
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import gba_text
    import ff5u_charmap
    ptrs = gba_text.strings(rom)
    gc = ff5u_charmap.glyph_codes(rom)
    cc = ff5u_charmap.char_codes(rom)

    def enc(idx):
        out = bytearray()
        for c in gba_text.codes(rom, ptrs[idx]):
            if c < 0x8D:
                out.append(gc[c])
        return bytes(out).rstrip(b"\xff").lstrip(b"\xff") + b"\x00"
    return enc, cc


def byteline(b):
    return "        .byte   " + ",".join(f"${x:02x}" for x in b)


def main():
    rom = open(sys.argv[1], "rb").read()
    outdir = sys.argv[2]
    ent = entries(rom)
    mon = [0] * 512
    again = []
    for e, ids in enumerate(ent):
        for s in ids:
            if mon[s] == 0:
                mon[s] = e + 1
            elif mon[s] != e + 1:
                again.append((s, e + 1))
    lines = ["; Advance's bestiary (tools/gba_bestiary.py; GBA data, not committed)",
             f"BEST_ENTRIES = {ENTRIES}", "BestMonEntry:"]
    for k in range(0, 512, 16):
        lines.append("        .word   " + ",".join(f"${v:04x}" for v in mon[k:k + 16]))
    lines.append("BestMonAgain:")
    for s, e in again:
        lines.append(f"        .word   ${s:04x},${e:04x}")
    lines.append("        .word   $ffff")
    lines.append("BestEntryMon:")
    first = [ids[0] if ids else 0xFFFF for ids in ent]
    for k in range(0, ENTRIES, 16):
        lines.append("        .word   " + ",".join(f"${v:04x}" for v in first[k:k + 16]))
    enc, cc = gba_texts(rom)
    for lab, idx in LABELS:
        lines.append(lab + ":")
        lines.append(byteline(enc(idx)))
    lines.append("BestTxtLV:")
    lines.append(byteline(bytes([cc["L"], cc["V"], 0])))
    lines.append("BestElemPtrs:")
    lines.append("        .addr   " + ",".join(f"BestElem{i}" for i in range(8)))
    for i, idx in enumerate(ELEMENTS):
        lines.append(f"BestElem{i}:")
        lines.append(byteline(enc(idx)))
    lines.append("; creature types: bit mask, then the name")
    lines.append("BestTypeTbl:")
    for i, (m, idx) in enumerate(TYPES):
        lines.append(f"        .byte   ${m:02x}")
        lines.append(f"        .addr   BestType{i}")
    lines.append("        .byte   0")
    for i, (m, idx) in enumerate(TYPES):
        lines.append(f"BestType{i}:")
        lines.append(byteline(enc(idx)))
    lines.append("; status immunities: byte (0-2), bit mask, then the name")
    lines.append("BestStatTbl:")
    for i, (b, m, idx) in enumerate(STATUSES):
        lines.append(f"        .byte   {b}, ${m:02x}")
        lines.append(f"        .addr   BestStat{i}")
    lines.append("        .byte   $ff")
    for i, (b, m, idx) in enumerate(STATUSES):
        lines.append(f"BestStat{i}:")
        lines.append(byteline(enc(idx)))
    open(os.path.join(outdir, "bestiary_u.inc"), "w").write("\n".join(lines) + "\n")
    missing = sum(1 for ids in ent if not ids)
    print(f"gba_bestiary: {ENTRIES} entries, {sum(1 for v in mon if v)} monsters, {missing} without one")


if __name__ == "__main__":
    main()
