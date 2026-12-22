#!/usr/bin/env python3
"""The achievements' icons (ex/achieve.asm), as FF6 Ultimate's: a medal around
art from the game, one for each of the 95.

Everything is read at build time from the user's ROMs (never committed):
Advance's monsters (their heads, close up), the SNES's battle, field and
vehicle sprites, pixel for pixel. The rim tells the steps of a series: bronze,
silver, gold, platinum, violet. The coin, the piano, the chest are drawn here.
assets/achievements/NN.png (01-95, untracked) takes the place of an icon.

Writes <outdir>/achieve_icons.dat: per icon 9 tiles of 4bpp (24 x 24, three
rows of three), then all the palettes: per icon 16 colours, then 16 for a
locked one (dark, grey).

Usage: python3 -I gen_achieve_icons.py <gba> <outdir> [sheet.png]
"""
import os
import struct
import sys

from PIL import Image, ImageDraw, ImageEnhance

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import gba_monsters  # noqa: E402

GFX = os.path.join(ROOT, "src", "gfx")
ICON, COUNT = 24, 95

# rims: dark, middle, light
RIMS = {
    "red": ((64, 8, 8), (176, 32, 32), (240, 128, 96)),
    "bronze": ((56, 28, 8), (168, 96, 40), (232, 168, 104)),
    "silver": ((40, 44, 56), (136, 144, 168), (224, 232, 248)),
    "gold": ((64, 40, 8), (200, 150, 40), (250, 220, 120)),
    "platinum": ((16, 56, 64), (72, 168, 184), (192, 248, 248)),
    "violet": ((40, 8, 64), (136, 56, 184), (216, 160, 248)),
}

BARTZ, LENNA, GALUF, FARIS, KRILE = range(5)
KNIGHT, MONK, THIEF, DRAGOON, NINJA, SAMURAI, BERSERKER, RANGER, MYSTIC, WHITE, BLACK, TIME, SUMMONER, \
    BLUE, RED, BEAST, CHEMIST, GEOMANCER, BARD, DANCER, MIME, FREELANCER, NECRO, ORACLE, CANNON, GLADIATOR = range(26)


def lead(who, rim):                    # a hero, as a freelancer
    return job(who, FREELANCER, rim)


def job(who, j, rim="red"):
    return "job", (who, j), rim


def mon(k, rim="red", crop=None):      # Advance's monster k (bosses: 512 on)
    return "mon", (k, crop), rim        # crop: x, y, side (a head)


def face(who, crop, rim="red"):         # a portrait of Advance's dialogues
    return "face", (who, crop), rim


def field(k, rim="red", hue=None):     # a field sprite's frame
    return "field", (k, hue), rim


def craft(k, rim="red"):
    return "craft", k, rim


def drawn(what, rim="red"):
    return "drawn", what, rim


