"""Advance's own battle effects for ex/effect_u.asm (FF5 Ultimate).

Advance kept the SNES's effect records, scripts and pictures and added its
own (docs/status.md, "Advance's battle effects"). GBA data:
  0x118858  records, 8 bytes: graphics, palette, script (word), start
            function, sound (the SNES's 5 bytes at $D838EC)
  0x1122A4  pointers to 0x187 scripts (the SNES's 262, then $106-$186)
  0x115630  pointers to 1846 pictures (the SNES's 1397, then 449): a list of
            sprites, 6 bytes each as the GBA's oam
  0x11795C  each script's tiles (LZ77, 4bpp)
  0x1186D4  97 palettes for scripts past $105
tools/gba_effects.json holds numbers measured in Advance: for each effect the
pictures it shows (its threads step through more than the script names) and
the threads its start function leaves ("init": thread, script, duration,
delay, offset, and a place), and which pictures share a set of tiles ("sets",
the first "first" of them loaded before the effect starts).

Writes eff_data.inc and eff_tiles_<n>.bin (never committed: GBA graphics).

Usage: python3 -I gba_effects.py <gba> <btlgfx-main.asm> <outdir>
"""
import json
import os
import re
import struct
import sys

REC, SCR, FRM, TIL, PAL = 0x118858, 0x1122A4, 0x115630, 0x11795C, 0x1186D4
NEW = 0x106                             # first script of Advance's own
NSCR, NREC, OLDREC = 0x187, 0x1FE, 0x1AF
DX, DY = 8, 40                          # a place on Advance's screen on the SNES's
UNIT, UNITS = 32, 4
MAXSPR = 52
BANKS = ["eff_tiles%d" % n for n in range(4)]
BANKSIZE = 0xF000
Z = bytes(32)
FLIPS = ((0, 0), (1, 0), (0, 1), (1, 1))
SIZES = {(0, 0): (1, 1), (0, 1): (2, 2), (0, 2): (4, 4), (0, 3): (8, 8),
         (1, 0): (2, 1), (1, 1): (4, 1), (1, 2): (4, 2), (1, 3): (8, 4),
         (2, 0): (1, 2), (2, 1): (1, 4), (2, 2): (2, 4), (2, 3): (4, 8)}
# script commands: how many bytes follow (the others: none)
SHOTS = 0x12CEE4
PARAMS = {0x80: 1, 0x82: 1, 0x83: 1, 0x84: 1, 0x85: 1, 0x86: 1, 0x87: 1, 0x88: 1, 0x8B: 1,
          0xA4: 1, 0xAE: 2, 0xB1: 1, 0xB2: 1, 0xB3: 1, 0xB4: 1, 0xBC: 1, 0xC3: 1,
          0xC5: 2, 0xC8: 1, 0xCA: 1, 0xD0: 1, 0xD2: 1, 0xD7: 1, 0xD8: 1, 0xEA: 1,
          0xED: 1, 0xEE: 1, 0xF2: 1, 0xF5: 1, 0xF6: 1, 0xF9: 1, 0xFA: 2, 0xFC: 1, 0xFD: 1}

g = b""


def u32(a):
    return struct.unpack("<I", g[a:a + 4])[0]


def ptr(a):
    return u32(a) - 0x08000000


def lz77(p):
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


def tiles_of(script):
    d = lz77(ptr(TIL + 4 * script))
    n = struct.unpack("<I", d[4:8])[0]
    return [d[8 + 32 * k:40 + 32 * k] for k in range(n)]


def flip(t, h, v):
    r = [t[4 * y:4 * y + 4] for y in range(8)]
    if v:
        r = r[::-1]
    if h:
        r = [bytes(b >> 4 | (b & 15) << 4 for b in x[::-1]) for x in r]
    return b"".join(r)


