#!/usr/bin/env python3
"""Advance's repainted battle backgrounds for the Ultimate build (P5b).

usage: gba_battle_bg.py <gba rom> <outdir>

Advance's table 0x1305F8 has 34 entries in the SNES's order, three pointers
each: LZ77 tiles (header 1, 544 4bpp tiles), a 32 x 17 tilemap (header 2,
palette in bits 12-15) and up to 96 colours (header 3). The SNES battle
screen gives a background two palettes (BG palettes 1 and 2: monsters use
4-7, the target flash 3, the text layer 0) and here 208 tiles: VRAM
$0800-$0FFF (128), and rows 0-19 of BG2's unused lower tilemap screens,
$1800-$1A7F and $1C00-$1E7F (40 each). From about row 22 those screens
are shown below the battle field by the HDMA (the menu windows' top edge
is at $1F80-$1FFF), so rows 20-31 stay as they are.
So each background is reduced (tools/gba_battle_bg2.py, FF4 Ultimate's
method; measured on background 0, RMS to Advance's picture: 37 before, 28
now with the same 208 tiles):

- the picture (256 x 136) is resampled to the SNES's 160 lines (rows 17-19
  used to repeat row 16: a band of streaks at the bottom);
- two palettes of 15 colours fitted from Advance's own six palette rows;
- its 640 tiles become 208 by greedy elimination (the tile whose cells lose
  least by moving to another tile, in any flip, goes first), differences
  weighted by brightness: the detailed rows (skylines, tree lines) keep
  their tiles and flat ground gives them up.

Advance's backgrounds are still pictures (its loader sets up no tile or
palette animation, only the back-attack mirror), so the eight the SNES
animates (4, 7, 11, 20, 22, 23, 26) are converted too and the SNES's
animation is turned off for them (BattleBGUAnim_ext). Kept as the SNES's
art: the airship deck (18: its fine lines do not survive 208 tiles, and
the SNES's own is close to Advance's and animated) and Neo Exdeath's (31,
Advance's 32 x 32 special case).

Outputs battle_bg_u.dat (records: 256 SNES 4bpp tiles, 640 tilemap words
ready for VRAM, 2 x 16 colours) and battle_bg_u.inc (BattleBGU pointers, 0
for the SNES's art).
"""
import os
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

TABLE = 0x1305F8
COUNT = 34
KEEP_SNES = {18, 31}
NTILES = 208
RECORD = 256 * 32 + 640 * 2 + 64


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


def kmeans(X, k, it=15, seed=1):
    rng = np.random.default_rng(seed)
    C = X[rng.choice(len(X), min(k, len(X)), replace=False)].astype(np.float64)
    for _ in range(it):
        a = ((X[:, None, :] - C[None]) ** 2).sum(-1).argmin(1)
        for j in range(len(C)):
            m = X[a == j]
            if len(m):
                C[j] = m.mean(0)
    return C


def to555(c):
    return np.round(np.clip(c, 0, 255) / 255 * 31).astype(int)


def from555(c5):
    return np.round(c5 * 255 / 31)


