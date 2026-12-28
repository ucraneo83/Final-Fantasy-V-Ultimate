"""Advance's new monsters as SNES monsters 384-511 (FF5 Ultimate, P4).

Writes into build/gba (never committed: GBA data), for the SNES ids
384-511 (docs/gba_map.md):
  monster_prop_new.dat     128 x 32  stats (the SNES record layout)
  monster_item_new.dat     128 x 4   steal/drop items
  monster_control_new.dat  128 x 4   Control commands
  monster_special_new.dat  128 x 2   special attack properties
  monster_namehi_new.dat   128       high byte of the name id (the record
                                     keeps the low byte; the rematches use
                                     SNES names below 256: Omega, Shinryu)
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
                                     for 384-511 the SNES monster with the
                                     same entry in Advance's graphics table
                                     (rematches, summons, hidden parts),
                                     else Advance's graphics converted

  monster_gfx_new.dat      Advance's graphics of the new designs (its
                           table 0x130790: LZ77 4bpp tiles and a 16-colour
                           palette per monster id, sizes in tiles at
                           0x145D40) as SNES 4bpp tiles of the stencil's
                           set cells, row by row (bank F2: MonsterGfxProp
                           byte 2 bit 5)
  monster_pal_new.pal      their palettes (32 bytes: two SNES entries),
                           after the SNES's 551
  monster_stencil_small_new.dat, monster_stencil_large_new.dat
                           their stencils (8 and 32 bytes), after the SNES's

  battle_prop_new.dat      Advance's formations $200-$27E (127 x 16, the
                           SNES layout: its 28-byte records 0-3, monster
                           bytes, 20-23; its new ordinary monsters as
                           $D6 + n with the slot bit in battle_hi.dat).
                           $200-$245 are the new dungeons' random
                           battles, $250-$258 and $260-$27E its event
                           battles (boss flag: the superbosses, Enuo, the
                           Cloister's rematches, the fight at the
                           Cloister's door), the rest unused
  monster_release_new.dat  25 x 1    Release's action for monsters 256-280
  monster_pos_new.dat      their monster positions (0x15408C, 8 bytes, as
                           the SNES nibbles; Advance's unused $12 -> 0)

Usage: python3 -I gba_monsters.py <gba> <outdir> <gfx-main.asm> <stencil_small> <stencil_large> <monster.pal> <monster_release.dat>
"""
import os
import sys

NEW_BOSS = range(0x80, 0xD6)            # Advance's boss records past the SNES's
NEW_NORMAL = range(256, 281)            # its new ordinary monsters
NORMAL_BASE = 470                       # SNES id of Advance's monster 256
FORMATIONS = 0x27F                      # Advance's formation records (0x14FAA8 up to 0x15408C)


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


def lz77(g, p):
    n = g[p + 1] | g[p + 2] << 8 | g[p + 3] << 16
    out, q = bytearray(), p + 4
    while len(out) < n:
        f = g[q]
        q += 1
        for b in range(8):
            if len(out) >= n:
                break
            if f & 0x80 >> b:
                a, c = g[q], g[q + 1]
                q += 2
                d = ((a & 15) << 8 | c) + 1
                for _ in range((a >> 4) + 3):
                    out.append(out[-d])
            else:
                out.append(g[q])
                q += 1
    return bytes(out)


def gba_gfx(g, k):
    """Advance's graphics of monster k: tiles (4bpp, row-major w x h), w, h,
    16 colours (BGR555)."""
    pt = int.from_bytes(g[0x130790 + 8 * k:0x130794 + 8 * k], "little") - 0x08000000
    pp = int.from_bytes(g[0x130794 + 8 * k:0x130798 + 8 * k], "little") - 0x08000000
    d = lz77(g, pt)
    n = d[4] | d[5] << 8
    tiles = [d[8 + 32 * t:40 + 32 * t] for t in range(n)]
    w, h = g[0x145D40 + 4 * k], g[0x145D41 + 4 * k]
    pal = g[pp + 8:pp + 8 + 32]
    return tiles, w, h, pal


