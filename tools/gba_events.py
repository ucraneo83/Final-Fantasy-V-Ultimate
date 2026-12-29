#!/usr/bin/env python3
"""Advance's new events, event conditions and NPC scripts for the Ultimate
build (P5.3), translated from Advance's event language to the SNES's.

usage: gba_events.py <gba rom> <outdir> [report]

Reads the ripped SNES tables (src/field, include/field) and writes to outdir:

- event_script_u.dat / event_script_u.inc: events 0-2200, the SNES's 1940
  followed by Advance's new ones (1940-2200, its own numbering, which keeps
  the SNES's ids).
- event_cond_u.dat / event_cond_u.inc: the 704 SNES conditions and Advance's
  new ones (704-815).
- npc_script_u.dat / npc_script_u.inc: the 928 SNES NPC scripts and Advance's
  new ones (928-1151).
- init_npc_switch_u.dat: the NPC switches at New Game, Advance's (0x141898;
  the same as the SNES's except switches 936-1023, its new NPC scripts: the
  ammunition merchant, for one, appears only once an event sets his).
- dlg_extra.txt: the Advance texts the new scripts show that the SNES
  dialogue has no counterpart for, one GBA text index per line; they become
  dialogue 2160, 2161, ... (tools/gba_dlg_import.py).

Advance's tables: event id -> script index + 1 at 0x142C58 (u16; Advance
merges identical scripts); scripts at 0x3C2B58 + u32 offsets from 0x3C08D8;
command lengths at 0x144B70; conditions 0x3BAA9C and NPC scripts 0x3BE268
(u16 offsets from the table start, the SNES's formats, plus the third flag
bank: $F4 xx if flag $02xx set, $F3 xx if clear).

The command mapping was worked out by translating Advance's versions of the
SNES events back and comparing them with the SNES originals (1696 of 1940
identical; the rest differ where Advance changed the event itself).

Advance's edits to the SNES's own events and NPC scripts (R2a, 2026-12-15;
tools/event_diff.py lists every difference, each one decided below in
ADV_EVENTS / EVENT_PATCHES; the rest are Advance's staging for its shorter
screen: object moves, camera positions, waits, kept SNES):
- events Advance takes whole: 1547 and 1548 (the moogles: they set $0217 and
  $0218, without which the sea floor and Kuzar triggers never open the way
  to the Sealed Temple and the Cloister; 1548 also turns on NPC switch
  $3C1), and the SNES's empty events that Advance fills (33, 537, 1077,
  1093, 1151, 1896, 1903, 1929-1935; 1930 runs from Advance's condition 688,
  1931/1932 from its NPC script 735);
- event 1924: Advance's flag $0214 before the battle (its staging and its
  battle's fade bit kept SNES);
- events 39, 95, 115, 291, 1700, 1702, 1735 and 1842: Advance's "stop the sound
  effect" ($D0 $F2); 350: its song's volume;
- NPC scripts: every SNES script Advance changed (18): events of its new
  content (46: event 2062 with $021B; 735: 1931/1932 by facing; 922: 1945)
  and its own lines for 15 NPCs.

Advance-only commands handled: $33/$34 set/clear a flag $02xx (SNES $DE/$DF,
Ultimate commands), $73 text, script (a yes/no question that runs the event
on yes: SNES $F0 + $CD + $FF), $72 text, yes, no (the same with a script
for each answer: $F0 + $CD yes $FF + $CD no $FF), $FB n, script (the Dark
Arts fortune teller:
if Dark Art n is learned, run the script: Ultimate command $EC n 4, then
$CD + $FF), tile blocks taller than 16 rows (split).
"""
import os
import re
import struct
import sys

SNES_EVENTS, SNES_CONDS, SNES_NPCS, SNES_DLG = 1940, 704, 928, 2160
# SNES events taken from Advance whole (see the header)
ADV_EVENTS = (1547, 1548, 33, 537, 1077, 1093, 1151, 1896, 1903,
              1929, 1930, 1931, 1932, 1933, 1934, 1935)
