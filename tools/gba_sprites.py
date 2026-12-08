"""Battle sprites and palettes of Advance's four new jobs (FF5 Ultimate, P3c).

Writes, in the SNES formats (build/gba, never committed: GBA graphics):

  battle_char_new.4bpp   5 characters x 4 jobs (22-25) x $600: 48 SNES
                         4bpp tiles per job, the layout of src/gfx/
                         battle_char_gfx
  battle_char_pal_new.pal 5 x 4 x 32 bytes: one 16-color palette per job

GBA data (docs/gba_map.md):
  0x130008  130 pointers to LZ77 blocks (BIOS format), 26 per character in
            Advance's job order (SNES jobs 0-19, Necromancer, Oracle,
            Cannoneer, Gladiator, Mime, Freelancer); each block is an 8-byte
            header (u32 1, u32 tile count 57) and 57 packed 4bpp tiles.
            The 48 SNES tiles are GBA tiles TILE_ORDER (checked against all
            110 SNES sheets: 113 of 114 equal, one Lenna sheet redrawn).
  0x23EDC6  palette records of 40 bytes (6-byte header, 16 colors, 2
            bytes), 26 per character except Galuf (21: no new jobs).
Galuf never takes Advance's jobs (nor Mime there): Advance points those
entries at an empty sheet. Ultimate gives him his SNES Mime sheet and
palette (arguments 3 and 4, ripped SNES files).

Usage: python3 -I gba_sprites.py <gba> <outdir> <galuf_mime.4bpp> <galuf_mime.pal>
"""
import os
import struct
import sys

SPRITE_PTRS = 0x130008
PAL_BASE = 0x23EDC6
PAL_FIRST = [0, 26, None, 73, 99]      # first palette record of each character
TILE_ORDER = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 14, 15, 16, 17, 18, 19,
              20, 21, 22, 24, 26, 27, 28, 29, 30, 32, 33, 34, 35, 36, 37, 38,
              39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 53, 54]


def lz77(g, p):
    assert g[p] == 0x10
    n = g[p + 1] | g[p + 2] << 8 | g[p + 3] << 16
    out = bytearray()
    q = p + 4
    while len(out) < n:
        f = g[q]
        q += 1
        for b in range(8):
            if len(out) >= n:
                break
            if f & (0x80 >> b):
                a, c = g[q], g[q + 1]
                q += 2
                d = ((a & 15) << 8 | c) + 1
                for _ in range((a >> 4) + 3):
                    out.append(out[-d])
            else:
                out.append(g[q])
                q += 1
    return bytes(out)


def gba2snes(t):
    """32-byte packed 4bpp tile -> SNES planar 4bpp."""
    out = bytearray(32)
    for y in range(8):
        px = []
        for x in range(4):
            v = t[4 * y + x]
            px += [v & 15, v >> 4]
        for x in range(8):
            v, b = px[x], 7 - x
            out[2 * y] |= (v & 1) << b
            out[2 * y + 1] |= (v >> 1 & 1) << b
            out[16 + 2 * y] |= (v >> 2 & 1) << b
            out[16 + 2 * y + 1] |= (v >> 3 & 1) << b
    return bytes(out)


def main():
    g = open(sys.argv[1], "rb").read()
    outdir = sys.argv[2]
    galuf_gfx = open(sys.argv[3], "rb").read()
    galuf_pal = open(sys.argv[4], "rb").read()
    assert g[0xAC:0xB0] == b"BZ5E", "not FF5 Advance (USA)"
    gfx = bytearray()
    pal = bytearray()
    for c in range(5):
        for k in range(20, 24):                 # Advance's new jobs
            if PAL_FIRST[c] is None:
                gfx += galuf_gfx
                pal += galuf_pal
                continue
            p = struct.unpack("<I", g[SPRITE_PTRS + 4 * (26 * c + k):][:4])[0] - 0x08000000
            d = lz77(g, p)
            assert d[4] == 57, hex(p)
            for t in TILE_ORDER:
                gfx += gba2snes(d[8 + 32 * t:8 + 32 * t + 32])
            r = PAL_BASE + 40 * (PAL_FIRST[c] + k)
            pal += g[r + 6:r + 38]
    assert len(gfx) == 20 * 0x600 and len(pal) == 20 * 32
    open(os.path.join(outdir, "battle_char_new.4bpp"), "wb").write(gfx)
    open(os.path.join(outdir, "battle_char_pal_new.pal"), "wb").write(pal)


if __name__ == "__main__":
    main()
