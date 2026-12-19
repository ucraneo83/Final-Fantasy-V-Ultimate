#!/usr/bin/env python3
"""Advance's new maps 512-546 for the Ultimate build (P5.2).

usage: gba_maps.py <gba rom> <outdir>

Reads the ripped SNES data under src/field and include/field (maps 0-511
stay exactly the SNES's) and appends Advance's 35 new maps:

- sub_tilemap_u/sub_tilemap_NNNN.dat.lz: the 380 map layers, SNES-LZ. The
  SNES's 323 (ids 1-323), with the 8 empty SNES slots (1-byte files) filled
  by Advance, then Advance's 57 new ones (ids 324-380). Advance keeps them as
  entries 28-407 of its resource table 0x7086AC (layer id L = entry L + 27),
  compressed its own way (tools/gba_lz.py).
- map_prop_new.dat: 35 x 26 bytes, Advance's 28-byte records (0x136760)
  without their last two bytes (the SNES's 26 bytes, same layout).
- entrance_trigger_u.dat, event_trigger_u.dat, npc_prop_u.dat and
  field_trigger_u.inc: the per-map trigger tables for 547 maps. SNES maps
  keep the SNES's records except where Advance changed them (P5.4: event
  triggers on maps 4, 206, 319; NPCs on maps 42, 149, 189, 266, 306, 319,
  343 that lead to its new content; Advance's hidden objects with empty
  scripts on about 30 maps are left out). Advance's
  are u16 offset tables (exits 0x13CA84: u16 counts of 12-byte records
  x, y, u16 map, flags, ?, ?, dest x, dest y, 3 pad; event triggers
  0x3BCE0C and NPCs 0x3B6514: u16 byte offsets from the table, the SNES's
  4- and 7-byte records).
- sub_battle_grp_new.dat, sub_battle_rate_new.dat, rand_battle_grp_new.dat:
  random battles on the new maps (u16 group per map, 2-bit rate class per
  map, groups 256-283 of 4 formations; same layouts as the SNES's).
- map_treasures_u.dat (u16 first chest per map, 548 entries) and
  treasure_prop_u.dat (337 x 4 bytes): Advance's chests (0x142000, 8 bytes:
  x, y, type, 0, u16 contents; index 0x141BB8). Chests 252-336 are new.

Advance numbers its new event conditions from 704 and its new NPC scripts
from 928, right after the SNES's; tools/gba_events.py adds them (P5.3).
Anything past Advance's own tables would get script $7F (what Advance gives
its decorative objects).
"""
import os
import re
import shutil
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ff5_compress  # noqa: E402
import gba_lz  # noqa: E402

SNES_MAPS, MAPS = 512, 547
SNES_LAYERS, LAYERS = 323, 380
MAP_PROP = 0x136760
EXIT_INDEX, EXIT_DATA = 0x13CA84, 0x13CECC
EVENT_INDEX, NPC_INDEX = 0x3BCE0C, 0x3B6514
NPC_SCRIPTS = 0x3BE268
CHEST_INDEX, CHEST_DATA = 0x141BB8, 0x142000
SUB_BATTLE_GRP, SUB_BATTLE_RATE, RAND_BATTLE_GRP = 0x13ABB4, 0x13B0B8, 0x140FB8
# Advance's items past $FF (ammo, Medal of Smiting) as Ultimate items (P4)
NPC_STANDIN = 0x7F
ITEM_HI = {0x100: 0x79, 0x101: 0x7A, 0x102: 0x7B, 0x103: 0x7C}


def u16(g, o):
    return struct.unpack_from("<H", g, o)[0]


def labels(inc):
    """Offsets of the generated _N labels in include/field/<name>.inc."""
    out = {}
    for line in open(inc):
        m = re.match(r"\s+_(\d+) := \w+ \+ (\d+)", line)
        if m:
            out[int(m.group(1))] = int(m.group(2))
    return out


def array_length(inc):
    for line in open(inc):
        m = re.match(r"\s+ARRAY_LENGTH = (\d+)", line)
        if m:
            return int(m.group(1))
    raise ValueError(inc)


def snes_records(name, size):
    data = open(f"src/field/trigger/{name}.dat", "rb").read()
    lab = labels(f"include/field/{name}.inc")
    ofs = [lab[i] for i in range(SNES_MAPS)] + [len(data)]
    return [data[ofs[m]:ofs[m + 1]] for m in range(SNES_MAPS)]


def gba_offset_table(g, ix, m):
    return g[ix + u16(g, ix + 2 * m):ix + u16(g, ix + 2 * m + 2)]