# SNES events patched with one of Advance's commands: (before these bytes,
# insert these) -- the first occurrence
EVENT_PATCHES = {
    1924: (bytes.fromhex("bdba1c"), bytes.fromhex("de14")),
    # the running sound effect (a rumble) is stopped before the next song or sound:
    # it would keep two of the sound chip's voices; 350: the song's volume
    39: (bytes.fromhex("b43ea4fe"), bytes.fromhex("d0f200")),
    95: (bytes.fromhex("a4feb43e"), bytes.fromhex("d0f200")),
    115: (bytes.fromhex("b4088009"), bytes.fromhex("d0f200")),
    291: (bytes.fromhex("b50ec5e070b50ec5"), bytes.fromhex("d0f200")),
    350: (bytes.fromhex("b102c30a"), bytes.fromhex("d08118")),
    1700: (bytes.fromhex("cb9403a4"), bytes.fromhex("d0f200")),
    1702: (bytes.fromhex("b55fff"), bytes.fromhex("d0f200")),
    1735: (bytes.fromhex("71c103d9"), bytes.fromhex("d0f200")),
    1842: (bytes.fromhex("b5aebe0a"), bytes.fromhex("d0f200")),
}
# After a cutscene the SNES's interrupts are off until a map is loaded. Advance
# waits between the two (event 2054: the song's end, a second, its sounds): here
# that waited for ever on a black screen. The map first, then the sound commands
# (the second is dropped: loading takes about as long).
EVENT_ORDER = {
    # ($bf $1b, the temple settling on the sea floor: ex/temple_u.asm)
    2054: (bytes.fromhex("b6fd d08140 73 a5fe d0f200 e10400c3fed3 bf1b"),
           bytes.fromhex("b6fd a5fe e10400c3fed3 d08140 d0f200 bf1b")),
}
# waits shortened so that a scene keeps the SNES's length, and its music's
# time, with the English text (event: offset, the SNES's wait, the new one).
# 38, the prologue: 450 frames given to its dialogues (gba_dlg_import.py)
EVENT_WAITS = {38: ((0x50, 0x75, 0x73), (0x6F, 0x75, 0x72), (0x73, 0x72, 0x71), (0x76, 0x74, 0x71),
                    (0x80, 0x73, 0x71), (0x86, 0x74, 0x71), (0x8C, 0x74, 0x71), (0x9C, 0x73, 0x71),
                    (0xAE, 0x74, 0x71))}
# SNES events Advance changed where the SNES's stay (reviewed with
# tools/event_diff.py, R2a): its staging for the 240x160 screen (object
# moves a tile off, camera and party positions of map loads 1-3 tiles off,
# waits), the manual-fade bit of its battles ($BD bit 7: the SNES staging
# fades in itself), flag $01FE set around scenes, command order, and its
# $A5 battle-with-a-script-on-defeat (the SNES's $E2 + $CD do the same)
KEPT_SNES = (63, 70, 71, 111, 121, 180, 185, 198, 199, 208, 223, 225, 244, 255,
             264, 323, 670, 827, 1090, 1094, 1310, 1711, 1741, 1743, 1827, 1833,
             1842, 1891)
# empty in both games, run by a condition or NPC script (the SNES's own no-ops)
EMPTY_OK = (9, 1336, 1344, 1345, 1352)
EVENTS = 2201                       # 2201-2207 of Advance's table are not scripts
EV_MAP, SCRIPT_OFS, SCRIPT_DATA, CMD_LEN = 0x142C58, 0x3C08D8, 0x3C2B58, 0x144B70
COND_IDX, NPC_IDX = 0x3BAA9C, 0x3BE268
INIT_NPC_SWITCH = 0x141898
NSCRIPTS = 2208

RENAME = {0x05: 0xd0, 0x0e: 0x10, 0x0f: 0x12, 0x10: 0x14, 0x11: 0x16, 0x12: 0x00,
          0x13: 0x01, 0x14: 0x02, 0x15: 0x03, 0x16: 0x04, 0x17: 0x05, 0x18: 0x06,
          0x19: 0x09, 0x1a: 0x0a, 0x1b: 0x0b, 0x1c: 0x0c, 0x1d: 0x70, 0x1e: 0x71,
          0x1f: 0x72, 0x20: 0x73, 0x21: 0x74, 0x22: 0x75, 0x23: 0x76, 0x24: 0x77,
          0x25: 0x78, 0x26: 0x79, 0x28: 0x7b, 0x29: 0x7c, 0x2a: 0x7d, 0x2b: 0x7e,
          0x2d: 0xa0, 0x2e: 0xa1, 0x2f: 0xa2, 0x30: 0xa3, 0x31: 0xa4, 0x32: 0xa5,
          0x3b: 0xac, 0x3c: 0xae, 0x3d: 0xaf, 0x3f: 0xb1, 0x41: 0xb2, 0x42: 0xb3,
          0x43: 0xb4, 0x48: 0xb5, 0x4e: 0xba, 0x55: 0xc0, 0x56: 0xc1, 0x58: 0xc3,
          0x59: 0xc4, 0x5a: 0xc5, 0x5b: 0xc6, 0x5e: 0xad, 0x5f: 0xca, 0x60: 0xcb,
          0x67: 0xdb, 0x6c: 0xe4, 0x6d: 0xe5, 0x6e: 0xe6, 0x71: 0xea, 0x74: 0xf1,
          0x77: 0xff, 0xa0: 0xd6, 0xa3: 0xd9, 0xf3: 0xd2, 0xf9: 0xdc,
          0x33: 0xde, 0x34: 0xdf}      # flags $02xx: Ultimate commands