def snes(t):
    """a GBA 4bpp tile as SNES 4bpp"""
    out = bytearray(32)
    for y in range(8):
        for x in range(8):
            v = t[4 * y + x // 2] >> (4 * (x & 1)) & 15
            for p in range(4):
                if v >> p & 1:
                    out[(p >> 1) * 16 + 2 * y + (p & 1)] |= 0x80 >> x
    return bytes(out)


def objects(k):
    """picture k: its GBA sprites, front first"""
    q = ptr(FRM + 4 * k)
    assert g[q:q + 6] == bytes((4, 0, 0, 0, 1, 0)), k
    q += 8
    assert g[q:q + 2] == b"\6\0" and g[q + 4:q + 6] == b"\7\0", k
    n = g[q + 6] | g[q + 7] << 8
    out = []
    for i in range(n):
        a, b, c = struct.unpack("<HHH", g[q + 8 + 6 * i:q + 14 + 6 * i])
        y, x = a & 255, b & 511
        y -= 256 if y >= 160 else 0
        x -= 512 if x >= 256 else 0
        w, h = SIZES[a >> 14, b >> 14]
        out.append((x, y, w, h, b >> 12 & 1, b >> 13 & 1, c & 1023, c >> 12))
    return out


def pieces(k, T):
    """picture k as SNES sprites, front first: (x, y, tiles (4 or 1), palette)"""
    parts = []
    for x, y, w, h, fh, fv, t0, pal in objects(k):
        cell = {}
        for j in range(h):
            for i in range(w):
                n = t0 + j * w + i
                t = T[n] if n < len(T) else Z
                cell[w - 1 - i if fh else i, h - 1 - j if fv else j] = flip(t, fh, fv)
        for j in range(0, h, 2):
            for i in range(0, w, 2):
                q = [cell.get((i + a, j + b), Z) for b in (0, 1) for a in (0, 1)]
                n = [z for z in range(4) if any(q[z])]
                if len(n) == 1:
                    z = n[0]
                    parts.append((x + 8 * i + 8 * (z & 1), y + 8 * j + 8 * (z >> 1), (q[z],), pal))
                elif n:
                    parts.append((x + 8 * i, y + 8 * j, tuple(q), pal))
    # neighbouring single tiles in one 16 x 16 sprite
    out, used = [], set()
    for a, r in enumerate(parts):
        if a in used:
            continue
        if len(r[2]) == 4:
            out.append(r)
            continue
        best, at = [a], None
        for ox in (0, -8):
            for oy in (0, -8):
                X, Y = r[0] + ox, r[1] + oy
                c = [b for b in range(a, len(parts)) if b not in used and len(parts[b][2]) == 1
                     and parts[b][3] == r[3] and parts[b][0] - X in (0, 8) and parts[b][1] - Y in (0, 8)]
                if len({parts[b][:2] for b in c}) == len(c) > len(best):
                    best, at = c, (X, Y)
        if at is None:
            out.append(r)
            continue
        q = [Z] * 4
        for b in best:
            q[(parts[b][0] - at[0]) // 8 + 2 * ((parts[b][1] - at[1]) // 8)] = parts[b][2][0]
            used.add(b)
        out.append((at[0], at[1], tuple(q), r[3]))
    return out


def pixels(k, T):
    c = {}
    for x, y, w, h, fh, fv, t0, pal in objects(k)[::-1]:
        for j in range(h):
            for i in range(w):
                n = t0 + j * w + i
                t = T[n] if n < len(T) else Z
                if not any(t):
                    continue
                t = flip(t, fh, fv)
                X = x + 8 * (w - 1 - i if fh else i)
                Y = y + 8 * (h - 1 - j if fv else j)
                for v in range(8):
                    for u in range(8):
                        p = t[4 * v + u // 2] >> (4 * (u & 1)) & 15
                        if p:
                            c[X + u, Y + v] = (p, pal)
    return c


def cover(c):
    """a picture's pixels by few 16 x 16 sprites (none over another)"""
    left, out = set(c), []
    while left:
        top = min(y for x, y in left)
        row = [p for p in left if p[1] < top + 16]
        tx = min(x for x, y in row)
        near = [p for p in row if p[0] < tx + 16]
        ty = min(y for x, y in near)
        pal = c[min(near)][1]
        t = [[0] * 16 for _ in range(16)]
        for y in range(16):
            for x in range(16):
                p = (tx + x, ty + y)
                if p in left and c[p][1] == pal:
                    t[y][x] = c[p][0]
                    left.discard(p)
        q = [bytes(t[8 * b + y][8 * a + x] | t[8 * b + y][8 * a + x + 1] << 4
                   for y in range(8) for x in range(0, 8, 2)) for b in (0, 1) for a in (0, 1)]
        n = [z for z in range(4) if any(q[z])]
        if len(n) == 1:
            z = n[0]
            out.append((tx + 8 * (z & 1), ty + 8 * (z >> 1), (q[z],), pal))
        else:
            out.append((tx, ty, tuple(q), pal))
    return out


def halved(c, how, pal, hub):
    """a round picture (its middle between pixels -1 and 0) from a part of it,
    so that its sprites share tiles: "quarter" (the lower right one, mirrored),
    "half" (the lower one, turned) or "mirror" (that half the other way); each
    sprite in one palette (the nearest colours for the other's); its middle as
    it is, from the pixels hub (the same in every position of the wheel)"""
    rgb = [(v & 31, v >> 5 & 31, v >> 10 & 31) for v in pal]

    def at(x, y):
        if how == "quarter":
            return c.get((max(x, -1 - x), max(y, -1 - y)))
        if how == "mirror":
            x = -1 - x
        return c.get((x, y) if y >= 0 else (-1 - x, -1 - y))
    out = []
    for by in range(-56, 56, 16):
        for bx in range(-56, 56, 16):
            get = (lambda x, y: hub.get((x, y))) if bx == by == -8 else at
            t = [[get(bx + x, by + y) for x in range(16)] for y in range(16)]
            n = [sum(v is not None and v[1] == p for r in t for v in r) for p in (0, 1)]
            if n == [0, 0]:
                continue
            p = int(n[1] > n[0])

            def colour(v):
                if v is None or v[1] == p:
                    return v[0] if v else 0
                w = rgb[16 * v[1] + v[0]]
                return min(range(1, 16), key=lambda i: sum((a - b) ** 2 for a, b in zip(rgb[16 * p + i], w)))
            t = [[colour(v) for v in r] for r in t]
            q = tuple(bytes(t[8 * b + y][8 * a + x] | t[8 * b + y][8 * a + x + 1] << 4
                            for y in range(8) for x in range(0, 8, 2)) for b in (0, 1) for a in (0, 1))
            out.append((bx, by, q, p))
    return out


def turned(q, h, v):
    if len(q) == 1:
        return (flip(q[0], h, v),)
    o = (0, 1, 2, 3)
    if h:
        o = tuple(o[i] for i in (1, 0, 3, 2))
    if v:
        o = tuple(o[i] for i in (2, 3, 0, 1))
    return tuple(flip(q[i], h, v) for i in o)


class Sheet:
    """tiles of a set of pictures, 16 a row, two rows a unit"""

    def __init__(self):
        self.big, self.one = [], []

    def add(self, sprites):
        for x, y, q, pal in sprites:
            kind = self.big if len(q) == 4 else self.one
            if not any(turned(q, h, v) in kind for h, v in FLIPS):
                kind.append(q)

    def layout(self):
        at, cells = {}, {}
        for n, q in enumerate(self.big):
            a = n // 8 * 32 + n % 8 * 2
            at[q] = a
            for z in range(4):
                cells[a + (z & 1) + 16 * (z >> 1)] = q[z]
        have = {}
        for a, t in cells.items():
            have.setdefault(t, a)
        n = 0
        for q in self.one:
            if q[0] in have:
                at[q] = have[q[0]]
                continue
            while n in cells:
                n += 1
            cells[n] = q[0]
            have[q[0]] = at[q] = n
        return at, cells

    def units(self):
        at, cells = self.layout()
        return (max(cells) // UNIT + 1) if cells else 0

    def find(self, at, q):
        for h, v in FLIPS:
            t = turned(q, h, v)
            if t in at:
                return at[t], h, v
        if len(q) == 1:                 # a tile of a 16 x 16
            for h, v in FLIPS:
                t = flip(q[0], h, v)
                for b in self.big:
                    if t in b:
                        z = b.index(t)
                        return at[b] + (z & 1) + 16 * (z >> 1), h, v
        raise KeyError


def colours(n):
    """palette n: 32 colours (two sprite palettes; some have the first only)"""
    p = ptr(PAL + 4 * n)
    c = [struct.unpack("<H", g[p + 8 + 2 * i:p + 10 + 2 * i])[0] for i in range(g[p + 4])]
    return (c + c)[:32]


def squeeze(pics, limit, pal):
    """the tiles of these pictures made fewer: the nearest two become one,
    again and again, until their sheet fits (by the colours seen)"""
    if sum(p for sp in pics.values() for x, y, q, p in sp) * 2 > sum(map(len, pics.values())):
        pal = pal[16:]                  # (most of them in the second palette)
    rgb = [((v & 31), (v >> 5 & 31), (v >> 10 & 31)) for v in pal]

    def dist(a, b):
        s = 0
        for t, u in zip(a, b):
            for p, q in zip(t, u):
                if p == q:
                    continue
                for m, n in ((p & 15, q & 15), (p >> 4, q >> 4)):
                    if m == n:
                        continue
                    if not m or not n:
                        s += 2400
                    else:
                        s += sum((i - j) ** 2 for i, j in zip(rgb[m], rgb[n]))
        return s
    count = {}
    for sp in pics.values():
        for x, y, q, p in sp:
            k = next((turned(q, h, v) for h, v in FLIPS if turned(q, h, v) in count), q)
            count[k] = count.get(k, 0) + 1
    size = sum(len(q) for q in count)
    if size <= limit:
        return pics
    to = {}
    pairs = []
    ks = list(count)
    for i, a in enumerate(ks):
        for b in ks[:i]:
            if len(a) != len(b):
                continue
            d, h, v = min((dist(a, turned(b, h, v)), h, v) for h, v in FLIPS)
            pairs.append((d, i, ks.index(b), h, v))
    alive = set(range(len(ks)))
    # small shapes count more: a pixel lost there is seen
    ink = [sum((b & 15 > 0) + (b >> 4 > 0) for t in k for b in t) for k in ks]
    while size > limit:
        d, i, j, h, v = min((p for p in pairs if p[1] in alive and p[2] in alive),
                            key=lambda p: p[0] * min(count[ks[p[1]]], count[ks[p[2]]]) / min(ink[p[1]], ink[p[2]]))
        a, b = ks[i], ks[j]
        if count[a] < count[b]:
            to[a] = (b, h, v)
            count[b] += count[a]
            alive.discard(i)
        else:
            to[b] = (a, h, v)
            count[a] += count[b]
            alive.discard(j)
        size -= len(a)
    out = {}
    for k, sp in pics.items():
        out[k] = []
        for x, y, q, p in sp:
            for h, v in FLIPS:
                t = turned(q, h, v)
                if t in count:
                    fh, fv = h, v
                    while t in to:
                        t, h2, v2 = to[t]
                        fh, fv = fh ^ h2, fv ^ v2
                    q = turned(t, fh, fv)
                    break
            out[k].append((x, y, q, p))
    return out


def main():
    global g
    g = open(sys.argv[1], "rb").read()
    src, out = open(sys.argv[2]).read(), sys.argv[3]
    cfg = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "gba_effects.json")))
    L = ["; Advance's battle effects (tools/gba_effects.py; GBA data, not committed)", ""]
    byte = lambda b, w=16: ["        .byte   " + ",".join("$%02x" % v for v in b[i:i + w]) for i in range(0, len(b), w)]

    # records: the SNES's own table, then Advance's
    m = re.search(r"^_d838ec:\n((?:\s+\.byte.*\n)+)", src, re.M)
    rec = bytearray(int(v, 16) for v in re.findall(r"\$([0-9a-f]{2})", m.group(1)))
    assert len(rec) == 5 * OLDREC, len(rec)
    rec += bytes(5 * (NREC - OLDREC))
    # the sounds Advance changed: Hellfire's ($064), Earthen Wall's ($066), $167
    for r in range(OLDREC):
        if not 0xF3 <= r <= 0xFF:
            rec[5 * r + 4] = g[REC + 8 * r + 5]
    sheets = {int(k, 16): v for k, v in cfg["effects"].items()}
    for s, e in sheets.items():         # Silence: Advance's pictures, no SNES graphics
        if s < NEW:
            rec[5 * int(e["record"], 16)] = 0xA0
    for r in list(range(0xF3, 0x100)) + list(range(OLDREC, NREC)):
        x = g[REC + 8 * r:REC + 8 * r + 6]
        s = x[2] | x[3] << 8
        gfx = 0xA0 if s >= NEW and "frames" in sheets.get(s, {}) else x[0]
        rec[5 * r:5 * r + 5] = bytes((gfx, x[1] & 0x7F | (s >> 8) << 7, s & 255, x[4], x[5]))
    L += ['.segment "eff_data"', "", "AttackAnimPropU:"] + byte(rec, 5) + [""]
    L += ["EffShots:                               ; Combine's 48 shots: their effects"]
    L += ["        .word   " + ",".join("$%03x" % v for v in struct.unpack_from("<48H", g, SHOTS))]
    L += ["EffPals:"]
    for n in range(97):
        c = colours(n)
        L += ["        .word   " + ",".join("$%04x" % v for v in c[i:i + 16]) for i in (0, 16)]

    # pictures and tiles
    blobs, where = [bytearray()], {}
    frames, sets_, heads, report = bytearray(2), [], {}, []
    for s, e in sorted(sheets.items()):
        fr = [int(k, 16) for k in e.get("frames", [])]
        if "frames" not in e:           # (an empty list: nothing is drawn)
            continue
        T, pal = tiles_of(s), colours(g[REC + 8 * int(e["record"], 16) + 1] & 0x7F)
        pics = {}
        for k in fr:
            a = pieces(k, T)
            if len(a) > e.get("sprites", MAXSPR):
                a = cover(pixels(k, T))
            pics[k] = a
        for k, (o, how) in e.get("round", {}).items():
            hub = pixels(int(min(e["round"]), 16), T)
            pics[int(k, 16)] = halved(pixels(int(o, 16), T), how, pal, hub)
        pics = {k: v for k, v in pics.items() if v}
        if s < NEW:                     # (the SNES's threads start in the second palette)
            pics = {k: [(x, y, q, p ^ 1) for x, y, q, p in v] for k, v in pics.items()}
        for q in e.get("squeeze", []):
            part = {k: v for k, v in pics.items() if k in {int(i, 16) for i in q["frames"]}}
            pics.update(squeeze(part, q["tiles"], pal))
        groups = [[k for k in (int(i, 16) for i in t) if k in pics] for t in e["sets"]]
        first = e.get("first", 0)
        for k in e.get("up", []):       # drawn from the bottom: the top goes if sprites run out
            pics[int(k, 16)].sort(key=lambda t: -t[1])
        base = len(sets_)
        ptrs = {}
        for n, grp in enumerate(groups):
            sh = Sheet()
            for k in grp:
                sh.add(pics[k])
            at, cells = sh.layout()
            if not cells:
                cells = {0: Z}
            u = max(cells) // UNIT + 1
            assert u <= (UNITS if n < first else 2), (hex(s), u)
            data = b"".join(snes(cells.get(c, Z)) for c in range(max(cells) + 1))
            if data not in where:
                if len(blobs[-1]) + len(data) > BANKSIZE:
                    blobs.append(bytearray())
                where[data] = (len(blobs) - 1, len(blobs[-1]))
                blobs[-1] += data
            b, a = where[data]
            sets_.append((b, a, u, len(data)))
            for k in grp:
                ptrs[k] = len(frames)
                sp = pics[k]
                assert len(sp) <= 60, (hex(s), hex(k), len(sp))
                frames += bytes((n, len(sp)))
                for x, y, q, p in sp:
                    t, h, v = sh.find(at, q)
                    frames += struct.pack("<hhBB", x, y, t, v << 7 | h << 6 | (p & 1) << 1 | (len(q) == 4))
        # runs of picture numbers
        runs = []
        for k in sorted(fr):
            if runs and k - runs[-1][-1] <= 8:
                runs[-1] += list(range(runs[-1][-1] + 1, k + 1))
            else:
                runs.append([k])
        rr = []
        for r in runs:
            rr.append((r[0], len(r), len(frames)))
            for k in r:
                frames += struct.pack("<H", ptrs.get(k, 0))
        if not rr:                      # (the search needs one: an empty picture)
            rr = [(0x7FFF, 1, len(frames))]
            frames += struct.pack("<H", 0)
        heads[s] = (first, base, rr)
        report.append("%03x: %d pictures, %d sets (%s units)%s" % (
            s, len(pics), len(groups), "+".join(str(t[2]) for t in sets_[base:]), ", loaded first" if first else ""))
    assert len(frames) < 0x10000
    L += ["", "EffBank0 = ^EffSheets << 16", "EffSheets:"]
    for s, (first, base, rr) in heads.items():
        L += ["EffSheet_%03x:" % s, "        .byte   %d,%d" % (first, len(rr)), "        .word   %d" % (6 * base),
              "        .byte   %d,0" % sheets[s].get("reserve", 0)]
        L += ["        .word   $%04x,%d,$%04x" % r for r in rr]
    L += ["EffSheetOf:"]
    L += ["        .word   " + (".loword(EffSheet_%03x)" % s if s in heads else "0") for s in range(NEW, NSCR)]
    L += ["EffSets:"]
    L += ["        .faraddr %s+$%04x" % ("EffTiles_%d" % b, a) + "\n        .byte   %d\n        .word   %d" % (u, n)
          for b, a, u, n in sets_]

    # start functions: the threads they leave
    ini, of = bytearray(1), {}
    for s, e in sorted(sheets.items()):
        if "init" not in e:
            continue
        of[s] = len(ini)
        ini.append(e["init"]["flags"])
        for b, sc, dur, delay, x, y in e["init"].get("sets", []):
            ini += struct.pack("<BHBbbb", b, int(sc, 16), dur, delay, x, y)
        if "sets" in e["init"]:
            ini.append(0xFF)
        for t in e["init"]["threads"]:
            th, sc, dur, delay, off = t[:5]
            mode = {"": 0, "off": 0, "at": 1, "by": 2}[t[5] if len(t) > 5 else ""]
            idle = 0x80 if t[5:] == ["off"] else 0      # (a routine starts it later)
            ini += struct.pack("<BHBBBB", th, int(sc, 16), dur, delay, off, mode | idle)
            if mode == 1:
                ini += struct.pack("<hh", t[6] + DX, t[7] + DY)
            elif mode:
                ini += struct.pack("<hh", t[6], t[7])
        ini.append(0xFF)
    L += ["EffInitOf:"] + ["        .word   %d" % of.get(s, 0) for s in range(NEW, NSCR)]
    L += ["EffInits:"] + byte(ini)

    L += ["", '.segment "eff_frames"', "", "EffFrames:"] + byte(frames)
    for n, b in enumerate(blobs):
        open(os.path.join(out, "eff_tiles_%d.bin" % n), "wb").write(b)
        L += ["", '.segment "%s"' % BANKS[n], "", "EffTiles_%d:" % n, '        .incbin "eff_tiles_%d.bin"' % n]
    open(os.path.join(out, "eff_data.inc"), "w").write("\n".join(L) + "\n")

    # scripts $106-: pointers and bytes for btlgfx-main.asm, places on the SNES's screen
    # (a script may go on past $FF: $F6 $0F takes the party's attacks there)
    P, D = [], []
    starts = sorted({ptr(SCR + 4 * s) for s in range(NSCR)})
    for s in range(NEW, NSCR):
        p = ptr(SCR + 4 * s)
        end = next((a for a in starts if a > p), None)
        if end is None or end > p + 200:
            end = g.index(b"\xFF", p + 3) + 1
        d, q = bytearray(g[p:p + 3]), p + 3
        while q < end:
            b, n = g[q], PARAMS.get(g[q], 0)
            if b == 0xBC:
                n = {0x35: 3, 0x36: 2, 0x09: 2}.get(g[q + 1], 1)
            c = bytearray(g[q:q + 1 + n])
            if s == 0x129 and b == 0xEE and c[1] & 7:
                c[0:1] = b"\xBC\x3B"    # (the monsters stay before the pool)
            if b == 0xAE:
                c[1:3] = bytes(((c[1] + DX) & 255, (c[2] + DY) & 255))
            elif b == 0xBC and c[1] == 0x35:
                c[2:4] = bytes(((c[2] + DX) & 255, (c[3] + DY) & 255))
            d += c
            q += 1 + n
        assert d[-1] == 0xFF, hex(s)
        P.append("        .addr   EffScript_%03x" % s)
        D += ["EffScript_%03x:" % s] + byte(d)
    open(os.path.join(out, "eff_script_ptrs.inc"), "w").write("\n".join(P) + "\n")
    open(os.path.join(out, "eff_scripts.inc"), "w").write("\n".join(D) + "\n")
    report.append("tiles %d bytes in %d banks, pictures %d bytes" % (sum(map(len, blobs)), len(blobs), len(frames)))
    open(os.path.join(out, "effects_report.txt"), "w").write("\n".join(report) + "\n")


if __name__ == "__main__":
    main()