CRYSTAL, BOOK, MOOGLE, KELGER, GHIDO, CID, DWARF, OMEGA = 92, 536, 264, 272, 288, 368, 256, 40
DRAKE, AIRSHIP, SUBMARINE = 10, 26, 32
ART = [
    lead(BARTZ, "gold"),                                # the master achievement
    mon(634),                         # Syldra
    field(CRYSTAL, hue="wind"),
    lead(FARIS, "red"),
    mon(1, "bronze"),                                   # Killer Bee: 100 enemies
    craft(DRAKE),
    lead(BARTZ, "bronze"), lead(LENNA, "bronze"), lead(GALUF, "bronze"), lead(FARIS, "bronze"),     # level 10
    field(CRYSTAL, hue="water"),
    field(BOOK, "bronze"),                              # 10 %
    field(CID),
    drawn("coin", "bronze"),
    mon(525, "silver"),                     # Sandworm: 300 enemies
    field(CRYSTAL, hue="fire"),
    field(560),                                         # the pendant
    craft(AIRSHIP),
    field(CRYSTAL, hue="earth"),
    drawn("coin", "silver"),
    field(37),                                          # the meteor
    lead(BARTZ, "silver"), lead(LENNA, "silver"), lead(FARIS, "silver"), lead(GALUF, "silver"),     # level 25
    face(12, (4, 8, 26)),                               # Gilgamesh
    field(BOOK, "silver"),
    mon(538, "gold"),                     # Manticore: 1,000 enemies
    field(MOOGLE),
    field(KELGER),
    craft(SUBMARINE),
    lead(KRILE, "red"),
    face(12, (5, 12, 21)),                              # Gilgamesh again
    face(13, (2, 4, 28)),                               # Exdeath
    field(GHIDO),
    drawn("coin", "gold"),
    field(570),                                         # a tablet
    field(BOOK, "gold"),
    mon(602, "platinum", (66, 14, 28)),                  # Twintania: 2,000 enemies
    field(DWARF),
    field(580),                                         # a legendary weapon
    mon(585, crop=(17, 11, 21)),                        # Gogo
    mon(588),                         # Halicarnassus
    field(581),                                         # Gilgamesh's sword
    drawn("coin", "platinum"),
    mon(590, crop=(94, 6, 34)),                        # Neo Exdeath
    field(539),                                         # the letter
    drawn("piano"),
    job(LENNA, MONK), job(FARIS, THIEF),
    lead(BARTZ, "gold"), lead(FARIS, "gold"), lead(GALUF, "gold"), lead(LENNA, "gold"),             # level 50
    job(BARTZ, NINJA), job(KRILE, BLUE), job(GALUF, KNIGHT), job(KRILE, WHITE), job(LENNA, RANGER),
    job(BARTZ, BLACK), job(LENNA, SUMMONER), job(KRILE, GEOMANCER), job(KRILE, BERSERKER),
    job(FARIS, MYSTIC), job(BARTZ, BARD), job(KRILE, TIME), job(FARIS, RED), job(GALUF, SAMURAI),
    job(KRILE, BEAST), job(FARIS, DRAGOON), job(LENNA, DANCER), job(BARTZ, CHEMIST),
    mon(617, crop=(8, 0, 76)),                          # Shinryu
    field(OMEGA, hue="steel"),
    job(BARTZ, MIME), job(FARIS, ORACLE), job(KRILE, GLADIATOR), job(BARTZ, CANNON),
    mon(559, crop=(19, 56, 30)),                        # out of the Rift
    lead(BARTZ, "platinum"), lead(LENNA, "platinum"), lead(GALUF, "platinum"), lead(FARIS, "platinum"),  # 75
    mon(655, crop=(20, 8, 48)),                        # Enuo
    field(OMEGA, hue="water"),                          # Mk.II
    lead(BARTZ, "violet"), lead(LENNA, "violet"), lead(GALUF, "violet"), lead(FARIS, "violet"),     # 99
    mon(645, crop=(8, 0, 76)),                        # Neo Shinryu
    job(LENNA, NECRO),
    lead(KRILE, "gold"),                                # every job
    field(188),                                         # the Cloister of the Dead
    field(BOOK, "platinum"),
    drawn("chest"),
]
HUES = {"wind": (0.25, 1.0, 0.5), "water": (0.35, 0.6, 1.0), "fire": (1.0, 0.35, 0.2), "earth": (1.0, 0.75, 0.25),
        "steel": (0.7, 0.7, 0.75)}

# 16 x 16 and smaller, a letter a colour
DRAWN = {
    "coin": ({"k": (72, 40, 0), "g": (248, 200, 56), "l": (255, 244, 176), "d": (184, 120, 24)}, """
.....kkkkk....
...kkgllggkk..
..kglllggggdk.
.kgllgkkkkggdk
.kglgkggggkgdk
kglggkggggggddk
kglggkggkkkgddk
kglggkggggkgddk
.kggggkkkkggdk
.kgggggggggddk
..kggggggdddk.
...kkddddddkk..
.....kkkkk...."""),
    "piano": ({"k": (24, 16, 24), "b": (120, 64, 32), "l": (184, 112, 64), "w": (248, 248, 240), "s": (176, 176, 184)}, """
kkkkkkkkkkkkkkkk
klllllllllllllbk
klbbbbbbbbbbbbbk
klbbbbbbbbbbbbbk
kkkkkkkkkkkkkkkk
kwkwkwwkwkwkwwwk
kwkwkwwkwkwkwwwk
kwwwwwwwwwwwwwwk
kswswswswswswswk
kkkkkkkkkkkkkkkk
klbk........klbk
klbk........klbk
kkkk........kkkk"""),
    "chest": ({"k": (40, 16, 8), "r": (168, 48, 32), "l": (224, 104, 72), "g": (248, 208, 72), "d": (112, 24, 24), "w": (255, 248, 200)}, """
..kkkkkkkkkkkk..
.kglllllllllrgk.
kgllrrrrrrrrrrgk
kglrrrrrrrrrrrgk
kgrrrrrrrrrrrrgk
kggggggggggggggk
kkkkkkkwgkkkkkkk
kggggggggggggggk
kgrrrrkggkrrrdgk
kgrrrrkkkkrrrdgk
kgrrrrrrrrrrddgk
kgrrrrrrrrrdddgk
kggggggggggggggk
.kkkkkkkkkkkkkk."""),
}


