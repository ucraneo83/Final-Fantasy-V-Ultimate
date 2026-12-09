"""Advance's new monsters as SNES monsters 384-511 (FF5 Ultimate, P4).

Writes into build/gba (never committed: GBA data), for the SNES ids
384-511 (docs/gba_map.md):
  monster_prop_new.dat     128 x 32  stats (the SNES record layout)
  monster_item_new.dat     128 x 4   steal/drop items
  monster_control_new.dat  128 x 4   Control commands
  monster_special_new.dat  128 x 2   special attack properties
  battle_hi.dat            1024      per formation, bit 7-i: slot i's id is
                                     256 + its byte (Advance's new ordinary
                                     monsters in SNES formations' format)
Ids: 384 + k - $80 for Advance's bosses $80-$D5 (its boss records, used
with the formation's boss flag, as the SNES bosses 256-383), 470 + n for
its new ordinary monsters 256-280 (n = id - 256); others empty.

Usage: python3 -I gba_monsters.py <gba> <outdir>
"""
import os
import sys

NEW_BOSS = range(0x80, 0xD6)            # Advance's boss records past the SNES's
NEW_NORMAL = range(256, 281)            # its new ordinary monsters
NORMAL_BASE = 470                       # SNES id of Advance's monster 256


def gba_index(snes):
    """Advance's record index (bosses 512 + k) for SNES id 384-511, or None."""
    if 384 <= snes < 384 + len(NEW_BOSS):
        return 512 + 0x80 + snes - 384
    if NORMAL_BASE <= snes < NORMAL_BASE + len(NEW_NORMAL):
        return 256 + snes - NORMAL_BASE
    return None


def item(i):
    """Advance's item id as Ultimate's (its $100-$103 are Ultimate $79-$7C)."""
    return 0x79 + i - 0x100 if 0x100 <= i <= 0x103 else i


def main():
    g = open(sys.argv[1], "rb").read()
    out = sys.argv[2]
    prop, items, ctrl, spec = bytearray(), bytearray(), bytearray(), bytearray()
    for s in range(384, 512):
        k = gba_index(s)
        if k is None:
            prop += bytes(32)
            items += bytes(4)
            ctrl += bytes(4)
            spec += bytes(2)
            continue
        base = 0x14D228 + 36 * k if k < 512 else 0x14B2A8 + 36 * (k - 512)
        G = g[base:base + 36]
        prop += G[:30] + bytes([G[30], G[32]])   # name id (low byte), level
        it = [g[0x147FBC + 8 * k + 2 * n] | g[0x147FBD + 8 * k + 2 * n] << 8 for n in range(4)]
        items += bytes(item(x) & 0xFF for x in it)
        ctrl += g[0x14A67C + 4 * k:0x14A67C + 4 * k + 4]
        spec += g[0x146D44 + 4 * k:0x146D44 + 4 * k + 2]
    # formations: slot bit for ids 256-280 (no boss flag) -> SNES 470+
    hi = bytearray(1024)
    for f in range(0x246):
        r = g[0x14FAA8 + 28 * f:0x14FAA8 + 28 * f + 28]
        for slot in range(8):
            m = r[4 + 2 * slot] | r[5 + 2 * slot] << 8
            if m in NEW_NORMAL:
                hi[f] |= 0x80 >> slot
    for name, data in (("monster_prop_new", prop), ("monster_item_new", items),
                       ("monster_control_new", ctrl), ("monster_special_new", spec),
                       ("battle_hi", hi)):
        open(os.path.join(out, name + ".dat"), "wb").write(data)


if __name__ == "__main__":
    main()
