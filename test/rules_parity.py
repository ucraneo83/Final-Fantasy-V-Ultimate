#!/usr/bin/env python3
"""Every rule table of the finished ROM against FF5 Advance's, record by record.

  python3 -B test/rules_parity.py <rom.sfc> <rom.dbg> <gba>

All of them, the ones gba_tables.py patches at build time (monsters, weapons,
armor, items, spells, encounters: since build 55), the ones taken over as they
are and the ones moved by Ultimate, as they are in the built ROM; it says how
many records were compared. Differences meant to be are listed in KNOWN with
the reason; anything else fails. Layouts: docs/gba_map.md. Nothing is ripped."""
import os
import re
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools"))

KNOWN = {("special ability", i): "attack type $82 (countdown) is $86 here, Predict's own keeps $82" for i in range(97, 107)}
UNUSED = "a placeholder of Advance's, in no formation or on no weapon or armor"
KNOWN |= {(t, i): UNUSED for t in ("monster: stats", "monster: byte 31", "monster: control") for i in range(495, 502)}
KNOWN |= {("equipment type", i): UNUSED for i in range(31, 64)}


def u16(b, i=0):
    return b[i] | b[i + 1] << 8


class Roms:
    def __init__(self, rom, dbg, gba):
        self.r, self.g = open(rom, "rb").read(), open(gba, "rb").read()
        self.sym, self.end_abilities = {}, 0x155DDC
        for m in re.finditer(r'name="([^"]+)"[^\n]*?val=0x([0-9A-F]+)', open(dbg).read()):
            v = int(m[2], 16)                               # (moved tables: the ones in bank E4)
            if m[1] not in self.sym or v >> 16 == 0xE4:
                self.sym[m[1]] = v

    def s(self, name, i, n, ofs=0):
        a = (self.sym[name] if isinstance(name, str) else name) - 0xC00000 + ofs + i * n
        return self.r[a:a + n]

    def b(self, a, i, n):
        return self.g[a + i * n:a + i * n + n]


def monster(v, boss):
    """Advance's monster id -> ours (docs/gba_map.md, New monsters)"""
    if v == 0xFF:
        return 0xFF
    if boss:
        return 256 + v
    return v if v < 256 else 470 + v - 256


def item(v):
    """Advance's item -> ours: $100-$103, the ammunition and the medal, are $79-$7C"""
    return v - 0x100 + 0x79 if 0x100 <= v < 0x104 else v


def job(j):
    return j if j < 20 else (24, 25, 20, 21, 22, 23)[j - 20]


def ai(b):
    """a script's bytes to the end of its second part ($FF), the reading of
    battle/battle-main.asm: 4-byte conditions to $FE, actions to $FE or $FF"""
    i = 0
    for _ in range(2):
        while b[i] != 0xFF:
            while b[i] != 0xFE:
                i += 4
            i += 1
            while b[i] not in (0xFE, 0xFF):
                i += 4 if b[i] == 0xFD else 1
            i += b[i] == 0xFE
        i += 1
    return bytes(b[:i])


def price(b):
    """(gil, how it sells) from two bytes"""
    return b[1] * 10 ** (b[0] & 7), {0: "half", 0x40: "5 gil", 0x80: "no"}.get(b[0] & 0xC0, "?")


