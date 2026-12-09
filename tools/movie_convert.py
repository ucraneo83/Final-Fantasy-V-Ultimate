"""Convert the PSX FF5 movies (raw STR) into MSU-1 data + audio for the SNES movie player.

Usage: python3 -I movie_convert.py <str_dir> <out_dir> <base_name>

Writes <out_dir>/<base_name>.msu and <out_dir>/<base_name>-<track>.pcm.

.msu layout:
  0x00  "FF5MOVIE"  magic
  0x08  u16 version (1), u16 movie count, 4 bytes pad
  0x10  movie table, 16 bytes per entry: u32 data offset, u16 frames, u16 audio track, 8 pad
  data  per frame: 26880 bytes of 8bpp tiles (28x15 tiles, row-major) + 512 bytes palette (BGR555)
"""
import os
import struct
import subprocess
import sys

import numpy as np
from PIL import Image

# movie id order must match the SNES player (src/ex/movie.asm)
MOVIES = [  # (file, audio track)
    ("OPENING.STR", 101),  # 0: at power-on (staff credits, ends on the logo)
    ("ENDING.STR", 102),   # 1: before "the end"
]
W, H = 224, 120
TILES_W, TILES_H = W // 8, H // 8
CROP = "crop=320:150:0:45"  # picture area is 320x160 at y=40; trim 5 lines top/bottom for aspect
NTSC_SPEEDUP = 60.0988 / 60  # video runs at NTSC 60.0988/4 fps, so speed audio up to match
FRAME_BYTES = W * H + 512
TABLE_OFS = 0x10
DATA_OFS = 0x100


def frames_rgb(path):
    cmd = ["ffmpeg", "-v", "error", "-i", path, "-an",
           "-vf", f"{CROP},scale={W}:{H}:flags=lanczos", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"]
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE)
    size = W * H * 3
    while True:
        buf = p.stdout.read(size)
        if len(buf) < size:
            break
        yield np.frombuffer(buf, np.uint8).reshape(H, W, 3)
    p.wait()


def encode_frame(rgb):
    rgb5 = (rgb >> 3).astype(np.uint8)  # SNES has 5 bits per channel
    img = Image.fromarray((rgb5 << 3) | (rgb5 >> 2))
    q = img.quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    idx = np.asarray(q, dtype=np.uint8).astype(np.uint16) + 1  # index 0 = transparent/backdrop
    pal = np.zeros((256, 3), np.uint16)
    qp = np.array(q.getpalette()[:255 * 3], np.uint16).reshape(-1, 3)
    pal[1:1 + len(qp)] = qp >> 3
    pal_bytes = (pal[:, 0] | (pal[:, 1] << 5) | (pal[:, 2] << 10)).astype("<u2").tobytes()

    # 8bpp tiles: (tile_row, y, tile_col, x) -> (tile_row, tile_col, y, x)
    t = idx.reshape(TILES_H, 8, TILES_W, 8).transpose(0, 2, 1, 3).reshape(-1, 8, 8)
    weights = (1 << np.arange(7, -1, -1)).astype(np.uint16)
    planes = np.stack([(((t >> p) & 1) * weights).sum(axis=2) for p in range(8)], axis=1)  # (n, 8, 8)
    out = np.empty((t.shape[0], 4, 8, 2), np.uint8)
    for pair in range(4):
        out[:, pair, :, 0] = planes[:, 2 * pair, :]
        out[:, pair, :, 1] = planes[:, 2 * pair + 1, :]
    return out.tobytes() + pal_bytes


def convert_audio(path, out_path):
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", path, "-vn",
         "-af", f"atempo={NTSC_SPEEDUP:.7f},aresample=44100", "-ac", "2",
         "-f", "s16le", "-acodec", "pcm_s16le", "-"],
        check=True, stdout=subprocess.PIPE).stdout
    with open(out_path, "wb") as f:
        f.write(b"MSU1" + struct.pack("<I", 0) + raw)
    return len(raw) / 4 / 44100


def main():
    str_dir, out_dir, base = sys.argv[1:4]
    os.makedirs(out_dir, exist_ok=True)
    msu_path = os.path.join(out_dir, base + ".msu")
    table = []
    with open(msu_path, "wb") as f:
        f.write(b"\0" * DATA_OFS)
        for name, track in MOVIES:
            start = f.tell()
            n = 0
            for rgb in frames_rgb(os.path.join(str_dir, name)):
                f.write(encode_frame(rgb))
                n += 1
            table.append((start, n, track))
            secs = convert_audio(os.path.join(str_dir, name),
                                 os.path.join(out_dir, f"{base}-{track}.pcm"))
            print(f"{name}: {n} frames ({n / 15:.1f} s video), audio {secs:.1f} s, track {track}", flush=True)
        f.seek(0)
        f.write(b"FF5MOVIE" + struct.pack("<HH", 1, len(table)) + b"\0" * 4)
        for start, n, track in table:
            f.write(struct.pack("<IHH", start, n, track) + b"\0" * 8)
    print(f"wrote {msu_path} ({os.path.getsize(msu_path) / 1e6:.1f} MB)")


main()
