#!/usr/bin/env python3
"""Every song and every instrument of the Ultimate ROM, found through its own
pointer tables, must be the original's, byte for byte.

  python3 test/music_data.py [ultimate.sfc [original.sfc]]

(each ROM with its .dbg beside it). One song and two instruments lie in
segments of their own; builds 41-43 pointed 102 bytes past them, and mounting
the black chocobo stopped the game.
"""
import os, re, sys

SONGS, SAMPLES = 72, 35
NAMES = ("SongScriptPtrs", "SampleBRRPtrs", "SongSamples")


class Rom:
    def __init__(self, path):
        self.data = open(path, "rb").read()
        self.sym = {}
        for line in open(os.path.splitext(path)[0] + ".dbg"):
            m = re.match(r'sym\t.*name="(\w+)",.*val=0x([0-9A-F]+)', line)
            if m and m[1] in NAMES:
                self.sym.setdefault(m[1], int(m[2], 16) - 0xC00000)
        missing = [n for n in NAMES if n not in self.sym]
        if missing:
            sys.exit(f"{path}: no {', '.join(missing)} in its .dbg")

    def block(self, table, i):
        """the block entry i points to, its length word included"""
        p = self.sym[table] + 3 * i
        a = int.from_bytes(self.data[p:p + 3], "little") - 0xC00000
        return self.data[a:a + 2 + int.from_bytes(self.data[a:a + 2], "little")]

    def lists(self):
        a = self.sym["SongSamples"]
        return [self.data[a + 32 * n:a + 32 * n + 32] for n in range(SONGS)]


def main():
    ult = Rom(sys.argv[1] if len(sys.argv) > 1 else "rom/ff5-ult.sfc")
    jp = Rom(sys.argv[2] if len(sys.argv) > 2 else "rom/ff5-jp.sfc")
    bad = [f"song ${n:02x}" for n in range(SONGS)
           if ult.block("SongScriptPtrs", n) != jp.block("SongScriptPtrs", n)]
    bad += [f"instrument ${n + 1:02x}" for n in range(SAMPLES)
            if ult.block("SampleBRRPtrs", n) != jp.block("SampleBRRPtrs", n)]
    bad += [f"instruments of song ${n:02x}"
            for n, (a, b) in enumerate(zip(ult.lists(), jp.lists())) if a != b]
    print("\n".join("DIFFERS " + b for b in bad)
          or f"music: {SONGS} songs, {SAMPLES} instruments as the original")
    return bool(bad)


if __name__ == "__main__":
    sys.exit(main())