def snes4(t):
    """A GBA 4bpp tile as SNES 4bpp (planes 0/1 then 2/3)."""
    out = bytearray(32)
    for y in range(8):
        for x in range(8):
            v = t[4 * y + x // 2] >> (4 * (x & 1)) & 15
            m = 0x80 >> x
            for pl in range(4):
                if v >> pl & 1:
                    out[(16 if pl >= 2 else 0) + 2 * y + (pl & 1)] |= m
    return bytes(out)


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
    namehi = bytearray()
    for s in range(384, 512):
        k = gba_index(s)
        if k is None:
            namehi.append(0)
            prop += bytes(32)
            items += bytes(4)
            ctrl += bytes(4)
            spec += bytes(2)
            continue
        base = 0x14D228 + 36 * k if k < 512 else 0x14B2A8 + 36 * (k - 512)
        G = g[base:base + 36]
        prop += G[:30] + bytes([G[30], G[32]])   # name id (low byte), level
        namehi.append(G[31])                     # its high byte (rematches: 0)
        it = [g[0x147FBC + 8 * k + 2 * n] | g[0x147FBD + 8 * k + 2 * n] << 8 for n in range(4)]
        items += bytes(item(x) & 0xFF for x in it)
        ctrl += g[0x14A67C + 4 * k:0x14A67C + 4 * k + 4]
        spec += g[0x146D44 + 4 * k:0x146D44 + 4 * k + 2]
    # formations: slot bit for ids 256-280 (no boss flag) -> SNES 470+
    hi = bytearray(1024)
    for f in range(FORMATIONS):
        r = g[0x14FAA8 + 28 * f:0x14FAA8 + 28 * f + 28]
        for slot in range(8):
            m = r[4 + 2 * slot] | r[5 + 2 * slot] << 8
            if m in NEW_NORMAL:
                hi[f] |= 0x80 >> slot
    # graphics: the SNES boss's for Advance's rematches (name id < 384),
    # Advance's own converted for the new designs
    gp = snes_gfxprop(sys.argv[3])
    nsmall = len(open(sys.argv[4], "rb").read()) // 8
    nlarge = len(open(sys.argv[5], "rb").read()) // 32
    npal = len(open(sys.argv[6], "rb").read()) // 16
    gfx, pals, small, large = bytearray(), bytearray(), bytearray(), bytearray()
    # which picture a monster has is in Advance's graphics table, not in
    # its name: the same (tiles, palette) pair as an SNES monster's entry
    # means that monster's graphics (the Cloister rematches; the summons;
    # the empty tile of the hidden controllers: "Enuo", "Neo Shinryu", the
    # hands); anything else is converted (new designs; an SNES design with
    # a new palette: Neo Shinryu's body, the Guardian's launchers)
    def entry(k):
        return g[0x130790 + 8 * k:0x130798 + 8 * k]
    snes_entry = {}
    for s_id in range(383, -1, -1):
        snes_entry[bytes(entry(s_id if s_id < 256 else 512 + s_id - 256))] = s_id
    done = {}
    tall = set()
    for s_id in range(384, 512):
        k = gba_index(s_id)
        if k is None:
            gp += gp[0:5]
            continue
        e = bytes(entry(k))
        if e in snes_entry:
            src = snes_entry[e]
            gp += gp[5 * src:5 * src + 5]
            continue
        tiles, w, h, pal = gba_gfx(g, k)
        if h > 16:
            # 17 rows (Enuo, 136 lines): the SNES draws 16; the last row is
            # left out and the monster stands with its feet at the window's
            # edge (positions below), as most of it does on Advance's screen
            tall.add(s_id)
        if e in done:
            gp += done[e]
            continue
        big = w > 8 or h > 8
        size = 16 if big else 8
        rows = []
        off = len(gfx) // 8
        for y in range(size):
            bits = 0
            for x in range(size):
                t = y * w + x
                if x < w and y < h and t < len(tiles) and any(tiles[t]):
                    bits |= 1 << (size - 1 - x)
                    gfx += snes4(tiles[t])
            rows.append(bits)
        if big:
            idx = nlarge + len(large) // 32
            for r in rows:
                large += bytes([r & 0xFF, r >> 8])
        else:
            idx = nsmall + len(small) // 8
            small += bytes(rows)
        pidx = npal + len(pals) // 16
        pals += pal
        assert off < 0x8000 and idx < 256 and pidx < 1024
        done[e] = bytes([off >> 8, off & 0xFF, (0x80 if big else 0) | 0x20 | pidx >> 8,
                         pidx & 0xFF, idx])
        gp += done[e]
    open(os.path.join(out, "monster_gfxprop_u.dat"), "wb").write(gp)
    open(os.path.join(out, "monster_gfx_new.dat"), "wb").write(gfx)
    open(os.path.join(out, "monster_pal_new.pal"), "wb").write(pals)
    open(os.path.join(out, "monster_stencil_small_new.dat"), "wb").write(small)
    open(os.path.join(out, "monster_stencil_large_new.dat"), "wb").write(large)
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
    # formations $200-$27E and their positions
    bp, pos = bytearray(), bytearray()
    for f in range(0x200, FORMATIONS):
        r = g[0x14FAA8 + 28 * f:0x14FAA8 + 28 * f + 28]
        mons = bytearray()
        for slot in range(8):
            m = r[4 + 2 * slot] | r[5 + 2 * slot] << 8
            mons.append(0xD6 + m - 256 if m in NEW_NORMAL else m & 0xFF)
        bp += r[0:4] + mons + r[20:24]
        p8 = bytearray(g[0x15408C + 8 * f:0x15408C + 8 * f + 8])
        for i in range(8):
            if r[23] & 0x20 and mons[i] != 0xFF and 256 + mons[i] in tall:
                p8[i] = p8[i] & 0xF0 | 4        # 16 rows down to row 20
        pos += bytes(0 if (b == 0x12 and mons[i] == 0xFF) else b for i, b in enumerate(p8))
    open(os.path.join(out, "battle_prop_new.dat"), "wb").write(bp)
    open(os.path.join(out, "monster_pos_new.dat"), "wb").write(pos)
    # what the caught ones do when released: Advance's table goes on after the
    # SNES's 256 (the same bytes)
    rel = open(sys.argv[7], "rb").read()
    at = g.index(rel[:256])
    open(os.path.join(out, "monster_release_new.dat"), "wb").write(
        g[at + 256:at + 256 + len(NEW_NORMAL)])
    for name, data in (("monster_prop_new", prop), ("monster_item_new", items),
                       ("monster_control_new", ctrl), ("monster_special_new", spec),
                       ("battle_hi", hi), ("monster_namehi_new", namehi)):
        open(os.path.join(out, name + ".dat"), "wb").write(data)


if __name__ == "__main__":
    main()