# Advance object actions ($A6+, operand = object) -> SNES $80+object, action
OBJACT = {0xa6: 0x00, 0xa7: 0x01, 0xa8: 0x02, 0xa9: 0x03, 0xaa: 0x04, 0xab: 0x20,
          0xac: 0xa0, 0xad: 0x21, 0xae: 0x22, 0xaf: 0xa2, 0xb0: 0x24, 0xb1: 0xa4,
          0xb2: 0x26, 0xb3: 0xa6, 0xb4: 0x05, 0xb5: 0x06, 0xb6: 0x07, 0xb7: 0x08,
          0xb8: 0x09, 0xb9: 0x0a, 0xba: 0x0b, 0xbb: 0x0b, 0xbc: 0x0c, 0xbf: 0x0f,
          0xc0: 0x10, 0xc1: 0x11, 0xc2: 0x12, 0xc3: 0x13, 0xc4: 0x16, 0xc5: 0x17,
          0xc6: 0x52, 0xc7: 0x53, 0xc8: 0x54, 0xc9: 0x55, 0xca: 0x56, 0xcb: 0x57,
          0xcc: 0x58, 0xcd: 0x59, 0xce: 0x5a, 0xcf: 0x5b, 0xd0: 0x30, 0xd2: 0x31,
          0xd3: 0x32, 0xd5: 0x34, 0xd6: 0x35, 0xd7: 0x36, 0xd8: 0x37, 0xd9: 0x38,
          0xda: 0x39, 0xdb: 0x3a, 0xdc: 0x3b, 0xdd: 0x3c, 0xde: 0x3d, 0xdf: 0x3e,
          0xe0: 0x3f, 0xe1: 0x40, 0xe2: 0x41, 0xe3: 0x42, 0xe4: 0x43, 0xe5: 0x44,
          0xe6: 0x45, 0xe7: 0x46, 0xe8: 0x47, 0xe9: 0x48, 0xea: 0x49, 0xeb: 0x4a,
          0xec: 0x4c, 0xed: 0x4d, 0xef: 0x4e, 0xf0: 0x4f, 0xf1: 0x50, 0xf7: 0x14,
          0xf8: 0x15}

# give job ($C6, bit number in the job bits, job = b & $F8 | 7 - b & 7):
# Advance's $18 Gladiator, $19 Cannoneer, $1A Oracle, $1B Necromancer ->
# Ultimate jobs 25, 24, 23, 22
JOB_BIT = {0x18: 0x1e, 0x19: 0x1f, 0x1a: 0x10, 0x1b: 0x11}

# SNES command lengths ($F3/$F4 add w x h tile bytes)
SLEN = {o: 1 for o in range(0x80)}
SLEN.update({o: 2 for o in range(0x80, 0xc7)})
SLEN.update({0xba: 3, 0xbb: 3, 0xbc: 3, 0xbd: 3, 0xc7: 2, 0xc8: 3, 0xc9: 3, 0xca: 3,
             0xcb: 3, 0xcd: 3, 0xce: 3, 0xcf: 3, 0xd0: 3, 0xd1: 4, 0xd2: 5, 0xd3: 4,
             0xd4: 4, 0xd5: 4, 0xd6: 4, 0xd7: 4, 0xd8: 3, 0xd9: 3, 0xda: 4, 0xdb: 1,
             0xdc: 2, 0xdd: 4, 0xde: 2, 0xdf: 2, 0xe0: 6, 0xe1: 6, 0xe2: 3, 0xe3: 6,
             0xe4: 1, 0xe5: 1, 0xe6: 1, 0xe7: 1, 0xe8: 3, 0xe9: 2, 0xea: 1, 0xeb: 1,
             0xf0: 3, 0xf1: 2, 0xff: 1})


def u16(b, o):
    return struct.unpack_from("<H", b, o)[0]


