#!/usr/bin/env python3
"""Advance's repainted battle backgrounds for the Ultimate build (P5b, R4).

usage: gba_battle_bg.py <gba rom> <figures' colours 0-7> <8-15> <outdir>

Advance's table 0x1305F8 has 34 entries in the SNES's order, three pointers
each: LZ77 tiles (header 1, 544 4bpp tiles), a 32 x 17 tilemap (header 2,
palette in bits 12-15) and up to 96 colours (header 3). The SNES battle
screen gives a background BG palettes 1 and 2 (monsters use 4-7, the target
flash 3, the text layer 0); here it has a third, one the monsters leave free:
no formation (639) uses more than three palettes, and none number 3 (BG
palette 7). It is BG palette 6, or 7 when a monster uses 6 (89 formations).
Palette 7 has the colours of the toad and mini figures and of the Doom
count: when the background takes it they are drawn in its nearest colours
(16 indices in the record). The background's own 208 tiles: VRAM
$0800-$0FFF (128), and rows 0-19 of BG2's unused lower tilemap screens,
$1800-$1A7F and $1C00-$1E7F (40 each; from about row 22 those screens are
shown below the battle field). BG1 and BG2 share tiles $000-$3FF and the
monsters own $200-$3FF, loaded one slot after another from $200: the tiles
after the formation's last one are free, and the loader gives them to the
background too (most battles: 600-656 tiles in all).

So each background is one progressive tile set (tools/gba_battle_bg2.py,
FF4 Ultimate's method): the picture stretched along its lines to the SNES's 160, three
palettes fitted from Advance's own six palette rows, and its 640 cells'
tiles put in order by greedy elimination, each removed tile with a parent
(an earlier tile, with flips). Stored: the first T tiles, the smallest
count whose picture is within TOL of all 640 (RMS to Advance's picture,
brightness-weighted; mean over the backgrounds: 208 tiles 23.8, 416 14.5,
600 8.9, 640 8.4). The loader loads N = 208 + the free tiles (at most T)
and a map entry whose tile is N or later follows the parents.

Advance's backgrounds are still pictures (its loader sets up no tile or
palette animation, only the back-attack mirror), so the eight the SNES
animates (4, 7, 11, 20, 22, 23, 26) are converted too and the SNES's
animation is turned off for them (BattleBGUAnim_ext). Kept as the SNES's
art: the airship deck (18: the SNES's own is close to Advance's and
animated) and Neo Exdeath's (31, Advance's 32 x 32 special case).

A record: a head in one bank (HEAD_*: tile count T, up to 5 far pointers to
its chunks of 128 tiles, three palettes, the figures' 16 indices, 640 map
words = tile order index | flips, and per tile a word = parent index | flips
to it, | (1 + palette) << 10; the loader puts the third's number for 3) and its tile chunks (4 KB, SNES 4bpp, in order), all placed first
fit in AREAS. Outputs battle_bg_u.dat, battle_bg_u2.dat, battle_bg_u3.dat
(one per area) and battle_bg_u.inc (BattleBGUPtrs: the heads, 0 for the
SNES's art).
"""
import multiprocessing as mp
import os
import struct
import sys

os.environ.setdefault("OMP_NUM_THREADS", "1")    # (a process each)
os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")

import numpy as np

TABLE = 0x1305F8
COUNT = 34
KEEP_SNES = {18, 31}
NTILES = 208                     # the background's own tiles
HEAD_CH, HEAD_PAL, HEAD_FIG, HEAD_MAP, HEAD_INFO = 2, 18, 114, 130, 1410
CHUNK = 128                      # tiles a chunk (4 KB, never across a bank)
# where the records go (cfg/ff5-ult.cfg: battle_bg_ult, _ult2, _ult3)
AREAS = [("BattleBGU", 0xFA0000, 0x60000 - 0x100), ("BattleBGU2", 0xED0000, 0x30000),
         ("BattleBGU3", 0xE60000, 0x20000)]
TOL = 0.3                        # tiles kept: RMS within this of all 640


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