def patched(R):
    """the tables tools/gba_tables.py and gba_monsters.py write at build time"""
    for i in [*range(384), *range(470, 502)]:               # our monster, Advance's record
        k = i if i < 256 else 512 + i - 256 if i < 384 else 256 + i - 470
        g = R.b(0x14D228, k, 36) if k < 512 else R.b(0x14B2A8, k - 512, 36)
        s = R.s("MonsterProp", i, 32)
        yield "monster: stats", i, s[:30], g[:30]
        yield "monster: byte 31", i, s[31], g[32]
        h = R.b(0x147FBC, k, 8)
        yield "monster: items", i, tuple(R.s("MonsterItem", i, 4)), tuple(item(u16(h, 2 * j)) & 255 for j in range(4))
        yield "monster: special", i, R.s("MonsterSpecialProp", i, 2), R.b(0x146D44, k, 4)[:2]
        yield "monster: control", i, R.s("MonsterControl", i, 4), R.b(0x14A67C, k, 4)
    order = (("weapon", "WeaponProp", 0, 128, 12, 0x155810, (4, 5, 7, 8, 6, 9, 10, 11, 0, 1, 2, 3)),
             ("armor", "ArmorProp", 0, 96, 12, 0x1468D0, (4, 5, 7, 8, 6, 9, 0, 1, 2, 3, 10, 11)),
             ("usable item", "ArmorProp", 0x480, 32, 8, 0x1496BC, (4, 5, 7, 6, 0, 1, 2, 3)),
             ("spell, attack", "AttackProp", 0, 256, 8, 0x149E7C, (4, 5, 6, 7, 0, 1, 2, 3)))
    for name, sym, ofs, n, z, a, p in order:
        for i in range(n):
            g = R.b(a, i, z)
            yield name, i, R.s(sym, i, z, ofs), bytes(g[q] for q in p)
    same = (("monster: Release", "MonsterRelease", 256, 1, 0x147D14),
            ("equipment type", "EquipTypeTbl", 64, 4, 0x147F40),
            ("battles: random groups", "RandBattleGrp", 256, 8, 0x140FB8),
            ("battles: of events", "EventBattleGrp", 144, 4, 0x13A374),
            ("battles: world", "WorldBattleGrp", 192, 8, 0x13A5B4),
            ("battles: world, how often", "WorldBattleRate", 192, 1, 0x13AFF8),
            ("battles: dungeons", "SubBattleGrp", 128, 8, 0x13ABB4),
            ("battles: dungeons, how often", "SubBattleRate", 128, 1, 0x13B0B8))
    for name, sym, n, z, a in same:
        for i in range(n):
            yield name, i, R.s(sym, i, z), R.b(a, i, z)