def labels(inc):
    out = {}
    for line in open(inc):
        m = re.match(r"\s+_(\d+) := \w+ \+ (\d+)", line)
        if m:
            out[int(m.group(1))] = int(m.group(2))
    return out


def snes_table(name, n):
    data = open(f"src/field/{name}.dat", "rb").read()
    lab = labels(f"include/field/{name}.inc")
    ofs = [lab[i] for i in range(n)] + [len(data)]
    return [data[ofs[i]:ofs[i + 1]] for i in range(n)]


def adv_item(i):
    """Advance item id -> Ultimate's: its $100-$103 are $79-$7C (the Medal of
    Smiting, $103, came out as $03, a Mythril Knife)"""
    return 0x79 + i - 0x100 if 0x100 <= i <= 0x103 else i


def adv_ram(t):
    """a $FA compare (op, address u16 with the mode in bits 14-15, value) in
    the SNES's terms. Advance's address translator (0x08090944) maps
    $1000-$1003 to party member n's job (its character + 1, as the SNES's
    $0501 + $50 n) and numbers the jobs its own way (Necromancer 20, ...;
    tools/gba_jobs.py). Its one use: the monster at the Cloister's door
    (NPC script 960) fights only a party with a Necromancer."""
    if t[0] == 0xf9:
        # the caught monster, two bytes on Advance (+$15): 256 and up is kept in
        # the character's unused bytes $46/$47 here (battle-main.asm, CM_WORD)
        a, v = struct.unpack_from("<HH", t, 1)
        if a in (0x15, 0x65, 0xb5, 0x105) and v >= 256:
            return bytes([0xf9]) + struct.pack("<HH", a + 0x31, v)
        return t
    if t[0] != 0xfa:
        return t
    a = struct.unpack_from("<H", t, 1)[0]
    n = (a & 0x3fff) - 0x1000
    if not 0 <= n < 4:
        return t
    j = t[3]
    j = j if j < 20 else j + 2 if j < 24 else j - 4
    return bytes([0xfa]) + struct.pack("<H", (1 + 0x50 * n) | (a & 0xc000)) + bytes([j])


class Advance:
    def __init__(self, g):
        self.g = g
        self.map = [u16(g, EV_MAP + 2 * e) for e in range(NSCRIPTS)]
        ofs = [struct.unpack_from("<I", g, SCRIPT_OFS + 4 * i)[0] for i in range(NSCRIPTS)]
        ends = sorted(set(ofs))
        self.scripts = []
        for o in ofs:
            nxt = [e for e in ends if e > o]
            self.scripts.append(g[SCRIPT_DATA + o:SCRIPT_DATA + (nxt[0] if nxt else o + 256)])
        self.cmdlen = g[CMD_LEN:CMD_LEN + 256]
        self.s2e = {}
        for e in range(NSCRIPTS):
            if self.map[e]:
                self.s2e.setdefault(self.map[e] - 1, e)

    def offset_table(self, ix):
        n = u16(self.g, ix) // 2
        return [self.g[ix + u16(self.g, ix + 2 * i):ix + u16(self.g, ix + 2 * i + 2)]
                for i in range(n - 1)] + [b""]

    def tokens(self, b):
        # $74 n (the SNES's $F1): a random jump to one of n + 1 options of 4
        # bytes after it, each "call; end" ($61 s $77): the script goes on
        # past those ends (the old man's 16 visions, event 2095)
        out, i, rand_end = [], 0, 0
        while i < len(b):
            o = b[i]
            if o in (0x75, 0x76):
                n = 6 + (b[i + 4] + 1) * (b[i + 5] + 1)
            else:
                n = self.cmdlen[o]
            if not n:
                break
            out.append(b[i:i + n])
            if o == 0x74:
                rand_end = i + 2 + 4 * (b[i + 1] + 1)
            i += n
            if o == 0x77 and i >= rand_end:
                break
        return out