def read(*p):
    return open(os.path.join(*p), "rb").read()


def palette(b, n=16):
    return [((v & 31) << 3, (v >> 5 & 31) << 3, (v >> 10 & 31) << 3, 255 if i else 0)
            for i, v in enumerate(struct.unpack_from("<%dH" % n, b))]


def tile(im, b, pal, x0, y0):
    planes = len(b) // 8
    for y in range(8):
        for x in range(8):
            v = (b[2 * y] >> 7 - x & 1) | (b[2 * y + 1] >> 7 - x & 1) << 1
            if planes == 3:
                v |= (b[16 + y] >> 7 - x & 1) << 2
            else:
                v |= (b[16 + 2 * y] >> 7 - x & 1) << 2 | (b[17 + 2 * y] >> 7 - x & 1) << 3
            im.putpixel((x0 + x, y0 + y), pal[v])


def sheet(tiles, pal, wide):
    im = Image.new("RGBA", (wide * 8, (len(tiles) + wide - 1) // wide * 8), (0, 0, 0, 0))
    for i, t in enumerate(tiles):
        tile(im, t, pal, i % wide * 8, i // wide * 8)
    return im


def cut(b, first, n, size):
    return [b[(first + i) * size:(first + i + 1) * size] for i in range(n)]


class Art:
    def __init__(self, gba, outdir):
        self.g, self.out = gba, outdir

    def job(self, a):
        who, j = a
        if j < 22:
            d = read(GFX, "battle_char_gfx", f"gfx_{who * 22 + j:04x}.4bpp")
            p = read(GFX, "battle_char_pal", f"pal_{who * 22 + j:04x}.pal")
        else:
            d = read(self.out, "battle_char_new.4bpp")[(who * 4 + j - 22) * 0x600:]
            p = read(self.out, "battle_char_pal_new.pal")[(who * 4 + j - 22) * 32:]
        return sheet(cut(d, 0, 6, 32), palette(p), 2)

    def mon(self, a):
        tiles, w, h, pal = gba_monsters.gba_gfx(self.g, a[0])
        im = sheet([gba_monsters.snes4(t) for t in tiles[:w * h]], palette(pal), w)
        if a[1]:
            x, y, side = a[1]
            im = im.crop((x, y, x + side, y + side))
        return im

    def face(self, a):
        who, (x, y, side) = a
        g = self.g
        pt, pp = (struct.unpack_from("<I", g, 0x1446E8 + 4 * (6 * who + k))[0] - 0x08000000 for k in (0, 3))
        d = gba_monsters.lz77(g, pt)
        im = sheet([gba_monsters.snes4(d[8 + 32 * t:40 + 32 * t]) for t in range(20)], palette(g[pp + 8:]), 4)
        return im.crop((x, y, x + side, y + side))

    def field(self, a):
        k, hue = a
        im = sheet(cut(read(GFX, "map_sprite.4bpp"), 4 * k, 4, 32),
                   palette(read(GFX, "map_sprite_pal", "map_sprite_0000.pal")), 2)
        if hue:                         # a crystal, Omega: its light in one colour
            px = im.load()
            for y in range(im.height):
                for x in range(im.width):
                    r, g, b, o = px[x, y]
                    if o:
                        v = min(255, int(max(r, g, b) * 0.6 + (r + g + b) / 3 * 0.6))
                        px[x, y] = tuple(min(255, int(v * c + v * v / 255 * 0.35)) for c in HUES[hue]) + (255,)
        return im

    def craft(self, k):
        return sheet(cut(read(GFX, "vehicle.3bpp"), 4 * k, 4, 24),
                     palette(read(GFX, "map_sprite_pal", "map_sprite_001a.pal"), 8), 2)

    def drawn(self, what):
        cols, rows = DRAWN[what]
        rows = rows.split()
        im = Image.new("RGBA", (max(map(len, rows)), len(rows)), (0, 0, 0, 0))
        for y, r in enumerate(rows):
            for x, c in enumerate(r):
                if c != ".":
                    im.putpixel((x, y), cols[c] + (255,))
        return im


def shrink(im, side, light=True):
    """a big picture fitted into the disc; a monster brighter, or it turns to mush"""
    k = side / max(im.size)
    im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    rgb = im.convert("RGB")
    if light:
        rgb = ImageEnhance.Contrast(ImageEnhance.Brightness(rgb).enhance(1.3)).enhance(1.2)
    rgb.putalpha(im.split()[3].point(lambda v: 255 if v >= 96 else 0))
    return rgb


def medal(art, spec):
    kind, a, rim = spec
    im = getattr(art, kind)(a)
    im = im.crop(im.getbbox())
    if kind in ("mon", "face"):
        im = shrink(im, 19, kind == "mon") if max(im.size) > 21 else im
        im = im.crop((0, 0, im.width, min(im.height, 19)))
    elif im.height > 19:                # pixel for pixel: head and body
        im = im.crop((0, 0, im.width, 19))
    dark, mid, light = RIMS[rim]
    out = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
    d = ImageDraw.Draw(out)
    d.ellipse((0, 0, 23, 23), fill=dark + (255,))
    d.ellipse((1, 1, 22, 22), fill=mid + (255,))
    d.arc((1, 1, 22, 22), 150, 300, fill=light + (255,))
    d.ellipse((3, 3, 20, 20), fill=(88, 100, 152, 255) if kind == "mon" else (44, 56, 108, 255))
    mask = Image.new("L", (ICON, ICON), 0)
    ImageDraw.Draw(mask).ellipse((3, 3, 20, 20), fill=255)
    layer = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
    layer.paste(im, ((ICON - im.width) // 2, 3 + max(0, (18 - im.height) // 2)), im)
    clip = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
    clip.paste(layer, (0, 0), Image.composite(layer.split()[3], Image.new("L", (ICON, ICON), 0), mask))
    out.alpha_composite(clip)
    return out


def snes(c):
    return c[0] >> 3 | c[1] >> 3 << 5 | c[2] >> 3 << 10


def convert(im):
    """9 tiles, the palette and the locked one"""
    im = im.convert("RGBA")
    if im.size != (ICON, ICON):
        im = im.resize((ICON, ICON), Image.LANCZOS)
    rgb = Image.new("RGB", im.size)
    rgb.paste(im, mask=im.split()[3])
    q = rgb.quantize(colors=15, method=Image.MEDIANCUT, dither=Image.NONE)
    pal = (q.getpalette() + [0] * 45)[:45]
    cols = [(0, 0, 0)] + [tuple(pal[3 * i:3 * i + 3]) for i in range(15)]
    alpha, px = im.split()[3].load(), q.load()
    idx = [[0 if alpha[x, y] < 128 else px[x, y] + 1 for x in range(ICON)] for y in range(ICON)]
    tiles = bytearray()
    for ty in range(3):
        for tx in range(3):
            rows = [idx[8 * ty + r][8 * tx:8 * tx + 8] for r in range(8)]
            for a in (0, 2):
                for r in rows:
                    for p in (a, a + 1):
                        tiles.append(sum((v >> p & 1) << 7 - x for x, v in enumerate(r)))
    grey = [int((0.30 * r + 0.59 * g + 0.11 * b) * 0.55) for r, g, b in cols]
    return bytes(tiles), struct.pack("<32H", *map(snes, cols), *(snes((v, v, v)) for v in grey))


def main():
    gba, outdir = sys.argv[1:3]
    assert len(ART) == COUNT, len(ART)
    art = Art(open(gba, "rb").read(), outdir)
    gfx, pals, ims = bytearray(), bytearray(), []
    for n, spec in enumerate(ART):
        own = os.path.join(ROOT, "assets", "achievements", f"{n + 1:02d}.png")
        im = Image.open(own) if os.path.exists(own) else medal(art, spec)
        t, p = convert(im)
        gfx += t
        pals += p
        ims.append((t, p))
    open(os.path.join(outdir, "achieve_icons.dat"), "wb").write(gfx + pals)
    if len(sys.argv) > 3:               # a sheet of what the SNES shows
        s = Image.new("RGBA", (16 * 26, 12 * 26), (0, 40, 130, 255))
        for n, (t, p) in enumerate(ims):
            for lock in range(2):
                i = sheet(cut(t, 0, 9, 32), palette(p[32 * lock:]), 3)
                s.alpha_composite(i, (n % 16 * 26 + 1, (n // 16 + 6 * lock) * 26 + 1))
        s.resize((s.width * 4, s.height * 4), 0).convert("RGB").save(sys.argv[3])


if __name__ == "__main__":
    main()
