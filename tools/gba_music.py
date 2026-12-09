#!/usr/bin/env python3
"""Music Player data (P6, ex/music.asm) from the FF5 Advance ROM.

Advance's music player titles: 68 ASCII strings, pointers at 0x70953C, in
Advance's list order. That order is the SNES song order (include/sound/
song_script.inc) less Silence ($11) and the three ambient sounds ($45-$47),
with three songs moved to the end (Run! $31, Spreading Grand Wings $1D, The
Day Will Come $3E): SNES_SONG below. Checked against the SNES events that
play them (the pirates $04, the Adamantite fanfare $29, Exdeath's entrance
$2D, the comic scenes' What? $25, Bahamut's Book of Sealings $24).

Writes build/gba/music_u.inc (Advance's titles: never commit):
MUSIC_COUNT, MusicSongTbl (SNES song per entry), MusicTitlePtrs and the
titles in FF5U menu codes, the screen's labels.

Usage: python3 -I tools/gba_music.py <gba rom> <outdir>
"""
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ff5u_charmap  # noqa: E402

TITLES = 0x70953C
COUNT = 68
SNES_SONG = (list(range(0x00, 0x11)) + list(range(0x12, 0x1D)) +
             list(range(0x1E, 0x31)) + list(range(0x32, 0x3E)) +
             list(range(0x3F, 0x45)) + [0x31, 0x1D, 0x3E])
assert len(SNES_SONG) == COUNT and len(set(SNES_SONG)) == COUNT


def main():
    rom, outdir = sys.argv[1:3]
    g = open(rom, "rb").read()
    cc = ff5u_charmap.char_codes(g)

    def enc(s):
        bad = [ch for ch in s if ch not in cc]
        if bad:
            raise SystemExit(f"gba_music: no menu glyph for {bad} in {s!r}")
        return [cc[ch] for ch in s] + [0]

    out = ["; music player data (tools/gba_music.py; Advance's titles: never commit)",
           f"MUSIC_COUNT = {COUNT}", "", "MusicSongTbl:"]
    out += ["        .byte   " + ",".join(f"${s:02x}" for s in SNES_SONG[k:k + 16])
            for k in range(0, COUNT, 16)]
    out += ["MusicTitlePtrs:"]
    out += [f"        .addr   MusicTitle{i}" for i in range(COUNT)]

    def line(label, codes):
        out.append(f"{label}:")
        for k in range(0, len(codes), 16):
            out.append("        .byte   " + ",".join(f"${c:02x}" for c in codes[k:k + 16]))

    for i in range(COUNT):
        p = struct.unpack_from("<I", g, TITLES + 4 * i)[0] - 0x08000000
        s = g[p:g.index(b"\0", p)].decode("latin1")
        line(f"MusicTitle{i}", enc(s))
    line("MusicTxtTitle", enc("Music Player"))
    line("MusicTxtNow", enc("Now playing"))
    open(os.path.join(outdir, "music_u.inc"), "w").write("\n".join(out) + "\n")


if __name__ == "__main__":
    main()
