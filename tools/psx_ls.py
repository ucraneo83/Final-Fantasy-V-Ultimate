"""List the ISO9660 file tree of a PSX MODE2/2352 .bin, and classify STR (video) files.

Usage: python3 -I psx_ls.py <disc.bin>
"""
import struct
import sys

SECTOR = 2352
HDR = 24  # sync(12) + header(4) + subheader(8) for Mode 2


def read_sector(f, lba):
    f.seek(lba * SECTOR)
    return f.read(SECTOR)


def read_user(f, lba, n):
    out = bytearray()
    for i in range(n):
        out += read_sector(f, lba + i)[HDR:HDR + 2048]
    return bytes(out)


def walk(f, lba, size, path, out):
    data = read_user(f, lba, (size + 2047) // 2048)
    pos = 0
    while pos < len(data):
        ln = data[pos]
        if ln == 0:
            pos = (pos // 2048 + 1) * 2048  # next sector
            continue
        rec = data[pos:pos + ln]
        ext = struct.unpack_from("<I", rec, 2)[0]
        sz = struct.unpack_from("<I", rec, 10)[0]
        flags = rec[25]
        nlen = rec[32]
        name = rec[33:33 + nlen]
        pos += ln
        if name in (b"\x00", b"\x01"):
            continue
        name = name.decode("ascii", "replace").split(";")[0]
        full = f"{path}/{name}"
        if flags & 2:
            walk(f, ext, sz, full, out)
        else:
            out.append((full, ext, sz))


def str_info(f, lba):
    """Read the first video sector header of an STR file (raw sector, Form 2 aware)."""
    for i in range(64):
        s = read_sector(f, lba + i)
        sub = s[16:20]
        submode = sub[2]
        payload = s[HDR:]
        if submode & 0x04:  # audio sector
            continue
        if payload[0:4] == b"\x60\x01\x01\x80":
            frames = None
            w, h = struct.unpack_from("<HH", payload, 16)
            frame_no = struct.unpack_from("<I", payload, 8)[0]
            return f"video {w}x{h}"
    return "no STR header found"


def main():
    with open(sys.argv[1], "rb") as f:
        pvd = read_user(f, 16, 1)
        assert pvd[1:6] == b"CD001", "not an ISO9660 image"
        root = pvd[156:156 + 34]
        rlba = struct.unpack_from("<I", root, 2)[0]
        rsize = struct.unpack_from("<I", root, 10)[0]
        files = []
        walk(f, rlba, rsize, "", files)
        total = 0
        for name, lba, sz in sorted(files, key=lambda x: x[1]):
            info = str_info(f, lba) if name.upper().endswith(".STR") else ""
            print(f"{lba:7d} {sz:11d}  {name}  {info}")
            total += sz
        print(f"{len(files)} files")


main()
