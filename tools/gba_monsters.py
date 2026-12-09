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
  monster_ai_new.asm       AIScriptU: 128 pointers and the scripts, from
                           Advance's (0x241EDC, u32 offsets at 0x241384 by
                           its monster id), converted: random choices $FC
                           -> $FD, battle structure offsets +6 (condition
                           $0B, action $FD $FA)
Ids: 384 + k - $80 for Advance's bosses $80-$D5 (its boss records, used
with the formation's boss flag, as the SNES bosses 256-383), 470 + n for
its new ordinary monsters 256-280 (n = id - 256); others empty.

  monster_gfxprop_u.dat    512 x 5   graphics properties: the SNES's 384
                                     (read from src/gfx/gfx-main.asm), then
                                     for 384-511 the SNES monster named as
                                     the new one (the Cloister rematches),
                                     else a stand-in until Advance's own
                                     graphics are converted (GFX_STANDIN)

Usage: python3 -I gba_monsters.py <gba> <outdir> <gfx-main.asm>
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


def ai_convert(b):
    """An Advance AI script in the SNES encoding (normal then reaction part,
    each blocks of 4-byte conditions to $FE then actions to $FE/$FF)."""
    out, i = bytearray(), 0
    for _part in range(2):
        while b[i] != 0xFF:
            while b[i] != 0xFE:                    # conditions
                c = bytearray(b[i:i + 4])
                if c[0] == 0x0B:
                    c[2] += 6
                out += c
                i += 4
            out.append(0xFE)
            i += 1
            while b[i] not in (0xFE, 0xFF):         # actions
                x = b[i]
                if x == 0xFC:                       # random of three
                    out += bytes([0xFD]) + b[i + 1:i + 4]
                    i += 4
                elif x == 0xFD:                     # (F7's commands follow)
                    a = bytearray(b[i:i + 4])
                    if a[1] == 0xFA:
                        a[2] += 6
                    out += a
                    i += 4
                else:
                    out.append(x)
                    i += 1
            if b[i] == 0xFE:
                out.append(0xFE)
                i += 1
        out.append(0xFF)
        i += 1
    return bytes(out)


# stand-in SNES graphics by Advance's name id (until its graphics are in)
GFX_STANDIN = {384: 92, 386: 139, 388: 115, 392: 124, 393: 102, 394: 201,
               396: 206, 397: 253, 398: 361, 401: 334, 402: 216, 403: 213,
               404: 359}


def snes_gfxprop(path):
    """The 384 five-byte records of MonsterGfxProp in gfx-main.asm."""
    lines = open(path).read().split("MonsterGfxProp:", 1)[1].splitlines()
    out = bytearray()
    for l in lines:
        l = l.strip()
        if l.startswith(".byte"):
            out += bytes(int(x.strip().lstrip("$"), 16) for x in l[5:].split(","))
        elif out and l and not l.startswith(";"):
            break
    assert len(out) == 384 * 5, len(out)
    return out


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
    # graphics properties
    gp = snes_gfxprop(sys.argv[3])
    for s_id in range(384, 512):
        k = gba_index(s_id)
        src = 0
        if k is not None:
            base = 0x14D228 + 36 * k if k < 512 else 0x14B2A8 + 36 * (k - 512)
            name = g[base + 30] | g[base + 31] << 8
            src = name if name < 384 else GFX_STANDIN.get(name, 0)
        gp += gp[5 * src:5 * src + 5]
    open(os.path.join(out, "monster_gfxprop_u.dat"), "wb").write(gp)
    # AI scripts
    offs = [int.from_bytes(g[0x241384 + 4 * n:0x241388 + 4 * n], "little") for n in range(726)]
    lines = ["; Advance's AI scripts for SNES monsters 384-511 (tools/gba_monsters.py;",
             "; GBA data, not committed)", "AIScriptU:"]
    lines += [f"        .addr   AIScriptU_{n}" for n in range(128)]
    for n in range(128):
        k = gba_index(384 + n)
        if k is None:
            sc = bytes([0, 0, 0, 0, 0xFE, 0xFD, 0x80, 0x80, 0x80, 0xFF, 0xFF])
        else:
            a = 0x241EDC + offs[k]
            sc = ai_convert(g[a:a + 0x800])      # (it stops at its end)
        lines.append(f"AIScriptU_{n}:")
        lines.append("        .byte   " + ",".join(f"${x:02x}" for x in sc))
    open(os.path.join(out, "monster_ai_new.asm"), "w").write("\n".join(lines) + "\n")
    for name, data in (("monster_prop_new", prop), ("monster_item_new", items),
                       ("monster_control_new", ctrl), ("monster_special_new", spec),
                       ("battle_hi", hi)):
        open(os.path.join(out, name + ".dat"), "wb").write(data)


if __name__ == "__main__":
    main()