def exits(g, m):
    a, b = u16(g, EXIT_INDEX + 2 * m), u16(g, EXIT_INDEX + 2 * m + 2)
    out = bytearray()
    for k in range(a, b):
        r = g[EXIT_DATA + 12 * k:EXIT_DATA + 12 * k + 12]
        out += bytes((r[0], r[1], r[2], r[3] | r[4], r[7], r[8]))
    return bytes(out)


def event_triggers(g, m, ncond):
    d = gba_offset_table(g, EVENT_INDEX, m)
    recs = [d[i:i + 4] for i in range(0, len(d), 4)]
    return b"".join(r for r in recs if u16(r, 2) < ncond)


# main characters' graphics ($4B-$51): bits 14-15 of the script word are
# the 16-tile blocks the SNES loads for the object (0: all 4, 64 tiles).
# Advance has no use for them and leaves them 0, so its records load 64
# tiles where the SNES load 48: every later object's tiles move, and on the
# pirate ship's deck (map 42) the tied-up party showed filler tiles. Its
# records get the SNES's count of the same map's record with that script
# and graphic (the maps Advance changed; its new records keep theirs).
NPC_BLOCKS = {}


def npc_blocks(snes):
    for m, recs in enumerate(snes):
        for i in range(0, len(recs), 7):
            r = recs[i:i + 7]
            if 0x4B <= r[2] <= 0x51:
                NPC_BLOCKS[(m, u16(r, 0) & 0x3FFF, r[2])] = u16(r, 0) & 0xC000


def npcs(g, m, nscript):
    d = bytearray(gba_offset_table(g, NPC_INDEX, m))
    out = bytearray()
    for i in range(0, len(d), 7):
        r = d[i:i + 7]
        w = u16(r, 0)
        if w & 0x3FFF >= nscript:
            struct.pack_into("<H", r, 0, w & 0xC000 | NPC_STANDIN)
        elif npc_script_empty(g, w & 0x3FFF):
            continue        # Advance's hidden objects with empty scripts
        w = u16(r, 0)
        k = (m, w & 0x3FFF, r[2])
        if w & 0xC000 == 0 and k in NPC_BLOCKS:
            struct.pack_into("<H", r, 0, w | NPC_BLOCKS[k])
        out += r
    return bytes(out)


def npc_script_empty(g, i):
    """an Advance script (928+) with no bytes: SNES ids keep their SNES
    scripts in the Ultimate build"""
    return i >= 928 and u16(g, NPC_SCRIPTS + 2 * i) == u16(g, NPC_SCRIPTS + 2 * i + 2)


def snes_or_advance(snes, g, index, size, conv):
    """the SNES's records, or Advance's where Advance changed the map (its
    way into the new areas)"""
    out = []
    for m, r in enumerate(snes):
        a = gba_offset_table(g, index, m)
        out.append(r if a == r else conv(m))
    return out


def write_table(outdir, name, scope, size, recs, inc_header):
    data = b"".join(recs)
    open(os.path.join(outdir, f"{name}_u.dat"), "wb").write(data)
    lines = inc_header + [f"        ARRAY_LENGTH = {len(recs)}", ""]
    ofs = 0
    for m, r in enumerate(recs):
        assert len(r) % size == 0, (name, m)
        lines.append(f"        _{m} := {scope} + {ofs}")
        ofs += len(r)
    return lines + [".endscope", ""]


def inc_header(name):
    """The scope's constants from include/field/<name>.inc."""
    out = []
    for line in open(f"include/field/{name}.inc"):
        if line.startswith(".scope"):
            out = [line.rstrip()]
        elif out:
            if "ARRAY_LENGTH" in line or line.startswith("; ####"):
                break
            out.append(line.rstrip())
    while out and not out[-1].strip():
        out.pop()
    return out + [""]


def layers(g, outdir):
    d = os.path.join(outdir, "sub_tilemap_u")
    os.makedirs(d, exist_ok=True)
    for i in range(LAYERS):
        dst = os.path.join(d, f"sub_tilemap_{i:04x}.dat.lz")
        src = f"src/field/sub_tilemap/sub_tilemap_{i:04x}.dat"
        if i < SNES_LAYERS and os.path.getsize(src) > 1:
            shutil.copyfile(src + ".lz", dst)
            continue
        raw = gba_lz.resource(g, i + 28)
        open(dst, "wb").write(ff5_compress.encode_lzss(raw))