class Translator:
    def __init__(self, adv, dlg_map):
        self.adv = adv
        self.g2s = {0: 0}
        for s, gt in dlg_map:
            self.g2s.setdefault(gt, s)
        self.extra = []              # new dialogue: GBA text ids
        self.unknown = {}

    def dlg(self, t):
        if t not in self.g2s:
            self.g2s[t] = SNES_DLG + len(self.extra)
            self.extra.append(t)
        return self.g2s[t]

    def event(self, script1):
        e = self.adv.s2e.get(script1 - 1)
        if e is None:
            raise ValueError("no event for script")
        return e

    def tiles(self, op, p):
        """$75/$76 (flags, x, y, w-1, h-1, tiles) -> SNES $F3/$F4, split in
        blocks of at most 16 rows"""
        w, h = p[3] + 1, p[4] + 1
        out = b""
        for r in range(0, h, 16):
            rows = min(16, h - r)
            out += bytes([op, p[1] | (p[0] & 0xc0), (p[2] + r) & 0xff,
                          (w - 1) | (rows - 1) << 4]) + p[5 + r * w:5 + (r + rows) * w]
        return out

    def conv(self, tok):
        o, p = tok[0], tok[1:]
        if o in OBJACT and len(tok) == 2:
            return bytes([p[0], OBJACT[o]])
        if o == 0x75:
            return self.tiles(0xf3, p)
        if o == 0x76:
            return self.tiles(0xf4, p)
        if o == 0x5c:                 # dialogue (bit 15: flag kept)
            d = self.dlg(p[0] | (p[1] & 0x7f) << 8)
            return bytes([0xc8, d & 0xff, d >> 8 | p[1] & 0x80])
        if o == 0x72:                 # yes/no question, a script for each answer
            d = self.dlg(p[0] | p[1] << 8)
            y = self.event(p[2] | p[3] << 8)
            n = self.event(p[4] | p[5] << 8)
            return bytes([0xf0, d & 0xff, d >> 8, 0xcd, y & 0xff, y >> 8, 0xff,
                          0xcd, n & 0xff, n >> 8, 0xff])
        if o == 0x73:                 # yes/no question, script on yes
            d = self.dlg(p[0] | p[1] << 8)
            e = self.event(p[2] | p[3] << 8)
            return bytes([0xf0, d & 0xff, d >> 8, 0xcd, e & 0xff, e >> 8, 0xff])
        if o == 0xfb:                 # if dark art n learned, run the script
            e = self.event(p[1] | p[2] << 8)
            return bytes([0xec, p[0], 4, 0xcd, e & 0xff, e >> 8, 0xff])
        if o == 0x5b:                 # give job: Advance's new jobs as Ultimate
            return bytes([0xc6, JOB_BIT.get(p[0], p[0])])    # job bits
        if o == 0x61:
            e = self.event(p[0] | p[1] << 8)
            return bytes([0xcd, e & 0xff, e >> 8])
        if o in (0x65, 0xfc, 0xa1):   # timers: seconds, event
            e = self.event(p[1] | p[2] << 8)
            return bytes([0xd7 if o == 0xa1 else 0xd1, p[0], e & 0xff, e >> 8])
        if o in (0x62, 0x63, 0x64):   # blocks: lengths set by translate()
            return bytes({0x62: [0xce, p[0], 0], 0x63: [0xcf, p[0], 0], 0x64: [0xc7, 0]}[o])
        simple = {
            0x37: lambda: [0xa8, p[0] << 6 | p[1] | p[2]],
            0x38: lambda: [0xa9, p[0] << 6 | p[1] | p[2]],
            0x39: lambda: [0xaa, adv_item(p[0] | p[1] << 8)],
            0x4a: lambda: [0xb7, p[0] | p[1]],
            0x4b: lambda: [0xb7, 0x80 | p[0] | p[1]],
            0x4d: lambda: [0xb9, p[0] | p[1] << 3 | p[2]],
            0x4c: lambda: [0xb8, p[0] | p[1] << 3 | p[2]],
            # battle (map / given background); battles 128-143: b1 bit 7
            # is the SNES's manual fade-in, so b2 carries the high bit
            # (field-main.asm EvBattleIdx_ext)
            0x51: lambda: [0xbd, p[0] & 0x7f, 0xfe if p[0] & 0x80 else 0xff],
            0x52: lambda: [0xbd, p[0] & 0x7f, (0xfe if p[2] == 0xff else p[2] | 0x40)
                          if p[0] & 0x80 else p[2]],
            0x53: lambda: [0xbe, p[0] | p[1] | p[2] << 2 | p[3]],
            0x0a: lambda: [0x80, 0x20 + p[1] + p[2]],
            0x9d: lambda: [0xd3, p[0], p[1] | (p[3] << 6) & 0xc0, p[2]],
            0x69: lambda: [0xe0, p[0], p[1], p[2] << 6 | p[3], p[4], p[5]],
            0x6a: lambda: [0xe1, p[0], p[1], p[2] << 6 | p[3], p[4], p[5]],
            0x6b: lambda: [0xe3, p[0], p[1], p[2] << 6 | p[3], p[4], p[5]],
            0x40: lambda: [0xb1, p[0] + 2],
            0x54: lambda: [0xbf, p[0]],
            0x5d: lambda: [0xc9, p[0] << 4 | p[1], p[3]],
            0x06: lambda: [0xd0, 0x81, p[0] << 4 | p[1]],
            0x07: lambda: [0xd0, 0x82, p[0] << 4 | p[1]],
            0x04: lambda: [0xd0, p[0], p[1] << 4 | p[2]],
            0x08: lambda: [0xd0, 0xf2, 0x00],
            0x09: lambda: [0xd0, 0xf1, 0x00],
            0x01: lambda: [0xd0, 0x1f, 0x00],
            0x00: lambda: [0xd0, 0x1a, 0x00],
            0xa2: lambda: [0xd8, p[0] & 0x3f | (p[3] & 3) << 6, p[1] << 4 | p[2]],
            0x9e: lambda: [0xd4, p[0], p[1] << 4 | p[2], p[3] << 4 | p[4]],
            0x9f: lambda: [0xd5, p[0], p[1] << 4 | p[2], p[3] << 4 | p[4]],
            0xa4: lambda: [0xda, p[2] | p[4], p[0], p[1]],
            0x49: lambda: [0xb6, p[0]],
            # (Advance's sound $B8 is the SNES's system sound $1F)
            0x48: lambda: [0xd0, 0x1f, 0x00] if p[0] == 0xb8 else [0xb5, p[0]],
            0x70: lambda: [0xe9, p[0]],
            0x6f: lambda: [0xe8, p[0], p[2]],
            0x4f: lambda: [0xbb, p[0], p[1]],
            0x66: lambda: [0xd2] + list(p),
            0x2c: lambda: [0x7f],
            0x57: lambda: [0xc2, p[0]],
            0x3e: lambda: [0xb0, p[0]],
            0xfa: lambda: [0xeb],
            0x44: lambda: [0xa4, 0xfe],
            0x45: lambda: [0xa5, 0xfe],
            0x0b: lambda: [0x80, 0x0d],
            0x0c: lambda: [0x80, 0x0e],
            0x0d: lambda: [0x80, 0x0b],
        }
        if o in simple:
            return bytes(simple[o]())
        if 0x7c <= o <= 0x96:
            return bytes([o - 0x5c])
        if 0x97 <= o <= 0x9c:
            return bytes([o - 0x5b])
        if o in RENAME:
            return bytes([RENAME[o]]) + p
        return None

    def script(self, b, where):
        toks = self.adv.tokens(b)
        out = []
        for t in toks:
            try:
                c = self.conv(t)
            except (ValueError, IndexError):
                c = None
            if c is None:
                self.unknown.setdefault(t[0], []).append((where, t.hex()))
                c = b""                       # dropped (report)
            out.append(c)
        # block lengths: Advance gives absolute start/end offsets
        gpos, spos, gp, sp = [], [], 0, 0
        for t, c in zip(toks, out):
            gpos.append(gp); spos.append(sp)
            gp += len(t); sp += len(c)
        g2s = dict(zip(gpos, spos)); g2s[gp] = sp
        for i, t in enumerate(toks):
            if t[0] in (0x62, 0x63, 0x64) and out[i]:
                q = t[1:] if t[0] == 0x64 else t[2:]
                a, z = q[0] | q[1] << 8, q[2] | q[3] << 8
                if a in g2s and z in g2s:
                    out[i] = out[i][:-1] + bytes([(g2s[z] - g2s[a]) & 0xff])
                else:
                    self.unknown.setdefault(t[0], []).append((where, t.hex()))
                    out[i] = b""
        self.hoist_actions(toks, out, gpos)
        res = b"".join(out)
        if not res.endswith(b"\xff"):
            res += b"\xff"
        return res

    @staticmethod
    def hoist_actions(toks, out, gpos):
        """Advance's parallel blocks ($63 -> $CF) mix object actions (jumps)
        with moves: "82 05 82 03 81 05 81 04" (jump and move down, ...). The
        SNES's move command reads every command after a move in a parallel
        block as one more move: an action there runs with the wrong object,
        skips a byte and leaves a return address on the stack (event 2005,
        after Enuo, then ran on into the next events). The SNES's own
        scripts give the jumps first and then a block of moves only
        ("80 05 81 05 c7 04 81 00 80 00"): do the same for a block run once
        whose commands are all object moves and object actions."""
        def kind(c):
            if len(c) == 2 and 0x80 <= c[0] < 0xa0:
                return "move" if c[1] < 5 else "act"
            if len(c) == 1 and c[0] < 5:
                return "move"
            return None
        for i, t in enumerate(toks):
            if t[0] != 0x63 or t[1] != 1 or len(out[i]) != 3:
                continue
            a, z = t[2] | t[3] << 8, t[4] | t[5] << 8
            body = [j for j in range(i + 1, len(toks)) if a <= gpos[j] < z]
            kinds = [kind(out[j]) for j in body]
            if None in kinds or "move" not in kinds or "act" not in kinds:
                continue
            first = kinds.index("move")
            if "act" not in kinds[first:]:
                continue                  # actions already before the moves
            acts = [out[j] for j, k in zip(body, kinds) if k == "act"]
            moves = [out[j] for j, k in zip(body, kinds) if k == "move"]
            n = sum(len(m) for m in moves)
            out[i] = b"".join(acts) + bytes([0xcf, 1, n])
            for j, m in zip(body, [b""] * len(acts) + moves):
                out[j] = m

    def conditions(self, b, where):
        """the SNES's condition language plus $F3/$F4 (flags $02xx) and $F2.
        Advance's $F2 lo hi (0x0AB8BC) passes if bit lo of a 256-bit array
        of the save data is set: with hi bit 0 the spells learned (the
        array the magic shops set, 0x0FF360), else another one that no
        condition uses. Its one use (condition 742, the Cloister's door:
        $F2 $F3 $81) asks for the first Dark Art, which the fight before
        the door teaches a necromancer's final blow. Ultimate keeps the
        Dark Arts in bits of their own, so it becomes $F2 n (2 bytes): Dark
        Art n learned (field-main.asm UltCond)"""
        size = {0xfe: 2, 0xfd: 2, 0xfc: 2, 0xfb: 2, 0xfa: 4, 0xf9: 5, 0xf8: 4,
                0xf7: 2, 0xf6: 1, 0xf5: 4, 0xf4: 2, 0xf3: 2, 0xf2: 3, 0xff: 3}
        out, i = b"", 0
        while i < len(b):
            n = size.get(b[i])
            if n is None:
                self.unknown.setdefault(b[i], []).append((where, b[i:].hex()))
                break
            if b[i] == 0xf2:
                if b[i + 2] & 1 and 0xf3 <= b[i + 1] <= 0xfc:
                    out += bytes([0xf2, b[i + 1] - 0xf3])
                else:
                    self.unknown.setdefault(0xf2, []).append((where, b[i:i + n].hex()))
            else:
                out += adv_ram(b[i:i + n])
            i += n
        return out

    def npc_script(self, b, where):
        """conditions, $FF event..., $F0, then u16 GBA text ids"""
        size = {0xfe: 2, 0xfd: 2, 0xfc: 2, 0xfb: 2, 0xfa: 4, 0xf9: 5, 0xf8: 4,
                0xf7: 2, 0xf6: 1, 0xf5: 4, 0xf4: 2, 0xf3: 2, 0xff: 3}
        i, head = 0, b""
        while i < len(b) and b[i] != 0xf0:
            if b[i] not in size:
                self.unknown.setdefault(b[i], []).append((where, b[i:].hex()))
                return b"\xf0"
            head += adv_ram(b[i:i + size[b[i]]])
            i += size[b[i]]
        head, tail = head + b[i:i + 1], b[i + 1:]
        # bit 15 of an entry is a flag of the entry (as in the SNES's lists),
        # not part of the text id
        texts = b"".join(struct.pack("<H", self.dlg(u16(tail, k) & 0x7fff)
                                     | (u16(tail, k) & 0x8000))
                         for k in range(0, len(tail) - 1, 2))
        return head + texts