def tables(R):
    """(table, record, ours, Advance's)"""
    yield from patched(R)
    it4 = [4, 5, 6, 7, 0, 1, 2, 3]
    for i in range(639):
        s, g = R.s("BattleProp", i, 16), R.b(0x14FAA8, i, 28)
        boss = s[15] & 0x20
        hi = R.s("BattleHiU", i, 1)[0] if i >= 512 else 0
        ids = [0xFF if s[4 + k] == 0xFF else s[4 + k] + 256 * bool(boss or hi >> (7 - k) & 1) for k in range(8)]
        yield "formation", i, (s[:4], ids, s[12:]), \
            (g[:4], [monster(u16(g, 4 + 2 * k), boss) for k in range(8)], g[20:24])
    for i in range(337):
        s, g = R.s("TreasureProp", i, 4), R.b(0x142000, i, 8)
        yield "chest", i, tuple(s), (g[0], g[1], g[2], item(u16(g, 4)))
    for i in range(547):
        yield "map's first chest", i, u16(R.s("MapTreasures", i, 2)), u16(R.b(0x141BB8, i, 2))
    for j in range(26):                                     # (Mime's list ends the table, Freelancer has none)
        n = R.s("JobAbilityCount", j, 1)[0]
        a = 0xE40000 | u16(R.s("JobAbilityListPtrs", j, 2))
        q = [int.from_bytes(R.b(0x155484, k, 4), "little") - 0x8000000 for k in range(26)] + [0x1554E8 + 4 * 10**6]
        b = q[job(j)]
        for k in range(n):
            s, g = R.s(a, k, 3), R.b(b, k, 4)
            yield f"job {j} ability", k, (u16(s), s[2]), (u16(g), u16(g, 2))
        if j not in (20, 21):
            yield "job: how many abilities", j, n, (min([x for x in q if x > b] + [R.end_abilities]) - b) // 4
    for i in range(99):
        g = R.b(0x145A28, i, 8)
        s = R.s("LevelUpExp", i, 3)
        yield "level: experience", i + 1, int.from_bytes(s, "little"), int.from_bytes(g[:4], "little")
        yield "level: hp", i + 1, u16(R.s("LevelUpHP", i, 2)), u16(g, 4)
        yield "level: mp", i + 1, u16(R.s("LevelUpMP", i, 2)), u16(g, 6)
    same = (("passive: stats", "PassiveAbilityStatBonus", 33, 4, 0x155E10),
            ("passive: marks", "PassiveAbilityProp", 33, 2, 0x155F48),
            ("passive: equipment", "PassiveAbilityEquip", 33, 4, 0x155EAC),
            ("spellblade", "MagicSwordAttackTbl", 19, 2, 0x1572D4),
            ("character: stats", "CharStatMod", 5, 4, 0x155F98),
            ("job: equipment", "JobEquipTbl", 26, 4, 0x156E6C),
            ("job: commands", "JobCmdTbl", 26, 4, 0x15616C),
            ("job: passives", "JobPassiveAbilityTbl", 26, 2, 0x156138),
            ("job: stats", "JobStatTbl", 26, 4, 0x156E04),
            ("equipment's stat bonus", "EquipStatBonusTbl", 8, 2, 0x1468C0),
            ("Gaia by terrain", "TerrainAttackTbl", 64, 4, 0x1497DC),
            ("Mix", "MixComboTbl", 144, 1, 0x14B218),
            ("command: statuses that stop it", "CmdDisableU", 99, 2, 0x147BE8),
            ("command: delay", "CmdDelayU", 99, 1, 0x147CB0),
            ("ability's bit", "AbilityBitTblU", 111, 2, 0x14581C),
            ("battle by monster form", "AltBattleTbl", 16, 2, 0x132028))
    for name, sym, n, z, a in same:
        for i in range(n):                                  # (jobs: Advance's four stand before Mime)
            k = job(i) if name.startswith("job: ") else i
            yield name, i, R.s(sym, i, z), R.b(a, k, z)
    for i in range(12):
        yield "armor: elements", i, R.s("ArmorElementTbl", i, 5), R.b(0x147E38, i, 8)[:5]
    for i in range(21):
        yield "armor: statuses", i, R.s("ArmorStatusTbl", i, 7), R.b(0x147E98, i, 8)[:7]
    for i in range(99):
        yield "command", i, R.s("CmdPropU", i, 8), bytes(R.b(0x1478D0, i, 8)[p] for p in it4)
    for i in range(180):
        yield "special ability", i, R.s("SpecialPropU", i, 8), bytes(R.b(0x1498DC, i, 8)[p] for p in it4)
    for i in range(256):
        g = R.b(0x1561D8, i if not 0x79 <= i <= 0x7C else i - 0x79 + 0x100, 12)
        yield "item: price", i, price(R.s("ItemPriceTbl", i, 2))[0], int.from_bytes(g[:4], "little")
    for i in range(87):
        yield "spell: price", i, price(R.s("MagicPriceTbl", i, 2))[0], int.from_bytes(R.b(0x156ED4, i, 8)[:4], "little")
    for i in range(64):
        s, g = R.s("ShopProp", i, 9), R.b(0x1572FC, i, 20)
        yield "shop", i, (s[0] & 15, *s[1:]), (u16(g) & 15, *(item(u16(g, 2 + 2 * k)) for k in range(8)))
    from gba_monsters import ai_convert
    for i in range(384):
        a = 0xD00000 | u16(R.s("AIScriptPtr", i, 2))
        o = int.from_bytes(R.b(0x241384, i if i < 256 else i + 256, 4), "little")
        yield "monster: script", i, ai(R.s(a, 0, 0x800)), ai_convert(R.b(0x241EDC + o, 0, 0x800))


def main():
    R = Roms(*sys.argv[1:4])
    n, bad = {}, {}
    for t, i, s, g in tables(R):
        t = "job abilities" if t.startswith("job ") and t.endswith("ability") else t
        if g is None:
            continue
        n[t] = n.get(t, 0) + 1
        if (tuple(s) if isinstance(s, (bytes, tuple)) else s) != (tuple(g) if isinstance(g, (bytes, tuple)) else g) \
                and (t, i) not in KNOWN:
            bad.setdefault(t, []).append((i, s, g))
    def show(v):
        return v.hex(" ") if isinstance(v, bytes) else str(tuple(x.hex(" ") if isinstance(x, bytes) else x for x in v)) if isinstance(v, tuple) else v
    for t in n:
        print(f"{'ok  ' if t not in bad else 'DIFF'} {t}: {n[t]} compared" + (f", {len(bad[t])} differ" if t in bad else ""))
        for i, s, g in bad.get(t, [])[:int(sys.argv[4]) if len(sys.argv) > 4 else 6]:
            print(f"       {i}: ours {show(s)}  Advance {show(g)}")
    return bool(bad)


if __name__ == "__main__":
    sys.exit(main())
