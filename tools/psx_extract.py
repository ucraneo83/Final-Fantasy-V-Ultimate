"""Extract files from a PSX MODE2/2352 .bin as raw 2352-byte sectors (for ffmpeg's psxstr demuxer).

Usage: python3 -I psx_extract.py <disc.bin> <out_dir> <LBA:SIZE:NAME> ...
"""
import os
import sys

SECTOR = 2352
disc, out_dir = sys.argv[1], sys.argv[2]
os.makedirs(out_dir, exist_ok=True)
with open(disc, "rb") as f:
    for spec in sys.argv[3:]:
        lba, size, name = spec.split(":")
        n = (int(size) + 2047) // 2048
        f.seek(int(lba) * SECTOR)
        data = f.read(n * SECTOR)
        path = os.path.join(out_dir, name)
        with open(path, "wb") as o:
            o.write(data)
        print(f"{name}: {n} sectors -> {path}")
