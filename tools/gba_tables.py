"""FF5 Advance changes to the SNES data tables (P2).

  gba_tables.py report <rom.sfc> <rom.map> <gba>               list the changes
  gba_tables.py apply  <rom.sfc> <rom.map> <gba> <report.txt>  patch a built ROM

Each table of FF5 Advance is read from the user's GBA ROM, converted back to
the SNES record layout and compared with the linked ROM, record by record;
`apply` writes the changed records in place (after linking, before the
checksum is fixed) and lists them in the report. Nothing ripped is committed:
only the table locations and layouts below.

GBA layouts found by matching the SNES tables (tools/gba_locate.py and the
field match matrices in docs/gba_map.md):
- item records start with their second half: weapon and armor 12 bytes,
  usable items, attacks, battle commands and special abilities 8 bytes; the
  SNES bit 7 of byte 4 (attack type) is bit 2 of byte 0 in Advance;
- monsters: 36-byte records (SNES 32; the AI index is 16-bit); monster ids
  0-255 as the SNES, 256-287 new, the SNES bosses 256-383 are GBA 512-639
  in tables of their own;
- monster items: 16-bit item ids (Advance has more than 256 items);
- jobs: Advance inserts its four jobs before Mime and Freelancer (SNES jobs
  20, 21 are GBA 24, 25).
"""
import re
import sys

ITEM4 = [4, 5, 6, 7, 0, 1, 2, 3]  # 8-byte records: second half first


def move_bit(rec, snes):
    """Advance ors byte 4 bit 7 into byte 0 bit 2 (the SNES uses both: attack
    131 has both set). A record that only differs by that is unchanged; in
    a changed one, byte 0 bit 2 keeps the SNES value and byte 4 bit 7 comes
    from Advance's byte 0 bit 2 where the SNES bit 2 was clear."""
    fwd = bytearray(snes)
    fwd[0] |= (fwd[4] >> 5) & 0x04
    fwd[4] &= 0x7F
    if fwd == rec:
        return bytearray(snes)
    out = bytearray(rec)
    out[0] = (rec[0] & ~0x04) | (snes[0] & 0x04)
    if snes[0] & 0x04:
        out[4] |= snes[4] & 0x80
    elif rec[0] & 0x04:
        out[4] |= 0x80
    return out


def monster(i, g):
    """SNES monster i (32 bytes) from the GBA 36-byte records."""
    base = 0x14D228 + i * 36 if i < 256 else 0x14B2A8 + (i - 256) * 36
    G = g[base:base + 36]
    if G[30] | (G[31] << 8) != (i if i < 256 else 512 + i - 256) & 0xFFFF and i < 368:
        # byte 30-31: the monster's own index (the SNES keeps its low byte)
        pass
    return bytearray(G[:30] + bytes([G[30], G[32]]))


def monster_item(i, g):
    base = 0x147FBC + (i if i < 256 else 512 + i - 256) * 8
    G = g[base:base + 8]
    assert not any(G[1::2]), i
    return bytearray(G[0::2])


def job(j):
    return j if j < 20 else j + 4