def chests(g, outdir):
    # one entry per map, no total: the last maps (545, 546) have no chests
    first = [u16(g, CHEST_INDEX + 2 * m) for m in range(MAPS)]
    first.append(first[-1])
    snes_first = open("src/field/map_treasures.dat", "rb").read()
    snes_prop = open("src/field/treasure_prop.dat", "rb").read()
    n = first[MAPS]
    prop = bytearray()
    for k in range(n):
        r = g[CHEST_DATA + 8 * k:CHEST_DATA + 8 * k + 8]
        item = u16(r, 4)
        if r[2] & 0x80 == 0 and r[2] & 0xE0 not in (0x00, 0x20):
            item = ITEM_HI.get(item, item)
        assert item < 0x100, (k, r.hex())
        prop += bytes((r[0], r[1], r[2], item))
    # the SNES's chests are kept as they are (Advance's are the same)
    assert prop[:len(snes_prop)] == snes_prop
    assert all(first[m] == snes_first[m] for m in range(SNES_MAPS))
    open(os.path.join(outdir, "treasure_prop_u.dat"), "wb").write(prop)
    open(os.path.join(outdir, "map_treasures_u.dat"), "wb").write(
        b"".join(struct.pack("<H", f) for f in first))


def encounters(g, outdir):
    snes_grp = open("src/field/sub_battle_grp.dat", "rb").read()
    snes_rand = open("src/field/rand_battle_grp.dat", "rb").read()
    grp = [u16(g, SUB_BATTLE_GRP + 2 * m) for m in range(MAPS)]
    assert bytes(g[SUB_BATTLE_GRP:SUB_BATTLE_GRP + 2 * SNES_MAPS]) == snes_grp
    ngroups = max(grp) + 1
    open(os.path.join(outdir, "sub_battle_grp_new.dat"), "wb").write(
        b"".join(struct.pack("<H", x) for x in grp[SNES_MAPS:]))
    rate = g[SUB_BATTLE_RATE + SNES_MAPS // 4:SUB_BATTLE_RATE + (MAPS + 3) // 4]
    open(os.path.join(outdir, "sub_battle_rate_new.dat"), "wb").write(rate)
    n0 = len(snes_rand) // 8
    open(os.path.join(outdir, "rand_battle_grp_new.dat"), "wb").write(
        g[RAND_BATTLE_GRP + 8 * n0:RAND_BATTLE_GRP + 8 * ngroups])


def main():
    g = open(sys.argv[1], "rb").read()
    outdir = sys.argv[2]
    os.makedirs(outdir, exist_ok=True)
    layers(g, outdir)

    prop = bytearray()
    for m in range(SNES_MAPS, MAPS):
        r = g[MAP_PROP + 28 * m:MAP_PROP + 28 * m + 28]
        assert u16(r, 0) == m
        prop += r[:26]
    open(os.path.join(outdir, "map_prop_new.dat"), "wb").write(prop)

    # the Ultimate build has Advance's conditions and NPC scripts too
    # (tools/gba_events.py): 816 and 1152
    ncond = u16(g, 0x3BAA9C) // 2
    nscript = u16(g, 0x3BE268) // 2
    new = range(SNES_MAPS, MAPS)
    lines = ["; generated by tools/gba_maps.py: maps 0-546 (Advance's 512-546)",
             ".list off", ".ifndef FIELD_TRIGGER_U_INC", "FIELD_TRIGGER_U_INC = 1", "",
             ".global EventTrigger, EventTriggerPtrs, EntranceTrigger, EntranceTriggerPtrs",
             ".global NPCProp, NPCPropPtrs", ""]
    lines += write_table(outdir, "entrance_trigger", "EntranceTrigger", 6,
                         snes_records("entrance_trigger", 6) + [exits(g, m) for m in new],
                         inc_header("entrance_trigger"))
    lines += write_table(outdir, "event_trigger", "EventTrigger", 4,
                         snes_or_advance(snes_records("event_trigger", 4), g, EVENT_INDEX, 4,
                                         lambda m: event_triggers(g, m, ncond)) +
                         [event_triggers(g, m, ncond) for m in new],
                         inc_header("event_trigger"))
    npc_blocks(snes_records("npc_prop", 7))
    lines += write_table(outdir, "npc_prop", "NPCProp", 7,
                         snes_or_advance(snes_records("npc_prop", 7), g, NPC_INDEX, 7,
                                         lambda m: npcs(g, m, nscript)) +
                         [npcs(g, m, nscript) for m in new],
                         inc_header("npc_prop"))
    lines += [".endif", ".list on", ""]
    open(os.path.join(outdir, "field_trigger_u.inc"), "w").write("\n".join(lines))
    chests(g, outdir)
    encounters(g, outdir)


if __name__ == "__main__":
    main()
