"""Advance's battle backgrounds as one progressive tile set (FF5 Ultimate, R4).

The method of FF4 Ultimate's W3b (its tools/gba_battle_bg2.py and
docs/notes/battle_bg_options.md), for FF5's picture (32 x 17 cells, shown
on the SNES's 20 rows):

- the picture is stretched from 136 lines to 160 along its lines (stretch):
  one row more in six, put straight below, made a step in every slanting line
  (the floors' joints wobbled; user, build 30);
- three palettes are fitted from Advance's own palette rows: its six rows are
  split between them (every split tried, the best refined), each side fitted
  to 15 colours on the 5-bit grid by weighted k-means on its unique colours,
  then each cell drawn in its best palette. FF4 has room for two; here no
  formation uses more than three of the monsters' four palettes, so one is
  always free (two palettes: error 8.3 with all the tiles, three: 5.4);
- the tiles are put in order by greedy elimination: the tile whose cells
  lose least by moving to another surviving tile (in any flip) is removed
  and that move is its parent. For any budget N the cells whose tile is
  past N follow the parents: one tile set serves every budget. Lines count
  apart from their colours (lines): a faint joint on a dark floor is a small
  difference, and was the first thing lost.

Differences are weighted by brightness (LUMA).
"""
import itertools
import struct

import numpy as np

import gba_battle_bg as bg1

LUMA = np.sqrt(np.array([0.30, 0.59, 0.11]) * 3)
ROWS = 20                                   # the SNES battle field: 160 lines


def flips(t):
    """(n, 64, 3) tiles -> (n, 4, 64, 3): as is, h-flip, v-flip, both."""
    a = t.reshape(-1, 8, 8, 3)
    return np.stack([a, a[:, :, ::-1], a[:, ::-1], a[:, ::-1, ::-1]], 1).reshape(len(t), 4, 64, 3)


def blur(a, s):
    """gaussian blur of a plane"""
    r = int(3 * s + 0.5)
    k = np.exp(-np.arange(-r, r + 1) ** 2 / (2 * s * s))
    k /= k.sum()
    for ax in (0, 1):
        p = np.pad(a, [(r, r) if i == ax else (0, 0) for i in range(2)], mode="edge")
        a = sum(k[j] * np.take(p, range(j, j + a.shape[ax]), ax) for j in range(2 * r + 1))
    return a


def gradient(img):
    """The brightness's slopes, by the local contrast (a faint line counts as a
    strong one)."""
    y = (img * np.array([0.30, 0.59, 0.11])).sum(-1)
    gx, gy = np.zeros_like(y), np.zeros_like(y)
    gx[:, 1:-1] = (y[:, 2:] - y[:, :-2]) / 2
    gy[1:-1] = (y[2:] - y[:-2]) / 2
    n = np.sqrt(blur(gx * gx + gy * gy, 4)) + 2
    return y, gx / n, gy / n


def slant(img):
    """How far the picture's lines go sideways in one row, at each pixel."""
    _, gx, gy = gradient(img)
    return np.clip(-blur(gx * gy, 2) / (blur(gx * gx, 2) + 0.03), -4, 4)


SHARP = 2.5         # 1: rows mixed by their share of the new one; more: crisper


def stretch(img, height):
    """img with more rows, each made of the rows it covers moved sideways along
    the lines to its own place."""
    h, w, _ = img.shape
    d = slant(img)
    out = np.zeros((height, w, 3))
    for y in range(height):
        a, b = y * h / height, (y + 1) * h / height
        c = (a + b) / 2 - 0.5                   # the new row's middle
        q = min(max(c, 0), h - 1)
        f = q - int(q)
        dc = d[int(q)] * (1 - f) + d[min(h - 1, int(q) + 1)] * f
        total = 0
        for r in range(int(a), min(h - 1, int(np.ceil(b) - 1)) + 1):
            wt = (min(b, r + 1) - max(a, r)) ** SHARP
            x = np.arange(w) + dc * (r - c)
            x0 = np.floor(x).astype(int)
            u = np.clip((x - x0 - 0.5) * 1.6 + 0.5, 0, 1)[:, None]
            out[y] += wt * (img[r, np.clip(x0, 0, w - 1)] * (1 - u) + img[r, np.clip(x0 + 1, 0, w - 1)] * u)
            total += wt
        out[y] /= total
    return out


def picture(g, i):
    """Advance's picture stretched to the SNES battle field's 160 lines."""
    return np.round(np.clip(stretch(bg1.render(g, i).astype(float), ROWS * 8), 0, 255))


LINE = 30.0         # what a line is worth beside the colours