def convert(im):
    """-> tiles (NTILES x 8 x 8 colour indices 1-15), palettes (2 x 15 x 3,
    5-bit), map (640 x (tile, flip, palette))"""
    H, W = 20, 32
    im = np.concatenate([im, np.repeat(im[-8:], 3, 0)], 0)[:H * 8]
    T = im.reshape(H, 8, W, 8, 3).transpose(0, 2, 1, 3, 4).reshape(H * W, 64, 3)
    feat = np.concatenate([T.mean(1), T.std(1)], 1)
    ga = kmeans(feat, 2)
    a = ((feat[:, None] - ga[None]) ** 2).sum(-1).argmin(1)
    for _ in range(4):
        pals = []
        for p in range(2):
            px = T[a == p].reshape(-1, 3)
            if len(px) == 0:
                px = T.reshape(-1, 3)
            pals.append(from555(to555(kmeans(px[::3], 15))))
        err = np.stack([((T[:, :, None, :] - pals[p][None, None]) ** 2).sum(-1).min(-1).sum(1)
                        for p in range(2)], 1)
        a = err.argmin(1)
    idx = np.zeros((len(T), 64), dtype=int)
    Q = np.zeros_like(T)
    for p in range(2):
        sel = a == p
        if sel.any():
            k = ((T[sel][:, :, None, :] - pals[p][None, None]) ** 2).sum(-1).argmin(-1)
            idx[sel] = k
            Q[sel] = pals[p][k]

    def flips(t):
        t = t.reshape(8, 8, -1)
        return [t, t[:, ::-1], t[::-1], t[::-1, ::-1]]
    F = np.stack([np.stack([f.reshape(-1) for f in flips(t)]) for t in Q])
    X = F[:, 0]
    med = np.random.default_rng(1).choice(len(X), NTILES, replace=False)
    for _ in range(8):
        d = ((F[:, :, None, :] - X[med][None, None]) ** 2).sum(-1)
        best = d.min(1)
        asg = best.argmin(1)
        newmed = []
        for j in range(NTILES):
            mem = np.nonzero(asg == j)[0]
            if len(mem) == 0:
                newmed.append(med[j])
                continue
            mean = np.stack([F[m][d[m, :, j].argmin()] for m in mem]).mean(0)
            newmed.append(mem[((X[mem] - mean) ** 2).sum(1).argmin()])
        med = np.array(newmed)
    d = ((F[:, :, None, :] - X[med][None, None]) ** 2).sum(-1)
    mp = []
    for n in range(len(X)):
        f, j = np.unravel_index(d[n].argmin(), d[n].shape)
        mp.append((j, f, a[med[j]]))
    tiles = [idx[m].reshape(8, 8) + 1 for m in med]
    return tiles, [to555(p) for p in pals], mp


def convert2(g, i):
    """as convert(), by tools/gba_battle_bg2.py"""
    import gba_battle_bg2 as bg2
    e = bg2.encode(g, i, NTILES)
    order = e["order"][:NTILES]
    slot = {t: j for j, t in enumerate(order)}
    tiles = [e["idx"][t].reshape(8, 8) for t in order]
    mp = [(slot[t], f, int(e["grp"][t]))
          for t, f in bg2.resolve(e["order"], e["parent"], e["rel"], NTILES)]
    return tiles, [to555(p) for p in e["pals"]], mp


def snes_tile(px):
    out = bytearray(32)
    for y in range(8):
        for x in range(8):
            v = int(px[y, x])
            for pl in range(4):
                if v >> pl & 1:
                    out[(16 if pl >= 2 else 0) + 2 * y + (pl & 1)] |= 0x80 >> x
    return bytes(out)


def record(tiles, pals, mp):
    out = b"".join(snes_tile(t) for t in tiles) + bytes(32 * (256 - len(tiles)))
    for j, f, p in mp:
        v = 0x80 + j if j < 128 else 0x180 + j - 128 if j < 168 else 0x1C0 + j - 168
        v |= (1 + p) << 10
        v |= {0: 0, 1: 0x4000, 2: 0x8000, 3: 0xC000}[f]
        out += struct.pack("<H", v)
    for p in pals:
        cols = [0] + [int(c[0]) | int(c[1]) << 5 | int(c[2]) << 10 for c in p]
        out += struct.pack("<16H", *cols)
    assert len(out) == RECORD
    return out


def main():
    g = open(sys.argv[1], "rb").read()
    outdir = sys.argv[2]
    os.makedirs(outdir, exist_ok=True)
    data = bytearray()
    lines = ["; generated by tools/gba_battle_bg.py: Advance's battle backgrounds",
             "BattleBGUPtrs:"]
    for i in range(COUNT):
        if i in KEEP_SNES:
            lines.append("        .faraddr 0")
            continue
        rec = record(*convert2(g, i))
        if (len(data) & 0xFFFF) + len(rec) > 0x10000:     # one bank each
            data += bytes(0x10000 - (len(data) & 0xFFFF))
        lines.append(f"        .faraddr BattleBGU + ${len(data):05x}")
        data += rec
    open(os.path.join(outdir, "battle_bg_u.dat"), "wb").write(data)
    open(os.path.join(outdir, "battle_bg_u.inc"), "w").write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