def write_table(outdir, name, scope, recs, header):
    open(os.path.join(outdir, f"{name}_u.dat"), "wb").write(b"".join(recs))
    lines = header + [f"        ARRAY_LENGTH = {len(recs)}", ""]
    ofs = 0
    for i, r in enumerate(recs):
        lines.append(f"        _{i} := {scope} + {ofs}")
        ofs += len(r)
    return lines + [".endscope", ""]


def inc_header(name):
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


def main():
    g = open(sys.argv[1], "rb").read()
    outdir = sys.argv[2]
    report = sys.argv[3] if len(sys.argv) > 3 else None
    os.makedirs(outdir, exist_ok=True)
    adv = Advance(g)
    dlg_map = []
    for line in open("assets/dlg_map.txt"):
        if not line.startswith("#"):
            p = line.split()
            dlg_map.append((int(p[0]), int(p[1])))
    tr = Translator(adv, dlg_map)

    events = snes_table("event_script", SNES_EVENTS)
    for e in ADV_EVENTS:
        events[e] = tr.script(adv.scripts[adv.map[e] - 1], f"event {e}")
    for e, (at, ins) in EVENT_PATCHES.items():
        i = events[e].index(at)
        events[e] = events[e][:i] + ins + events[e][i:]
    for e, waits in EVENT_WAITS.items():
        b = bytearray(events[e])
        for at, old, new in waits:
            assert b[at] == old, (e, hex(at), hex(b[at]))
            b[at] = new
        events[e] = bytes(b)
    for e in range(SNES_EVENTS, EVENTS):
        v = adv.map[e]
        events.append(tr.script(adv.scripts[v - 1], f"event {e}") if v else b"\xff")
    for e, (old, new) in EVENT_ORDER.items():
        assert events[e].count(old) == 1, e
        events[e] = events[e].replace(old, new)
    # all of Advance's conditions: it changed two of the SNES's (90, 688:
    # the ways into its new areas), the others are the same bytes
    conds = [tr.conditions(b, f"condition {i}")
             for i, b in enumerate(adv.offset_table(COND_IDX))]
    advn = adv.offset_table(NPC_IDX)
    npcs = snes_table("npc_script", SNES_NPCS)
    for i in range(SNES_NPCS):        # Advance's edits to SNES NPC scripts
        a = tr.npc_script(advn[i], f"npc {i}")
        if a != npcs[i]:
            npcs[i] = a
    npcs += [tr.npc_script(b, f"npc {SNES_NPCS + i}")
             for i, b in enumerate(advn[SNES_NPCS:])]
    # no trigger, NPC or call may run an empty event
    empty = {e for e, b in enumerate(events) if b == b"\xff"}
    refs = set()
    for b in conds + npcs:
        i = 0
        while True:
            i = b.find(b"\xff", i)
            if i < 0 or i + 2 >= len(b):
                break
            refs.add(b[i + 1] | b[i + 2] << 8)
            i += 3
    bad = sorted((refs & empty) - {0} - set(EMPTY_OK))
    if bad:
        print(f"gba_events: warning: empty events run by a condition or NPC: {bad}")

    lines = ["; generated by tools/gba_events.py: Advance's events, conditions and",
             "; NPC scripts after the SNES's", ".list off",
             ".ifndef FIELD_EVENT_U_INC", "FIELD_EVENT_U_INC = 1", "",
             ".global EventScript, EventScriptPtrs, EventCond, EventCondPtrs",
             ".global NPCScript, NPCScriptPtrs", ""]
    lines += write_table(outdir, "event_script", "EventScript", events, inc_header("event_script"))
    lines += write_table(outdir, "event_cond", "EventCond", conds, inc_header("event_cond"))
    lines += write_table(outdir, "npc_script", "NPCScript", npcs, inc_header("npc_script"))
    lines += [".endif", ".list on", ""]
    open(os.path.join(outdir, "field_event_u.inc"), "w").write("\n".join(lines))
    snes_sw = open("src/field/init_npc_switch.dat", "rb").read()
    sw = g[INIT_NPC_SWITCH:INIT_NPC_SWITCH + len(snes_sw)]
    assert sw[:117] == snes_sw[:117]
    open(os.path.join(outdir, "init_npc_switch_u.dat"), "wb").write(sw)
    open(os.path.join(outdir, "dlg_extra.txt"), "w").write(
        "".join(f"{t}\n" for t in tr.extra))
    if report:
        with open(report, "w") as f:
            f.write(f"events {len(events)}, conditions {len(conds)}, npc scripts "
                    f"{len(npcs)}, new dialogue {len(tr.extra)}\n")
            for op, l in sorted(tr.unknown.items()):
                f.write(f"dropped ${op:02X} x{len(l)}: " +
                        ", ".join(f"{w} {h}" for w, h in l[:6]) + "\n")
    print(f"gba_events: {len(events)} events, {len(conds)} conditions, "
          f"{len(npcs)} npc scripts, {len(tr.extra)} new dialogue, "
          f"{sum(len(v) for v in tr.unknown.values())} commands dropped")


if __name__ == "__main__":
    main()