def lines(img):
    """The picture's lines (not its grain): thin detail by the local contrast,
    where the slopes around agree on a direction."""
    y, gx, gy = gradient(img)
    xx, yy, xy = blur(gx * gx, 2), blur(gy * gy, 2), blur(gx * gy, 2)
    agree = np.sqrt((xx - yy) ** 2 + 4 * xy ** 2) / (xx + yy + 0.05)
    thin = blur(y, 0.6) - blur(y, 2.5)
    return thin / (np.sqrt(blur(thin * thin, 6)) + 1.5) * agree ** 2


def rows_of(g, i):
    """Advance's palette row under each cell of the resampled picture."""
    pm = struct.unpack_from("<I", g, bg1.TABLE + 12 * i + 4)[0] - 0x08000000
    n = struct.unpack_from("<I", g, pm + 4)[0]
    gba = [e >> 12 for e in struct.unpack_from(f"<{n}H", g, pm + 12)]
    src_rows = n // 32
    out = []
    for r in range(ROWS):
        sr = min(src_rows - 1, int((r * 8 + 4) * src_rows * 8 / (ROWS * 8)) // 8)
        out += gba[sr * 32:sr * 32 + 32]
    return np.array(out)


def cells(img):
    h = img.shape[0] // 8
    return img.reshape(h, 8, 32, 8, 3).transpose(0, 2, 1, 3, 4).reshape(h * 32, 64, 3)


def snap(c):
    """SNES colours: 5 bits a channel, as Advance's (value * 255 / 31)."""
    return np.round(np.clip(np.round(np.asarray(c) / 255 * 31), 0, 31) * 255 / 31)


def wkmeans(cols, w, k, restarts=4, it=40, seed=0):
    """Weighted k-means on unique colours (brightness-weighted space),
    k-means++ starts; the best of the restarts, snapped to the grid."""
    x = cols * LUMA
    if len(x) <= k:
        p = snap(cols)
        return np.concatenate([p, np.repeat(p[:1], k - len(p), 0)]) if len(p) < k else p
    rng = np.random.default_rng(seed)
    best, best_e = None, np.inf
    for _ in range(restarts):
        c = [x[rng.choice(len(x), p=w / w.sum())]]
        for _ in range(k - 1):
            d = np.min([((x - cc) ** 2).sum(1) for cc in c], 0) * w
            c.append(x[rng.choice(len(x), p=d / d.sum())] if d.sum() > 0 else x[rng.integers(len(x))])
        c = np.array(c)
        for _ in range(it):
            a = ((x[:, None] - c[None]) ** 2).sum(-1).argmin(1)
            nc = np.array([np.average(x[a == j], 0, w[a == j]) if (a == j).any() else c[j]
                           for j in range(k)])
            if np.allclose(nc, c):
                break
            c = nc
        p = snap(c / LUMA)
        e = (((x[:, None] - (p * LUMA)[None]) ** 2).sum(-1).min(1) * w).sum()
        if e < best_e:
            best, best_e = p, e
    return best


def tile_err(t, P):
    d = (((t[:, :, None] - P[None, None]) * LUMA) ** 2).sum(-1)
    return d.min(-1).sum(-1)


def fit_pal(t, restarts):
    cols, w = np.unique(np.round(t.reshape(-1, 3)), axis=0, return_counts=True)
    return wkmeans(cols, w.astype(float), 15, restarts)


def splits(used, k):
    """The ways to share Advance's palette rows out among k palettes."""
    seen = set()
    for t in itertools.product(range(k), repeat=len(used)):
        names = {}
        c = tuple(names.setdefault(x, len(names)) for x in t)
        if c not in seen:
            seen.add(c)
            yield dict(zip(used, c))


def palettes(src, rows, k=3, top=12, iters=12):
    """k palettes of 15 colours and each cell's palette. As FF4 Ultimate
    since 2026-12-18: every split of Advance's rows with a quick fit, then
    the best ones refined (colours from their cells, cells to their best
    palette) until the cells stay; the lowest error seen wins."""
    def fit(grp, restarts):
        return [fit_pal(src[grp == p], restarts) if (grp == p).any()
                else snap(np.repeat(src[:1, 0], 15, 0)) for p in range(k)]

    def errs(pals):
        return np.stack([tile_err(src, P) for P in pals], 1)

    quick = []
    for side in splits(sorted(set(rows.tolist())), k):
        grp = np.array([side[r] for r in rows])
        quick.append((errs(fit(grp, 1)).min(1).sum(), grp))
    quick.sort(key=lambda c: c[0])
    best = None
    for _, grp in quick[:top]:
        for _ in range(iters):
            pals = fit(grp, 4)
            e = errs(pals)
            if best is None or e.min(1).sum() < best[0]:
                best = (e.min(1).sum(), pals, e.argmin(1))
            if (e.argmin(1) == grp).all():
                break
            grp = e.argmin(1)
    return best[1], best[2]


def stand_in(pals, colours):
    """The palette that stands best for the figures' (colours 1-15 of the
    SNES's palette for toads, minis and the Doom count) goes last, with the
    colour index for each: (order of the palettes, 16 indices)."""
    err = [(((colours[1:, None] - P[None]) * LUMA) ** 2).sum(-1) for P in pals]
    last = min(range(len(pals)), key=lambda p: err[p].min(1).sum())
    order = [p for p in range(len(pals)) if p != last] + [last]
    return order, [0] + (err[last].argmin(1) + 1).tolist()


def quantise(src, pals, grp):
    """Each cell in its palette: colour indices 1-15 and the colours."""
    pals = np.stack(pals)
    d = (((src[:, :, None] - pals[grp][:, None]) * LUMA) ** 2).sum(-1)
    idx = d.argmin(-1)
    return idx + 1, pals[grp[:, None], idx]


def progressive(src, rgb, keep, line):
    """Greedy elimination over the cells' own (quantised) tiles.

    line: the source's lines, (n, 64) (each tile carries its own cell's).
    Returns order (tile ids, the kept ones first, then the removed ones,
    last removed first), parent and relflip per tile id (-1 for the kept)."""
    n = len(rgb)
    ln = line[..., None] * LINE
    sf = np.concatenate([src * LUMA, ln], -1).reshape(n, -1)
    fl = flips(np.repeat(ln, 3, -1))[..., :1]
    cf = np.concatenate([flips(rgb) * LUMA, fl], -1).reshape(n * 4, -1)
    D = ((sf ** 2).sum(1)[:, None] - 2 * sf @ cf.T + (cf ** 2).sum(1)[None]).reshape(n, n, 4)
    D = np.maximum(D, 0)
    tile = np.arange(n)
    flip = np.zeros(n, int)
    alive = np.ones(n, bool)
    parent = -np.ones(n, int)
    rel = np.zeros(n, int)
    XOR = np.array([[f ^ g for g in range(4)] for f in range(4)])
    FL = np.concatenate([flips(rgb) * LUMA, fl], -1)

    def cost(r):
        m = np.nonzero(tile == r)[0]
        if not len(m):                       # no cells: the nearest tile
            d = ((FL[r, 0][None, None] - FL) ** 2).sum((-1, -2))
            d[~alive] = np.inf
            d[r] = np.inf
            q, g = np.unravel_index(d.argmin(), d.shape)
            return 0.0, int(q), int(g)
        now = D[m, r, flip[m]].sum()
        tot = np.zeros((n, 4))
        for f in range(4):
            mf = m[flip[m] == f]
            if len(mf):
                tot += D[mf].sum(0)[:, XOR[f]]
        tot[~alive] = np.inf
        tot[r] = np.inf
        q, g = np.unravel_index(tot.argmin(), tot.shape)
        return float(tot[q, g] - now), int(q), int(g)

    best = {r: cost(r) for r in range(n)}
    removed = []
    while alive.sum() > keep:
        r = min((r for r in range(n) if alive[r]), key=lambda r: best[r][0])
        _, q, g = best[r]
        alive[r] = False
        parent[r], rel[r] = q, g
        m = tile == r
        tile[m] = q
        flip[m] ^= g
        removed.append(r)
        del best[r]
        for s in list(best):
            if s == q or best[s][1] == r:
                best[s] = cost(s)
    order = [r for r in range(n) if alive[r]] + removed[::-1]
    return order, parent, rel


def resolve(order, parent, rel, budget):
    """Cell -> (tile id, flip) at this budget (the parents followed)."""
    pos = np.empty(len(order), int)
    pos[order] = np.arange(len(order))
    out = []
    for c in range(len(order)):
        t, f = c, 0
        while pos[t] >= budget:
            f ^= rel[t]
            t = parent[t]
        out.append((t, f))
    return out


def shown(rgb, res):
    fl = flips(rgb)
    return np.array([fl[t, f] for t, f in res])


def rms(a, b):
    return float(np.sqrt((((a - b) * LUMA) ** 2).sum(-1).mean()))


def encode(g, i, keep, figures):
    pic = picture(g, i)
    src = cells(pic)
    line = cells(np.repeat(lines(pic)[..., None], 3, -1))[..., 0]
    pals, grp = palettes(src, rows_of(g, i))
    order, table = stand_in(pals, figures)
    pals = [pals[p] for p in order]
    grp = np.argsort(order)[grp]
    idx, rgb = quantise(src, pals, grp)
    order, parent, rel = progressive(src, rgb, keep, line)
    return dict(src=src, pals=pals, grp=grp, idx=idx, rgb=rgb, table=table,
                order=order, parent=parent, rel=rel)
