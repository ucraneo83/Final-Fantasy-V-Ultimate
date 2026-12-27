#!/usr/bin/env python3
"""Advance's own opening for the Ultimate build (src/ex/intro_u.asm): "Square
Enix presents" over the world map, the crystal room, the four crystals, seven
scenes on the game's maps, the meteor: 107 seconds, wordless but for five
captions, before the title at power-on.

usage: gba_intro.py <gba rom> <outdir>   -> intro_u.inc, intro_*.bin

tools/gba_intro.json says what is where and when (numbers only, measured on
Advance frame by frame; its clock starts at the film's first frame). Pictures,
maps, colours and captions come from the user's own ROMs, here: the scenes are
SNES maps (src/field, src/gfx) in Advance's night colours (0x3E4838, seven
palettes of 0x108 bytes), the characters SNES map sprites. The star field's
layout is our own: Advance's star pictures, strewn at random.

The SNES shows 256 x 224 of what Advance shows 240 x 160 of: 8 pixels more on
each side, 32 above and below.

All is worked out here; ex/intro_u.asm only carries it out: every part is a
list of commands,
  $00               the part's end
  $01-$7f           that many frames go by
  $80 a n (5 n)     sprites from a on: x, y, tile, attributes, x bit 8 | size
  $81 l3 v2 n2      graphics to vram (in the vertical blank; at once while the
                    screen is off); v + $8000: to its high bytes only
  $82 r v2          scroll register $210d + r
  $83 t             the colours through brightness table t
  $84 a n (2 n)     colours as they are
  $85 r b           register $21rr
  $86 b             brightness ($80: screen off, at once)
  $87 b / $88 b     song (it takes a while to load) / sound
  $89 a n           n colours from a turn by one place
  $8a l3 a n        the part's own colours, n from a on
  $8b a2 h2 v2      mode 7: scale, place
  $8c x2            the stars, scrolled to x
  $8d l3            hdma channels: r b l3 each, $ff ends; the last of them on
  $8e a n           sprites a.. off
  $8f n (t2 x2 y2)  groups of big sprites from the first on, the other sprites
                    off; t: how many, (dx, dy, tile, attributes) each
  $90 v2 n2         n bytes of vram empty
  $91 t             the song fades out: t / 16 is how long
"""
import json
import math
import os
import random
import struct
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gba_font  # noqa: E402
import gba_text  # noqa: E402
from gba_miss import lz77  # noqa: E402

F, G = "src/field/", "src/gfx/"
LEFT, TOP = 8, 32
SCENE_PAL = 0x3E4840                    # colours, 0x108 apart
WORLD_PAL = SCENE_PAL + 6 * 0x108
WORLD_GFX = 0x272CF0                    # Advance drew the grass and the sea anew
SEA_PAL = 0x13C9CA                      # .. in its own colours: 48-54
SEA = (98, 99, 114, 115)                # its tiles; when each of its lines moves on, of 16 frames
SEA_ORDER = (0, 10, 2, 12, 5, 13, 7, 15, 9, 1, 11, 4, 13, 6, 14, 8)
ACTOR_PAL = {14: 0x315F2E, 7: 0x315F4E, 15: 0x315F4E, 8: 0x315F76, 12: 0x315F76, 9: 0x315F96}   # from colour 1
CRYSTAL, CRYSTAL_PAL = 0x31745C, 0x3181C4
SPARK, SPARK_PAL = 0x318410, 0x318918
STARS, STAR_PAL = 0x2F592C, 0x2FB148
PRESENTS, PRESENTS_PAL = 0x263340, 0x263320
CAPTIONS = 5544
SONG, SONG_AT, SILENCE = 0x28, 32, (6190, 0x78)    # when it begins, and fades out
STEP = 1.09                             # the crystals' sizes
BUDGET = 2048                           # bytes a frame
# room in the segments intro_0, intro_1, .. (cfg/ff5-ult.cfg: what other banks have left)
BANKS = (0xFA00, 0xEB00, 0xCC00, 0xAA00, 0x8300, 0x6A00, 0x6A00, 0x6800, 0x5500, 0x4600)
LIST_MAX = 0x7000


def rd(p):
    return open(p, "rb").read()


def rgb(c):
    c = np.asarray(c).astype(int)
    return np.stack([c & 31, c >> 5 & 31, c >> 10 & 31], -1)


def words(c):
    c = np.asarray(c).astype(int).reshape(-1, 3)
    return (c[:, 0] | c[:, 1] << 5 | c[:, 2] << 10).astype("<u2").tobytes()


def planar(px, bpp=4):
    """8 x 8 -> a tile"""
    out = bytearray()
    for p in range(0, bpp, 2):
        for row in px:
            for q in (p, p + 1):
                out.append(sum((int(v) >> q & 1) << 7 - i for i, v in enumerate(row)))
    return bytes(out)