# name, segment, offset in segment, count, snes size, source, Advance's new
# entries (later phases: new jobs P3, items/spells/monsters P4, content P5)
#   source: (gba base, gba size, perm, fix) or a function (i, gba) -> record
R = range
TABLES = [
    ("monster", "monster_prop", 0, 368, 32, monster, ()),
    ("monster item", "monster_item", 0, 368, 4, monster_item, ()),
    ("monster special", "monster_special_prop", 0, 368, 2,
     lambda i, g: bytearray(g[0x146D44 + 4 * (i if i < 256 else 256 + i):][:2]), ()),
    ("monster control", "monster_control", 0, 368, 4,
     lambda i, g: bytearray(g[0x14A67C + 4 * (i if i < 256 else 256 + i):][:4]), ()),
    ("monster release", "monster_release", 0, 256, 1, (0x147D14, 1, None, None), ()),
    ("weapon", "item_prop1", 0, 128, 12,
     (0x155810, 12, [4, 5, 7, 8, 6, 9, 10, 11, 0, 1, 2, 3], None), R(111, 121)),
    ("armor", "item_prop1", 0x600, 96, 12,
     (0x1468D0, 12, [4, 5, 7, 8, 6, 9, 0, 1, 2, 3, 10, 11], None), list(R(81, 91)) + [95]),
    ("item", "item_prop1", 0xA80, 32, 8, (0x1496BC, 8, [4, 5, 7, 6, 0, 1, 2, 3], move_bit), ()),
    ("attack", "attack_prop", 0, 256, 8, (0x149E7C, 8, ITEM4, move_bit), R(242, 253)),
    ("equip type", "item_prop2", 0, 64, 4, (0x147F40, 4, None, None), R(31, 64)),
    ("command", "battle_cmd_prop", 0, 96, 8, (0x1478D0, 8, ITEM4, move_bit), R(83, 96)),
    ("special", "special_ability_prop", 0, 105, 8, (0x1498DC, 8, ITEM4, move_bit), R(97, 105)),
    ("random battles", "rand_battle_grp", 0, 256, 8, (0x140FB8, 8, None, None), ()),
    ("event battles", "event_battle_grp", 0, 128, 4, (0x13A374, 4, None, None),
     list(R(85, 94)) + list(R(112, 128))),
    ("world battles", "world_battle_grp", 0, 192, 8, (0x13A5B4, 8, None, None), ()),
    ("dungeon battles", "sub_battle_grp", 0, 128, 8, (0x13ABB4, 8, None, None), ()),
    ("world rates", "world_battle_rate", 0, 192, 1, (0x13AFF8, 1, None, None), ()),
    # dungeon rates (0x13B0B8, 2 bits per map): Advance has rate index 2 for
    # 20 maps (Ship Graveyard, Fire-Powered Ship, Jachol Cave, Desert of
    # Shifting Sands) where the SNES has 0; the GBA rate values are not found
    # yet, so the meaning of index 2 in Advance is unverified: not imported
    ("job stats", "job_prop", 0, 22, 4,
     lambda i, g: bytearray(g[0x156E04 + 4 * job(i):][:4]), ()),
]
# Checked and identical to the SNES (not patched): formations (GBA 28-byte
# records, 16-bit monster ids, 0x14FAA8), chests (0x142000, 16-bit
# contents) and the map chest index (0x141BB8), shops (0x1572FC, 20-byte
# records), item prices (0x1561D8, u32 in 12-byte records), job abilities
# (0x1554E8, 16-bit ability ids), level-up exp/hp/mp (0x145A28), passive
# ability tables, armor element and status tables, magic sword table, AI
# scripts (0x241EDC, offsets at 0x241384: Advance marks random-choice
# actions with $FC and its battle structure offsets are 6 lower).


def segments(mapfile):
    seg, on = {}, False
    for line in open(mapfile):
        if line.startswith("Segment list"):
            on = True
        elif on:
            m = re.match(r"(\w+)\s+([0-9A-F]{6})\s+([0-9A-F]{6})\s+([0-9A-F]{6})", line)
            if m:
                seg[m.group(1)] = int(m.group(2), 16) - 0xC00000
            elif line.startswith("Exports"):
                break
    return seg


def changes(rom, mapfile, g):
    seg = segments(mapfile)
    out = []
    for name, sname, ofs, n, size, src, later in TABLES:
        base = seg[sname] + ofs
        for i in range(n):
            if i in later:
                continue
            if callable(src):
                new = src(i, g)
            else:
                gb, gs, perm, fix = src
                G = g[gb + i * gs:gb + i * gs + gs]
                new = bytearray(G[p] for p in perm) if perm else bytearray(G[:size])
            at = base + i * size
            old = rom[at:at + size]
            if not callable(src) and fix:
                new = fix(new, old)
            if bytes(new) != bytes(old):
                out.append((name, i, at, bytes(old), bytes(new)))
    return out


def main():
    mode, romp, mapf, gbap = sys.argv[1:5]
    g = open(gbap, "rb").read()
    rom = bytearray(open(romp, "rb").read())
    ch = changes(rom, mapf, g)
    lines = [f"{n} {i}: {o.hex(' ')} -> {w.hex(' ')}" for n, i, _, o, w in ch]
    if mode == "report":
        print("\n".join(lines))
        print(f"{len(ch)} records changed")
        return
    for _, _, at, _, new in ch:
        rom[at:at + len(new)] = new
    open(romp, "wb").write(rom)
    open(sys.argv[5], "w").write("\n".join(lines) + "\n")
    print(f"gba_tables: {len(ch)} records from FF5 Advance")


if __name__ == "__main__":
    main()