def render(g, i):
    """Advance background i as an RGB array (rows x 256 x 3, 0-255)."""
    pt, pm, pp = [struct.unpack_from("<I", g, TABLE + 12 * i + 4 * k)[0] - 0x08000000
                  for k in range(3)]
    tiles = lz77(g, pt)[8:]
    n = struct.unpack_from("<I", g, pm + 4)[0]
    mp = struct.unpack_from(f"<{n}H", g, pm + 12)
    nc = struct.unpack_from("<I", g, pp + 4)[0]
    pal = struct.unpack_from(f"<{nc}H", g, pp + 8)
    col = np.array([((c & 31) * 255 // 31, (c >> 5 & 31) * 255 // 31, (c >> 10 & 31) * 255 // 31)
                    for c in pal] + [(255, 0, 255)] * (256 - nc), dtype=np.float64)
    rows = n // 32
    im = np.zeros((rows * 8, 256, 3))
    for k, e in enumerate(mp):
        t, hf, vf, pl = e & 0x3FF, e >> 10 & 1, e >> 11 & 1, e >> 12
        b = np.frombuffer(tiles[32 * t:32 * t + 32], dtype=np.uint8)
        px = np.stack([b & 15, b >> 4], 1).reshape(8, 8)
        if hf:
            px = px[:, ::-1]
        if vf:
            px = px[::-1]
        y, x = (k // 32) * 8, (k % 32) * 8
        im[y:y + 8, x:x + 8] = col[pl * 16 + px]
    return im


def to555(c):
    return np.round(np.clip(c, 0, 255) / 255 * 31).astype(int)


def snes_tile(px):
    out = bytearray(32)
    for y in range(8):
        for x in range(8):
            v = int(px[y, x])
            for pl in range(4):
                if v >> pl & 1:
                    out[(16 if pl >= 2 else 0) + 2 * y + (pl & 1)] |= 0x80 >> x
    return bytes(out)


def encode_bg(g, i, figures):
    """-> head (chunk pointers still 0), tile bytes in order, T, RMS of
    all 640 tiles and of T"""
    import gba_battle_bg2 as bg2
    e = bg2.encode(g, i, NTILES, figures)
    order, parent, rel = e["order"], e["parent"], e["rel"]

    def err(b):
        return bg2.rms(bg2.shown(e["rgb"], bg2.resolve(order, parent, rel, b)), e["src"])
    full = err(len(order))
    lo, hi = NTILES, len(order)
    while lo < hi:
        m = (lo + hi) // 2
        if err(m) <= full + TOL:
            hi = m
        else:
            lo = m + 1
    T = lo
    pos = {t: k for k, t in enumerate(order)}
    tiles = b"".join(snes_tile(e["idx"][t].reshape(8, 8)) for t in order[:T])
    head = bytearray(HEAD_INFO + 2 * T)
    struct.pack_into("<H", head, 0, T)
    for p, pal in enumerate(e["pals"]):
        cols = [0] + [int(c[0]) | int(c[1]) << 5 | int(c[2]) << 10 for c in to555(pal)]
        struct.pack_into("<16H", head, HEAD_PAL + 32 * p, *cols)
    head[HEAD_FIG:HEAD_FIG + 16] = bytes(e["table"])
    FL = (0, 0x4000, 0x8000, 0xC000)
    for c in range(len(order)):              # cell c's own tile is tile id c
        t, f = c, 0
        while pos[t] >= T:                   # not stored: its parent
            f ^= rel[t]
            t = parent[t]
        struct.pack_into("<H", head, HEAD_MAP + 2 * c, pos[t] | FL[f])
    for k, t in enumerate(order[:T]):
        v = (1 + int(e["grp"][t])) << 10
        if k >= NTILES:
            assert pos[parent[t]] < k
            v |= pos[parent[t]] | FL[rel[t]]
        struct.pack_into("<H", head, HEAD_INFO + 2 * k, v)
    return bytes(head), tiles, T, full, err(T)


class Rom:
    """first fit in AREAS; nothing crosses a bank"""
    def __init__(self):
        self.data = [bytearray() for _ in AREAS]

    def put(self, blob):
        for a, (name, start, size) in enumerate(AREAS):
            d = self.data[a]
            at = start + len(d)
            if (at & 0xFFFF) + len(blob) > 0x10000:
                at = (at + 0xFFFF) & ~0xFFFF
            if at + len(blob) <= start + size:
                d += bytes(at - start - len(d)) + blob
                return at
        raise SystemExit("gba_battle_bg.py: the battle backgrounds do not fit")


def main():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    g = open(sys.argv[1], "rb").read()
    figures = np.array([(c & 31, c >> 5 & 31, c >> 10 & 31) for c in
                        struct.unpack("<16H", open(sys.argv[2], "rb").read() + open(sys.argv[3], "rb").read())]) * 255 / 31
    outdir = sys.argv[4]
    os.makedirs(outdir, exist_ok=True)
    rom = Rom()
    ptr, seen = {}, {}
    todo = [i for i in range(COUNT) if i not in KEEP_SNES]
    with mp.get_context("fork").Pool(min(8, os.cpu_count() or 1)) as pool:
        done = pool.starmap(encode_bg, [(g, i, figures) for i in todo], 1)
    for i, (head, tiles, T, full, now) in zip(todo, done):
        key = head + tiles
        if key in seen:                      # the same picture (12 and 32)
            ptr[i] = ptr[seen[key]]
            continue
        seen[key] = i
        head = bytearray(head)
        for c in range((T + CHUNK - 1) // CHUNK):
            a = rom.put(tiles[c * CHUNK * 32:(c + 1) * CHUNK * 32])
            struct.pack_into("<HB", head, HEAD_CH + 3 * c, a & 0xFFFF, a >> 16)
        ptr[i] = rom.put(bytes(head))
        print(f"battle bg {i:2d}: {T} tiles, rms {now:.1f} (all 640: {full:.1f})")
    lines = ["; generated by tools/gba_battle_bg.py: Advance's battle backgrounds",
             "BattleBGUPtrs:"]
    for i in range(COUNT):
        lines.append(f"        .faraddr ${ptr[i]:06x}" if i in ptr else "        .faraddr 0")
    for a, (name, start, size) in enumerate(AREAS):
        fn = "battle_bg_u.dat" if a == 0 else f"battle_bg_u{a + 1}.dat"
        open(os.path.join(outdir, fn), "wb").write(rom.data[a])
        lines.append(f'        .assert {name} = ${start:06x}, error, "{name} moved"')
        print(f"{name}: {len(rom.data[a])} of {size} bytes")
    open(os.path.join(outdir, "battle_bg_u.inc"), "w").write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