def cells4(b):
    """Advance's 4 bit tiles"""
    a = np.frombuffer(bytes(b[:len(b) // 32 * 32]), np.uint8).reshape(-1, 8, 4)
    return np.stack([a & 15, a >> 4], -1).reshape(-1, 8, 8)


def snes4(b):
    a = np.frombuffer(b[:len(b) // 32 * 32], np.uint8).reshape(-1, 2, 8, 2)
    v = np.zeros((len(a), 8, 8), np.uint8)
    for p in (0, 1):
        for k in (0, 1):
            v |= np.unpackbits(a[:, p, :, k, None], axis=2) << (2 * p + k)
    return v


def files(d):
    return [rd(os.path.join(d, f)) for f in sorted(os.listdir(d)) if not f.endswith((".lz", ".cmp"))]


class Data:
    """what the player reads, in banks; the parts' lists"""

    def __init__(self):
        self.blobs = {}

    def blob(self, data):
        data = bytes(data)
        self.blobs.setdefault(data, "IU_%d" % len(self.blobs))
        return self.blobs[data]


class Part:
    """a part's commands by frame"""

    def __init__(self, data, start, end):
        self.data, self.start, self.end, self.ev = data, start, end, {}

    def add(self, f, *op, last=False):
        assert self.start <= f <= self.end, (f, self.start, self.end)
        self.ev.setdefault(f, ([], []))[last].append(op)

    def dma(self, f, vram, d):
        for i in range(0, len(d), 0x4000):
            self.add(f, "dma", self.data.blob(d[i:i + 0x4000]), vram + i // 2, len(d[i:i + 0x4000]))

    def rows(self, f, vram, m):
        """a map 32 cells wide: only the rows with something in them (the rest: cleared before)"""
        r = np.nonzero(m.any(1))[0]
        for q in np.split(r, np.nonzero(np.diff(r) > 1)[0] + 1):
            if len(q):
                self.dma(f, vram + 32 * int(q[0]), m[q[0]:q[-1] + 1].astype("<u2").tobytes())

    def reg(self, f, r, *v):
        for b in v:
            self.add(f, "b", 0x85, r, b)

    def scroll(self, f, r, v):
        self.add(f, "b", 0x82, r, v & 255, v >> 8 & 255)

    def lists(self, name):
        """-> [(name, lines, bytes)]: more than one if it is long"""
        out, L, at, size, groups = [], [name + ":"], self.start, 0, {}

        def close():
            L.append("        .byte   0")
            n = size + 1
            for t, q in groups.items():
                L.extend([q + ":", "        .byte   " + ",".join("%d" % (v & 255) for v in (len(t),) + sum(t, ()))])
                n += 1 + 4 * len(t)
            out.append((L[0][:-1], L, n))
        for f in sorted(self.ev):
            if size + sum(1 + 4 * len(t) for t in groups) > LIST_MAX:
                close()
                L, size, groups = ["%s_%d:" % (name, len(out))], 0, {}
            while at < f:
                n = min(127, f - at)
                L.append("        .byte   %d" % n)
                at, size = at + n, size + 1
            for op in self.ev[f][0] + self.ev[f][1]:
                if op[0] == "b":
                    for i in range(1, len(op), 24):
                        L.append("        .byte   " + ",".join("%d" % v for v in op[i:i + 24]))
                    size += len(op) - 1
                elif op[0] == "dma":
                    L += ["        .byte   $81", "        .faraddr %s" % op[1], "        .word   %d,%d" % op[2:]]
                    size += 8
                elif op[0] == "pal":
                    L += ["        .byte   $8a", "        .faraddr %s" % op[1], "        .byte   %d,%d" % op[2:]]
                    size += 6
                elif op[0] == "groups":
                    L.append("        .byte   $8f,%d" % len(op[1]))
                    size += 2 + 6 * len(op[1])
                    for t, x, y in op[1]:
                        n = groups.setdefault(t, "%s_g%d" % (L[0][:-1], len(groups)))
                        L.append("        .word   .loword(%s),%d,%d" % (n, x & 0xFFFF, y & 0xFFFF))
                elif op[0] == "hdma":
                    L += ["        .byte   $8d", "        .faraddr %s" % op[1]]
                    size += 4
        while at < self.end:
            n = min(127, self.end - at)
            L.append("        .byte   %d" % n)
            at, size = at + n, size + 1
        close()
        return out


class Sheet:
    """the sprites' tiles: two tables of 16 x 16, big (2 x 2) and small ones"""

    def __init__(self):
        self.vram, self.big, self.small = [None] * 512, {}, {}

    def put(self, px):
        k = px.tobytes()
        if px.shape == (16, 16):
            if k not in self.big:
                t = next(t for t in range(0, 512, 2) if not t >> 4 & 1 and all(
                    self.vram[t + d] is None for d in (0, 1, 16, 17)))
                for d, y, x in ((0, 0, 0), (1, 0, 8), (16, 8, 0), (17, 8, 8)):
                    self.vram[t + d] = planar(px[y:y + 8, x:x + 8])
                self.big[k] = t
            return self.big[k]
        if k not in self.small:
            t = next(t for t in range(512) if self.vram[t] is None)
            self.vram[t] = planar(px)
            self.small[k] = t
        return self.small[k]

    def bytes(self):
        n = max((i for i, v in enumerate(self.vram) if v), default=-1) + 1
        return b"".join(v or bytes(32) for v in self.vram[:n])


def spr(x, y, tile, pal, prio=3, flip=0, big=0):
    """a sprite, or nothing if it is off the screen"""
    n = 16 if big else 8
    if x <= -n or x >= 256 or y <= -n or y >= 224:
        return b""
    return bytes([x & 255, y & 255, tile & 255, tile >> 8 | pal << 1 | prio << 4 | flip << 6, (x < 0) | big << 1])


def sprites(first, L, room):
    """a list of them -> commands (what is left of the room: off)"""
    L = [s for s in L if s]
    assert len(L) <= room, (len(L), room)
    out = [("b", 0x80, first, len(L), *b"".join(L))] if L else []
    if len(L) < room:
        out.append(("b", 0x8E, first + len(L), room - len(L)))
    return out


# --- a field map as the SNES has it

class Map:
    def __init__(self, n):
        r = rd(F + "map_prop/map_prop_%04x.dat" % n)
        v = int.from_bytes(r[12:16], "little")
        self.lay = (v & 1023, v >> 10 & 1023, v >> 20 & 1023)
        sets, ts = (r[9] & 63, (r[9] | r[10] << 8) >> 6 & 63, (r[10] | r[11] << 8) >> 4 & 63), r[8]
        gfx = files(G + "map_gfx")
        at = np.cumsum([0] + [len(x) for x in gfx])
        whole = b"".join(gfx)
        self.tiles = bytearray(b"".join(whole[at[s]:at[s] + 0x2000].ljust(0x2000, b"\0") for s in sets))
        bg3 = files(G + "map_bg3_gfx")
        at = np.cumsum([0] + [len(x) for x in bg3])
        n3 = (r[10] | r[11] << 8) >> 10
        self.tiles3 = bytearray(b"".join(bg3)[at[n3]:at[n3] + 0x1000].ljust(0x1000, b"\0"))
        if not r[4] & 0x80:                             # the moving tiles, their first picture
            prop, mv = rd(F + "map_anim_prop.dat")[36 * ts:36 * ts + 36], rd(G + "map_anim.4bpp")
            for i in range(12):
                o = struct.unpack_from("<H", prop, 12 + 2 * i)[0] - 0x9B00     # ($df9b00: MapAnimGfx)
                if o < 0:
                    continue
                if i < 8:
                    self.tiles[0x5C00 + 0x80 * i:0x5C80 + 0x80 * i] = mv[o:o + 0x80].ljust(0x80, b"\0")
                else:
                    self.tiles3[0xF00 + 0x40 * (i - 8):0xF40 + 0x40 * (i - 8)] = mv[o:o + 0x40].ljust(0x40, b"\0")
        prop, mv = rd(F + "map_anim_prop.dat")[36 * ts:36 * ts + 36], rd(G + "map_anim.4bpp")
        at0 = [struct.unpack_from("<H", prop, 12 + 2 * i)[0] - 0x9B00 for i in range(8)]
        self.moving = lambda i, k: mv[at0[i] + 0x80 * k:at0[i] + 0x80 * k + 0x80]    # picture k of moving tiles i
        self.set = np.frombuffer(rd(F + "map_tileset/map_tileset_%04x.dat" % ts), "<u2").reshape(4, 256)

    def cells(self, k):
        t = np.frombuffer(rd(F + "sub_tilemap/sub_tilemap_%04x.dat" % (self.lay[k] - 1))[:4096], np.uint8).reshape(64, 64)
        d, out = self.set[:, t], np.zeros((128, 128), int)
        out[::2, ::2], out[::2, 1::2], out[1::2, ::2], out[1::2, 1::2] = d
        return out


# --- captions

class Font:
    def __init__(self, g):
        _, self.glyphs = gba_font.read_font(g, gba_font.DLG_FONT)
        self.g, self.at = g, gba_text.strings(g)

    def caption(self, i):
        """-> pages of lines of codes"""
        pages, line = [[]], []
        for c in list(gba_text.codes(self.g, self.at[CAPTIONS + i])) + [0x8E]:
            if c in (0x8E, 0xB7):
                if line:
                    pages[-1].append(line)
                line = []
                if c == 0xB7:
                    pages.append([])
            else:
                line.append(c)
        return pages

    def draw(self, lines, colours=(1, 2)):
        """the lines on the SNES's screen, each in the middle, 16 apart round line 79"""
        px = np.zeros((224, 256), np.uint8)
        for n, line in enumerate(lines):
            w = sum(self.glyphs[c][0] for c in line)
            x, y = LEFT + (240 - w) // 2, TOP + CAPTION_Y[len(lines)] + CAPTION_PITCH * n
            for c in line:
                cw, rows = self.glyphs[c]
                for r, row in enumerate(rows):
                    for k, v in enumerate(row):
                        if v and x + k < 256:
                            px[y + r, x + k] = colours[0] if v == 1 else colours[1]
                x += cw
        return px


CAPTION_PITCH = 20
CAPTION_Y = {1: 73, 2: 63, 4: 43}


def picture(px, bpp, base=0, attr=0):
    """a screen of pixels -> tiles and map"""
    order, m = [bytes(8 * bpp)], np.zeros((32, 32), int)
    for y in range(28):
        for x in range(32):
            c = px[8 * y:8 * y + 8, 8 * x:8 * x + 8]
            if c.any():
                b = planar(c, bpp)
                if b not in order:
                    order.append(b)
                m[y, x] = order.index(b) + base | attr
    return b"".join(order), m.astype("<u2").tobytes()


def text_sprites(px, sheet, pal):
    """a screen of pixels -> sprites of 16 x 16"""
    out, ys = [], np.nonzero(px.any(1))[0]
    rows, y = [], None
    for v in ys:                                        # bands of lines
        if y is None or v >= y + 16:
            y = int(v)
            rows.append(y)
    for y in rows:
        band = np.pad(px[y:y + 16], ((0, max(0, y + 16 - 224)), (0, 16)))
        x = int(np.nonzero(band.any(0))[0][0])
        end = int(np.nonzero(band.any(0))[0][-1])
        while x <= end:
            c = band[:, x:x + 16]
            if c.any():
                out.append(spr(x, y, sheet.put(c), pal, big=1))
            x += 16
    return out


# --- the parts

class Film:
    def __init__(self, g):
        self.g, self.data, self.font = g, Data(), Font(g)
        self.doc = json.load(open(os.path.join(HERE, "gba_intro.json")))
        self.tables = [[c * k // 32 for c in range(32)] for k in range(33)] + self.doc["luts"]
        self.people = snes4(rd(G + "map_sprite.4bpp"))

    def pal(self, o, n):
        return np.frombuffer(self.g[o:o + 2 * n], "<u2").astype(int)

    def off(self, p, f):
        """a part begins: screen off, nothing left of the last one"""
        p.add(f, "b", 0x86, 0x80)
        p.add(f, "b", 0x8D, 0, 0, 0)
        p.add(f, "b", 0x8E, 0, 128)
        p.reg(f, 0x30, 0)
        p.reg(f, 0x31, 0)
        p.reg(f, 0x2D, 0)

    def text_off(self, f):
        """when the caption of frame f is gone"""
        return next(g for g, k in self.doc["text"] if g > f and not k)

    def text_steps(self, p, a, b, index, back=(0, 0, 0)):
        """the caption shown between a and b gets its strength"""
        back = np.array(back, float)
        now, steps = 0, dict((f, k) for f, k in self.doc["text"] if a <= f <= b)
        for f in range(a, b + 1):                       # (again after the map's colours: they cover all)
            if f in steps or now and any(o[1] == 0x83 for o in p.ev.get(f, ([],))[0] if o[0] == "b"):
                now = k = steps.get(f, now)
                c = [np.rint(back + (np.array(v) - back) * k / 16) for v in ((31, 31, 31), (0, 0, 0))]
                p.add(f, "b", 0x84, index, 2, *words(c), last=True)

    def scene(self, s, caption=None, end=None):
        p = Part(self.data, s["start"], end)
        f0, m = s["start"], Map(s["map"])
        self.off(p, f0)
        p.reg(f0, 0x05, 0x09 if caption is not None else 0x01)
        cam = [c if m.lay[k] else None for k, c in enumerate(s["cam"][-1][1])]
        if s["name"] == "crystal":
            s["cam"] = [[f, [c[1], None, None]] for f, c in s["cam"]]
            cam = s["cam"][-1][1]
        clouds = s["name"] == "flight"
        by3 = caption is not None and cam[2] is None    # the caption on the free layer
        mv, kept = s.get("moving"), bytearray(32)
        if mv:                                          # tiles that move: together, tiles 1-4
            kept += m.moving(mv[0], 0)
            now = 0
            for f in range(f0 + 1, s["end"]):
                k = (mv[3] + (f - f0) * mv[1]) % (16 * mv[2]) >> 4
                if k != now:
                    p.dma(f, 0x10, m.moving(mv[0], k))
                    now = k
        packs = [(kept, {}, m.tiles, 32, 0x0000), (bytearray(16), {}, m.tiles3, 16, 0x4000)]
        at = {0: 0x3000, 1: 0x3800, 2: 0x4800}
        p.add(f0, "b", 0x90, 0, 0x30, 0, 0x20)          # the maps: empty
        p.add(f0, "b", 0x90, 0, 0x48, 0, 0x20)
        first = next(c for f, c in s["cam"] if f - s["start"] >= (5 if len(s["cam"]) > 1 else 0))
        for k in range(3):
            if cam[k] is None:
                continue
            c, tall = m.cells(k), np.zeros((64, 64), int)
            xs = [v[k][0] for f, v in s["cam"] if v[1 if k == 1 else k] is not None and v[k] is not None]
            if clouds:                                  # (the first frames are the last part's)
                xs = [v[k][0] for f, v in s["cam"] if f >= f0 + 5]
            ys = [v[k][1] for f, v in s["cam"] if f >= f0 + (5 if clouds else 0)]
            ys = [y - 1024 if y > 700 and min(ys) < 300 else y for y in ys]
            if k == 2 and clouds:                       # (Advance's layer: 32 rows, over and over)
                c, ys = np.tile(c[:32, :64], (4, 2)), [0, 512]
            for cy in range((min(ys) - TOP) // 8, (max(ys) - TOP + 224) // 8 + 1):
                for cx in range((min(xs) - LEFT) // 8, (max(xs) - LEFT + 255) // 8 + 1):
                    e = int(c[cy % 128, cx % 128])      # only the tiles that are seen
                    out, number, tiles, size, _ = packs[k == 2]
                    t = bytes(tiles[size * (e & 1023):size * (e & 1023) + size])
                    if mv and k < 2 and (e & 1023) - 0x2E0 - 4 * mv[0] in range(4):
                        tall[cy % 64, cx % 64] = e & 0xFC00 | (e & 1023) - 0x2E0 - 4 * mv[0] + 1
                        continue
                    if not any(t):
                        e = 0
                    elif t not in number:
                        number[t] = len(out) // size
                        out += t
                    tall[cy % 64, cx % 64] = e and e & 0xFC00 | number[t]
            if k < 2:
                assert (min(xs) - LEFT) % 8 == 0 and min(xs) == max(xs)
                x0 = (min(xs) - LEFT) // 8 % 64
                part = np.zeros((64, 32), int)
                for cx in range(32):
                    part[:, (x0 + cx) % 32] = tall[:, (x0 + cx) % 64]
                p.rows(f0, at[k], part)
            else:
                for i in range(4):
                    p.rows(f0, at[k] + 0x400 * i, tall[i // 2 * 32:i // 2 * 32 + 32, i % 2 * 32:i % 2 * 32 + 32])
        for out, _, _, size, v in packs[:1 if by3 else 2]:
            assert len(out) <= 1024 * size and v + len(out) // 2 <= (0x3000 if size == 32 else 0x4800)
            p.dma(f0, v, bytes(out))
        p.reg(f0, 0x07, 0x32)                           # 32 x 64 each
        p.reg(f0, 0x08, 0x3A)
        p.reg(f0, 0x09, 0x48 if by3 else 0x4B)
        p.reg(f0, 0x0B, 0x00)
        p.reg(f0, 0x0C, 0x04)
        on = sum(1 << k for k in range(3) if cam[k] is not None)
        if clouds:
            p.reg(f0, 0x2C, 0x13)
            p.reg(f0, 0x2D, 0x04)
            p.reg(f0, 0x30, 0x02)
            p.reg(f0, 0x31, 0x73)                       # (the characters too: sprite palettes 4-7 only)
        else:
            p.reg(f0, 0x2C, on | 0x10)
        p.reg(f0, 0x01, 0x03)
        # who is there
        sheet, rows = Sheet(), {}
        used = sorted({q[5] for f, L in s["sprites"] for q in L})
        for r in used:
            rows[r] = len(rows) + (4 if clouds else 0)
        base = np.zeros((256, 3), int)
        base[:128] = rgb(self.pal(s["pal"], 128))
        for r in range(8):
            if r or not clouds:
                base[16 * r] = 0
        for r, k in rows.items():
            base[128 + 16 * k + 1:128 + 16 * k + 16] = rgb(self.pal(ACTOR_PAL[r], 15))
        lists = []
        for f, L in s["sprites"]:
            out = []
            for x, y, big, t, fl, r, pr in L:
                px = self.people[t:t + 4].reshape(2, 2, 8, 8).swapaxes(1, 2).reshape(16, 16) if big else self.people[t]
                # (Advance's priority 2: parts of the map cover them, the bed, the rigging)
                out.append(spr(x + LEFT, y + TOP, sheet.put(px), rows[r], 2 if pr == 2 else 3, fl, big))
            lists.append((f, [q for q in out if q]))
        text = []
        if caption is not None:
            lines = self.font.caption(caption)[0]
            if by3:
                base[4:8] = 0
                t, mp = picture(self.font.draw(lines), 2, 0, 0x2400)
                p.dma(f0, 0x4000, t)
                p.dma(f0, 0x4800, mp)
                p.scroll(f0, 4, 0)
                p.scroll(f0, 5, -1)
                index = 5
                shown = [f for f, k in self.doc["text"] if f0 <= f <= end and k]
                p.reg(shown[0], 0x2C, on | 0x14)        # (no black letters before and after)
                p.reg(self.text_off(shown[-1]), 0x2C, on | 0x10)
            else:
                text = text_sprites(self.font.draw(lines), sheet, 7)
                index = 128 + 16 * 7 + 1
        room = max(len(q) for _, q in lists)
        base[0] = 0
        p.add(f0, "pal", self.data.blob(words(base)), 0, 0)
        p.dma(f0, 0x6000, sheet.bytes())
        before = [None] * room
        for f, q in lists:                              # (only those that changed)
            now, i = q + [b""] * (room - len(q)), 0
            while i < room and f <= end:
                if now[i] == before[i]:
                    i += 1
                    continue
                n = i
                while n < room and now[n] != before[n] and bool(now[n]) == bool(now[i]):
                    n += 1
                p.add(max(f, f0), "b", *((0x80, 32 + i, n - i, *b"".join(now[i:n])) if now[i] else (0x8E, 32 + i, n - i)))
                i = n
            before = now
        if text:
            for op in sprites(0, text, len(text)):
                shown = [f for f, k in self.doc["text"] if f0 <= f <= end and k]
                p.add(shown[0], *op)
                p.add(self.text_off(shown[-1]), "b", 0x8E, 0, len(text))
        # the cameras
        last = {}
        for i, (f, v) in enumerate(s["cam"]):
            if clouds and f < f0 + 5:
                continue
            if clouds and f > s["end"]:
                break
            for k in range(3):
                if v[k] is None:
                    continue
                for r, z in ((2 * k, v[k][0] - LEFT), (2 * k + 1, v[k][1] - TOP - 1)):
                    if last.get(r) != z:
                        p.scroll(f0 if not last.get(r) else f, r, z)
                        last[r] = z
        # light
        p.add(f0, "b", 0x83, 0)
        cyc = s.get("cycle")
        if cyc:
            for f in range(cyc[2], s["end"], cyc[3]):
                p.add(f, "b", 0x89, cyc[0], cyc[1])
        fade = dict(s["fade"])
        k = 0
        turns = set(range(cyc[2], s["end"], cyc[3])) if cyc else set()
        for f in range(f0, s["end"] + 1):
            if f in fade or f in turns:
                k = fade.get(f, k)
                p.add(f, "b", 0x83, k)
        if caption is not None:
            self.text_steps(p, f0, end, index, (2, 2, 3))
        p.add(f0, "b", 0x86, 0x0F, last=True)
        return p

    def world(self, end):
        """the world map from above, "Square Enix presents" """
        d = self.doc["world"]
        p = Part(self.data, 0, end)
        self.off(p, 0)
        w = np.frombuffer(rd(F + "world_tilemap/world_tilemap_0.dat"), np.uint8)[:65536].reshape(256, 256)
        ts = np.frombuffer(rd(F + "world_tileset/bartz_world.dat"), np.uint8).reshape(4, 192)
        px = np.frombuffer(bytes(lz77(self.g, WORLD_GFX))[8:], np.uint8)[:16384].reshape(256, 64)
        tiles = px.reshape(256, 8, 8)
        sea = np.block([[tiles[SEA[0]], tiles[SEA[1]]], [tiles[SEA[2]], tiles[SEA[3]]]])
        x0, y0 = d["x"] - 512, d["y"]                   # the plane's corner in the world
        assert x0 % 16 == 0 and y0 % 16 == 0
        t = w[y0 // 16:y0 // 16 + 64, x0 // 16:x0 // 16 + 64]
        m = np.zeros((128, 128), np.uint8)
        for i in range(4):
            m[i >> 1::2, i & 1::2] = ts[i, np.minimum(t, 191)]
        m[:29], m[100:] = m[64, 64], m[64, 64]          # (never seen)
        used, m = np.unique(m, return_inverse=True)     # its tiles, one after the other
        m, px = m.reshape(128, 128).astype(np.uint8), px[used]
        v = np.zeros((16384, 2), np.uint8)
        v[:, 0], v[:px.size, 1] = m.reshape(-1), px.reshape(-1)
        lines = self.data.blob(np.concatenate([sea, sea], 1).tobytes())     # (each twice: a turn is another start)
        for f in range(max(0, 600 - d["zero"]), end):
            for y in range(16):
                if (f + d["zero"] - 600) % 16 == SEA_ORDER[y]:
                    k = ((f + d["zero"] - 600) // 16 + 1) % 16
                    for i in (0, 1):
                        at = int(np.nonzero(used == SEA[2 * (y // 8) + i])[0][0])
                        p.add(f, "dma", "%s+%d" % (lines, 32 * y + 16 - k + 8 * i), 0x8000 | 64 * at + y % 8 * 8, 8)
        n = max(100 * 128, px.size)
        p.dma(0, 0x0000, v[:n].tobytes())
        pal = np.zeros((256, 3), int)
        pal[:144] = rgb(self.pal(WORLD_PAL, 144))
        pal[48:55] = rgb(self.pal(SEA_PAL, 7))
        # line by line
        H, L0, Y0, Y1 = d["perspective"]
        clock, C = d["clock"], 267
        A, M, light, first = [], [], [], 13
        plane = px[m].reshape(128, 128, 8, 8).swapaxes(1, 2).reshape(1024, 1024)
        for line in range(224):
            q = line - TOP
            if q < first:
                continue
            a, off = H / (q + L0), Y0 - Y1 / (q + L0)
            A.append(int(round(a)))
            M.append(int(round(2 * (C + off))) - line)
            y = int(clock - 110 + off)
            c = pal[plane[y % 1024, [int(512 + (x - 128) * a / 256) for x in range(256)]]].mean()
            e = d["light"][q] if q < 160 else 0
            light.append(int(round((31 - c) * e / 16)))
        n = TOP + first

        def table(vals, f, lead):
            out = bytes(lead)
            for i in range(0, len(vals), 127):
                part = vals[i:i + 127]
                out += bytes([0x80 | len(part)]) + b"".join(f(z) for z in part)
            return out + b"\0"
        w2 = lambda z: struct.pack("<H", z & 0xFFFF)    # noqa: E731
        sky = [d["sky"][0]] * TOP + d["sky"]
        hd = [(0x02, 0x1B, table(A, w2, [n, 0, 1])), (0x02, 0x20, table(M, w2, [n, 0, 0])),
              (0x00, 0x32, table(light, lambda z: bytes([0xE0 | z]), [n, 0xE0])),
              (0x03, 0x21, table([words([c]) for c in sky] + [b"\0\0"], lambda z: b"\0\0" + z, [])),
              (0x00, 0x2C, bytes([n, 0x10, 1, 0x11, 0]))]
        L = ["IU_World:"]
        for mode, r, t in hd:
            L += ["        .byte   $%02x,$%02x" % (mode, r), "        .faraddr %s" % self.data.blob(t)]
        self.extra = L + ["        .byte   $ff"]
        p.add(0, "hdma", "IU_World", last=True)         # (last: it writes mode 7's registers too)
        p.reg(0, 0x05, 0x07)
        p.reg(0, 0x1A, 0x80)
        p.reg(0, 0x1C, 0, 0)
        p.reg(0, 0x1D, 0, 0)
        p.reg(0, 0x1E, 128, 0)
        p.reg(0, 0x1F, 0, 2)                            # 512
        p.scroll(0, 0, 512 - 128)
        p.reg(0, 0x31, 0x01)
        p.reg(0, 0x01, 0x03)
        for f in range(0, end):
            p.scroll(f, 1, 2 * (clock - f - C))
        # "SQUARE ENIX / PRESENTS": Advance's picture
        res = lz77(self.g, PRESENTS)
        q, sheet = self.presents(bytes(res)), Sheet()
        L = text_sprites(q, sheet, 1)                   # (row 0 of the sprites' has the map's forests)
        p.dma(0, 0x6000, sheet.bytes())
        pal[144:160] = rgb(self.pal(PRESENTS_PAL, 16))
        pal[0] = 0
        p.add(0, "pal", self.data.blob(words(pal)), 0, 0)
        p.add(0, "b", 0x83, 32)
        for op in sprites(0, L, len(L)):
            p.add(0, *op)
        for f, k in d["fade"]:
            if f < end:
                p.add(f, "b", 0x86, k * 15 // 32, last=True)
        p.add(SONG_AT, "b", 0x87, SONG, last=True)
        return p

    def presents(self, res):
        d = self.doc["presents"]
        t, px = cells4(res[d["skip"]:]), np.zeros((224, 256), np.uint8)
        for y, x, i, n in d["cells"]:                   # n tiles in a row from tile i on
            for k in range(n):
                px[TOP - d["up"] + 8 * y:TOP - d["up"] + 8 * y + 8, LEFT + 8 * (x + k):LEFT + 8 * (x + k) + 8] = t[i + k]
        return px

    def crystals(self, start, end):
        """four crystals go round, nearer and farther: pictures in 32 sizes, sent ahead of time"""
        p, doc = Part(self.data, start, end), self.doc
        self.off(p, start)
        res = cells4(bytes(lz77(self.g, CRYSTAL))[8:])
        pic = [res[32 * i:32 * i + 32].reshape(8, 4, 8, 8).swapaxes(1, 2).reshape(64, 32) for i in range(11)]
        memo = {}

        def scaled(k):
            if k in memo:
                return memo[k]
            body, rim, s = k
            q = np.where(pic[body] > 0, pic[body], np.where(pic[8 + rim] > 0, pic[8 + rim] + 12, 0) if rim >= 0 else 0)
            z = STEP ** -s
            w, h = 2 * math.ceil(16 * z), 2 * math.ceil(32 * z)
            u = np.floor((np.arange(w) + .5 - w / 2) / z + 16).astype(int)
            v = np.floor((np.arange(h) + .5 - h / 2) / z + 32).astype(int)
            ok = ((v >= 0) & (v < 64))[:, None] & ((u >= 0) & (u < 32))[None]
            out = np.where(ok, q[np.clip(v, 0, 63)][:, np.clip(u, 0, 31)], 0).astype(np.uint8)
            ys, xs = np.nonzero(out.any(1))[0], np.nonzero(out.any(0))[0]
            y0, x0 = int(ys[0]), int(xs[0])
            out = out[y0:ys[-1] + 1, x0:xs[-1] + 1]
            out = np.pad(out, ((0, -out.shape[0] % 16), (0, -out.shape[1] % 16)))
            blocks = [(x0 - w // 2 + x, y0 - h // 2 + y, out[y:y + 16, x:x + 16]) for y in range(0, out.shape[0], 16)
                      for x in range(0, out.shape[1], 16) if out[y:y + 16, x:x + 16].any()]
            units = (len(blocks) + 7) // 8
            vram = np.zeros((32 * units, 128), np.uint8)
            for i, (_, _, c) in enumerate(blocks):
                vram[i // 8 * 16:i // 8 * 16 + 16, i % 8 * 16:i % 8 * 16 + 16] = c
            data = [[b"".join(planar(vram[8 * r:8 * r + 8, 8 * x:8 * x + 8]) for x in range(2 * min(8, len(blocks) - 8 * n)))
                     for r in (2 * n, 2 * n + 1)] for n in range(units)]
            memo[k] = [(x, y) for x, y, _ in blocks], data
            return memo[k]
        # which picture when
        L = doc["crystals"]
        frames = {}
        for i, (f, q) in enumerate(L):
            for j in range(f, L[i + 1][0] if i + 1 < len(L) else end):
                frames[j] = q
        shows, lists = [], {}
        cur, before = {}, {}
        for f in range(start, end):
            q = frames.get(f, [])
            for n in range(4):
                if n < len(q):
                    body, rim, pa, x, y, _, _ = q[n]
                    k = (body, rim, round(math.log(pa / 256) / math.log(STEP)))
                    if n not in cur or cur[n]["key"] != k:
                        cur[n] = {"key": k, "from": f, "to": f}
                        shows.append(cur[n])
                        cur[n]["n"], cur[n]["before"] = n, before.get(n)
                        before[n] = cur[n]
                    cur[n]["to"] = f
                    lists.setdefault(f, []).append((n, cur[n], x, y))
                else:
                    cur.pop(n, None)
        busy, free, skipped = {}, [[] for _ in range(16)], 0    # bytes by frame; the units' times
        for s in shows:                                 # each sent as late as there is time for
            units, f = scaled(s["key"])[1], s["from"] - 1
            when = []
            for i in reversed(range(len(units))):
                while busy.get(f, 0) + 1024 > BUDGET:
                    f -= 1
                busy[f] = busy.get(f, 0) + 1024
                when.append((f, i))
            a, b = min(f for f, _ in when), s["to"] + 1
            for u in range(17 - len(units)):
                if all(b < x or a > y for v in range(u, u + len(units)) for x, y in free[v]):
                    break
            else:                                       # no room: the picture before stays
                o, skipped = s["before"], skipped + 1
                while "as" in o:
                    o = o["as"]
                for v in range(o["unit"], o["unit"] + len(scaled(o["key"])[1])):
                    assert all(o["to"] + 1 >= y or b < x for x, y in free[v]), a
                    free[v].append((o["to"] + 1, b))
                o["to"], s["as"] = s["to"], o
                for f, _ in when:
                    busy[f] -= 1024
                continue
            for v in range(u, u + len(units)):
                free[v].append((a, b))
            s["unit"] = u
            for f, i in when:
                for j in (0, 1):
                    p.dma(max(start, f), 0x6000 + 0x200 * (u + i) + 0x100 * j, units[i][j])
        print("intro: %d pictures of crystals, %d sent, %d left out" % (len(memo), len(shows) - skipped, skipped))
        last = None
        for f in range(start, end):
            out = []
            for n, s, x, y in lists.get(f, []):
                t = []
                while "as" in s:
                    s = s["as"]
                for i, (dx, dy) in enumerate(scaled(s["key"])[0]):
                    k = 32 * (s["unit"] + i // 8) + 2 * (i % 8)
                    t.append((dx, dy, k & 255, k >> 8 | n << 1 | 1 << 4))
                out.append((tuple(t), x + LEFT, y + TOP))
            assert sum(len(t) for t, _, _ in out) <= 128
            if out != last:
                p.add(f, "groups", out)
                last = out
        # the three captions, a layer each
        pages = self.font.caption(0)
        a, ma = picture(self.font.draw(pages[0]), 4, 0, 0x2400)
        b, mb = picture(self.font.draw(pages[1]), 4, len(a) // 32, 0x2800)
        c, mc = picture(self.font.draw(pages[2]), 2, 0, 0x2400)
        p.dma(start, 0x0000, a + b)
        p.dma(start, 0x3000, ma)
        p.dma(start, 0x3800, mb)
        p.dma(start, 0x4000, c)
        p.dma(start, 0x4800, mc)
        for r, v in ((0x05, 0x09), (0x07, 0x30), (0x08, 0x38), (0x09, 0x48), (0x0B, 0), (0x0C, 4), (0x01, 3), (0x2C, 0x10)):
            p.reg(start, r, v)
        for r in range(6):
            p.scroll(start, r, -1 if r & 1 else 0)
        spans, on = [], None
        for f, k in doc["text"]:
            if start <= f < end:
                if k and on is None:
                    on = f
                if not k and on is not None:
                    spans.append((on, f))
                    on = None
        assert len(spans) == 3, spans
        for (s, e), bit, index in zip(spans, (1, 2, 4), (17, 33, 5)):
            self.text_steps(p, s, e, index)
            p.reg(s, 0x2C, 0x10 | bit)
            p.reg(e, 0x2C, 0x10)
        pal = np.zeros((256, 3), int)
        for n in range(4):
            pal[128 + 16 * n + 1:128 + 16 * n + 13] = rgb(self.pal(CRYSTAL_PAL + 2, 12))
            pal[128 + 16 * n + 13:128 + 16 * n + 16] = rgb(self.pal(CRYSTAL_PAL + 0x20 * (n + 1) + 2, 3))
        p.add(start, "pal", self.data.blob(words(pal)), 0, 0)
        p.add(start, "b", 0x83, 0)
        for f, k in doc["crystal_fade"]:
            if start <= f < end:
                p.add(f, "b", 0x83, k)
        p.add(start, "b", 0x86, 0x0F, last=True)
        return p

    def meteor(self, start, end):
        """the meteor comes near and goes away: mode 7; the stars are sprites behind it"""
        d = self.doc["meteor"]
        p = Part(self.data, start, end)
        self.off(p, start)
        # the plane: the caption at the middle, the meteor above it
        lines = self.font.caption(4)[0]
        text = self.font.draw(lines)
        rock = self.rock()
        order, m = [bytes(64)], np.zeros((128, 128), np.uint8)

        def put(px, cy, cx):
            for y in range(px.shape[0] // 8):
                for x in range(px.shape[1] // 8):
                    b = px[8 * y:8 * y + 8, 8 * x:8 * x + 8].tobytes()
                    if b not in order:
                        order.append(b)
                    m[cy + y, cx + x] = order.index(b)
        put(np.where(text > 0, text + 16, 0).astype(np.uint8), 64, 48)          # from (384, 512) on
        put(rock, 16, 64)                               # (its corner: 512, 128)
        assert len(order) <= 256, len(order)
        v = np.zeros((16384, 2), np.uint8)
        v[:, 0] = m.reshape(-1)
        g = np.frombuffer(b"".join(order), np.uint8)
        v[:len(g), 1] = g
        p.add(start, "b", 0x90, 0, 0, 0, 0x80)
        n = max(len(g), int(np.nonzero(v[:, 0])[0].max()) + 1)
        p.dma(start, 0, v[:n].tobytes())
        pal = np.zeros((256, 3), int)
        rp = self.pal(d["pal"], 16)
        pal[:16] = rgb(rp)
        pal[128 + 16 + 1:128 + 32] = rgb(self.pal(SPARK_PAL + 2, 15))
        pal[128 + 1:128 + 16] = rgb(self.pal(STAR_PAL + 2, 15))
        for i in range(1, 16):
            if (pal[128 + i] == rgb([0x400])[0]).all():
                pal[128 + i] = 0
        pal[0] = 0
        p.add(start, "pal", self.data.blob(words(pal)), 0, 0)
        sheet = Sheet()
        stars = self.stars(sheet)
        self.star_table = stars
        for r, v_ in ((0x05, 7), (0x1A, 0x80), (0x01, 3), (0x2C, 0x11)):
            p.reg(start, r, v_)
        for r in (0x1C, 0x1D):
            p.reg(start, r, 0, 0)

        middle = []

        def plane(f, a, cx, cy, h, v2):
            if middle != [cx, cy]:
                p.reg(f, 0x1F, cx & 255, cx >> 8)
                p.reg(f, 0x20, cy & 255, cy >> 8)
                middle[:] = cx, cy
            p.add(f, "b", 0x8B, a & 255, a >> 8, h & 255, h >> 8 & 255, v2 & 255, v2 >> 8 & 255)
        plane(start, 256, 512, 624, 384, 512 - 1)
        txt = [f for f, k in self.doc["text"] if start <= f and k]
        self.text_steps(p, start, end, 17)
        gone = self.text_off(txt[-1]) + 1
        done = False
        for f, a, x, y in d["way"]:
            # the texture's place under Advance's first pixel -> the same with our plane and screen
            cx, cy = 512 + 120, 128 + 79
            u, w = x / 256 + 512, y / 256 + 128
            h = round((u - cx) * 256 / a) - LEFT + cx
            z = round((w - cy) * 256 / a) - TOP + cy - 1
            if f < gone or max(abs(h - cx), abs(z - cy)) >= 1000:
                continue
            done = True
            plane(f, a, cx, cy, h, z)
        assert done
        L = self.spark(sheet)
        room = max(len(q) for _, q in L)
        for f, q in L:
            for op in sprites(0, q, room):
                p.add(f, *op)
        assert room <= 8
        p.dma(start, 0x6000, sheet.bytes())
        last = None
        for f, x in d["stars"]:
            if f < end:
                p.add(max(f, start), "b", 0x8C, x & 255, x >> 8)
        p.add(start, "b", 0x83, 0)
        for f, k in d["fade"]:
            if start <= f < end:
                p.add(f, "b", 0x83, k)
        p.add(d["sound"][0], "b", 0x88, d["sound"][1])
        p.add(SILENCE[0], "b", 0x91, SILENCE[1])
        p.add(start, "b", 0x86, 0x0F, last=True)
        return p

    def rock(self):
        """the meteor's picture, 256 x 160 of its plane"""
        d = self.doc["meteor"]["rock"]
        res = bytes(lz77(self.g, d["lz"]))[d["skip"]:]
        t = np.frombuffer(res[:len(res) // 64 * 64], np.uint8).reshape(-1, 8, 8)
        px = np.zeros((160, 256), np.uint8)
        for y, x, i, n in d["cells"]:
            for k in range(n):
                px[8 * y:8 * y + 8, 8 * (x + k):8 * (x + k) + 8] = t[i + k]
        return px

    def stars(self, sheet):
        """sprites strewn over 512 x 224, behind everything -> x (9 bits), y, tile"""
        t = cells4(bytes(lz77(self.g, STARS))[8:])
        blocks = []
        for i in self.doc["meteor"]["blocks"]:
            blocks.append(np.concatenate([np.concatenate([t[i[0]], t[i[1]]], 1), np.concatenate([t[i[2]], t[i[3]]], 1)]))
        rnd, out = random.Random(5), []
        blocks = [np.where(b == 1, 0, b).astype(np.uint8) for b in blocks]
        w = [n for n, b in zip(self.doc["meteor"]["weights"], blocks) if b.any()]
        blocks = [b for b in blocks if b.any()]
        for cy in range(14):
            for cx in rnd.sample(range(32), 15):
                b = rnd.choices(blocks, w)[0]           # (as often as Advance has them)
                out.append((16 * cx, 16 * cy, sheet.put(b)))
        return out

    def spark(self, sheet):
        t, out = cells4(bytes(lz77(self.g, SPARK))[8:]), []
        for f, L in self.doc["meteor"]["spark"]:
            px = np.zeros((224, 256 + 64), np.uint8)
            for x, y, w, h, i, fl in L:
                c = t[i:i + w * h // 64].reshape(h // 8, w // 8, 8, 8).swapaxes(1, 2).reshape(h, w)
                c = c[:, ::-1] if fl & 1 else c
                c = c[::-1] if fl & 2 else c
                px[y + TOP:y + TOP + h, x + LEFT + 32:x + LEFT + 32 + w] |= c
            q = []
            ys, xs = np.nonzero(px)
            if len(ys):
                for y in range(ys.min(), ys.max() + 1, 16):
                    for x in range(xs.min(), xs.max() + 1, 16):
                        c = np.pad(px[y:y + 16, x:x + 16], ((0, 16), (0, 16)))[:16, :16]
                        if c.any():
                            q.append(spr(int(x) - 32, int(y), sheet.put(c), 1, 3, 0, 1))
            out.append((f, q))
        return out


def main():
    g, out = rd(sys.argv[1]), sys.argv[2]
    film = Film(g)
    doc = film.doc
    S = doc["scenes"]
    cry = doc["crystal_fade"][0][0]
    starts = [0, S[0]["start"], cry] + [s["start"] for s in S[1:]] + [doc["meteor"]["start"], doc["meteor"]["end"]]
    parts = [("World", film.world(starts[1]))]
    caption = {"camp": 1, "castle": 2, "ship": 3}
    parts.append(("Crystal", film.scene(S[0], None, starts[2])))
    parts.append(("Crystals", film.crystals(starts[2], starts[3])))
    for i, s in enumerate(S[1:]):
        parts.append((s["name"].capitalize(), film.scene(s, caption.get(s["name"]), starts[4 + i])))
    parts.append(("Meteor", film.meteor(starts[-2], starts[-1])))
    for name, p in parts:
        for f, s in doc["sounds"]:
            if p.start <= f < p.end:
                p.add(f, "b", 0x88, s)
    L = ["; generated by tools/gba_intro.py from the user's ROMs: do not edit, never commit", "",
         "IU_FRAMES = %d" % starts[-1], "IU_STARS = %d" % len(film.star_table), ""]
    lists = [q for name, p in parts for q in p.lists("IUP_" + name)]
    room, where = list(BANKS), [[] for _ in BANKS]

    def place(n, what):
        b = max((i for i in range(len(room)) if room[i] >= n), key=lambda i: (-room[i] if n > 0x1000 else room[i]), default=None)
        if b is None:
            raise SystemExit("gba_intro: no room")
        room[b] -= n
        where[b].append(what)
    todo = [(n, 0, q) for _, q, n in lists] + [(len(d), 1, (name, d)) for d, name in film.data.blobs.items()]
    for n, kind, what in sorted(todo, key=lambda t: -t[0]):
        place(n, (kind, what))
    for b, q in enumerate(where):
        L.append('.segment "intro_%d"' % b)
        data = b""
        for kind, what in q:
            if kind:
                L.append('%s: .incbin "intro_%d.bin", %d, %d' % (what[0], b, len(data), len(what[1])))
                data += what[1]
            else:
                L += what
        open(os.path.join(out, "intro_%d.bin" % b), "wb").write(data)
    for name, _, n in lists:
        print("intro: %s, %d bytes" % (name[4:], n))
    L.append('.segment "intro_code"')
    L += film.extra
    L.append("IU_SONG = $%02x" % SONG)
    L.append("IU_Parts:")
    L += ["        .faraddr %s" % n for n, _, _ in lists] + ["        .faraddr 0"]
    L.append("IU_Tables:")
    for t in film.tables:
        L.append("        .byte   " + ",".join(map(str, t)))
    L.append("IU_StarTable:")
    for x, y, t in film.star_table:
        L += ["        .word   %d" % x, "        .byte   %d,%d,%d" % (y & 255, t & 255, t >> 8)]
    open(os.path.join(out, "intro_u.inc"), "w").write("\n".join(L) + "\n")
    print("intro: %d KB of pictures, %d KB of lists; left in the banks: %s" % (
        sum(len(d) for d in film.data.blobs) >> 10, sum(n for _, _, n in lists) >> 10, room))


if __name__ == "__main__":
    main()
