#!/usr/bin/env python3
"""FF5 Advance's resource decompressor (Thumb routine 0x08000E30), in Python.

A resource starts with a 32-bit word: byte 0 the type ($70), bytes 1-3 the
unpacked size. Then a bit stream read most significant bit first from
little-endian 32-bit words. Its first 8 bits are a header byte H:

- H bits 3-4: literal coding. 1: two canonical Huffman symbols of 4 bits
  (high nibble first), 2: one Huffman symbol of 8 bits, else 8 raw bits.
- H bits 0-2: LZ variant (see the _mode* functions); distances come from a
  small class table (per class: 4 bits = width - 1; bases follow).
- H bits 5-7: a delta filter on the unpacked halfwords.

Checked against the routine run in an emulator on all 380 map layers.
"""
import struct
import sys


class _Bits:
    def __init__(self, data, pos):
        self.d, self.p = data, pos
        self.buf, self.n = 0, 0         # left-aligned 32-bit buffer, bits left

    def word(self):
        w = struct.unpack_from("<I", self.d, self.p)[0]
        self.p += 4
        return w

    def read(self, k):
        if k == 0:
            return 0
        top = self.buf >> (32 - k)
        self.n -= k
        if self.n >= 0:
            self.buf = (self.buf << k) & 0xFFFFFFFF
            return top
        w = self.word()
        need = -self.n
        self.n += 32
        v = (w >> self.n) | top
        self.buf = (w << need) & 0xFFFFFFFF
        return v

    def bit(self):
        self.n -= 1
        if self.n < 0:
            self.buf = self.word()
            self.n += 32
        b = self.buf >> 31
        self.buf = (self.buf << 1) & 0xFFFFFFFF
        return b


class _Huffman:
    """Canonical code: for lengths 1 .. 2w, a count (w bits) then that many
    symbols (w bits each), codes given in order."""

    def __init__(self, bits, w):
        self.tree = {}
        code = 0
        for length in range(1, 2 * w + 1):
            code <<= 1
            for _ in range(bits.read(w)):
                self.tree[(length, code)] = bits.read(w)
                code += 1

    def read(self, bits):
        code, length = 0, 0
        while True:
            code = code << 1 | bits.bit()
            length += 1
            if (length, code) in self.tree:
                return self.tree[(length, code)]
            if length > 32:
                raise ValueError("bad Huffman code")


def _classes(bits, n):
    out, base = [], 1
    for _ in range(n):
        w = bits.read(4) + 1
        out.append((base, w))
        base += 1 << w
    return out


def _dist(bits, cls, k):
    base, w = cls[k]
    return base + bits.read(w)


def _copy(out, dist, n):
    for _ in range(n):
        out.append(out[-dist])


def _varlen(bits, w):
    v = 0
    while True:
        v = (v << w) + bits.read(w)
        more = v & 1
        v >>= 1
        if not more:
            return v


def _mode_default(bits, lit, size, out):            # H & 7 = 0, 5-7
    cls = _classes(bits, 2)
    while len(out) < size:
        k = bits.read(2)
        if k < 2:
            d = _dist(bits, cls, k)
            _copy(out, d, bits.read(6) + 3)
        elif k == 2:
            for _ in range(bits.read(6) + 1):
                out.append(lit())
        else:
            n = bits.read(6) + 1
            out.append(bits.read(8))
            _copy(out, 1, n)


def _mode1(bits, lit, size, out):
    cls = _classes(bits, 4)
    while len(out) < size:
        if not bits.bit():
            out.append(lit())
            continue
        d = _dist(bits, cls, bits.read(2))
        _copy(out, d, bits.read(4) + 3)


def _mode2(bits, lit, size, out):
    cls = _classes(bits, 7)
    while len(out) < size:
        if not bits.bit():
            out.append(lit())
            continue
        k = bits.read(3)
        if k != 7:
            d = _dist(bits, cls, k)
            _copy(out, d, bits.read(4) + 3)
            continue
        n = _varlen(bits, 4)
        if bits.bit():
            d = _dist(bits, cls, bits.read(3))
            _copy(out, d, (n << 4) + bits.read(4) + 3)
        else:
            for _ in range(n + 1):
                out.append(lit())


def _mode3(bits, lit, size, out):                   # 16-bit words
    cls = _classes(bits, 3)
    words = []

    def litword():
        lo = lit()
        return lo | lit() << 8

    def wcopy(d, n):
        for _ in range(n):
            words.append(words[-d])

    while 2 * len(words) < size:
        if not bits.bit():
            words.append(litword())
            continue
        k = bits.read(2)
        if k != 3:
            d = _dist(bits, cls, k)
            wcopy(d, bits.read(3) + 2)
            continue
        n = _varlen(bits, 3)
        if bits.bit():
            d = _dist(bits, cls, bits.read(2))
            wcopy(d, (n << 3) + bits.read(3) + 2)
        else:
            for _ in range(n + 1):
                words.append(litword())
    for w in words:
        out += bytes((w & 0xFF, w >> 8))


def _mode4(bits, lit, size, out):                   # literals only
    while len(out) < size:
        out.append(lit())


def _filter(out, kind):
    h = [out[i] | out[i + 1] << 8 for i in range(0, len(out) - 1, 2)]
    if kind == 1:                                   # nibble deltas
        p = 0
        for i, v in enumerate(h):
            n0, n1, n2, n3 = v & 15, v >> 4 & 15, v >> 8 & 15, v >> 12
            o1 = (n1 + p) & 15
            o0 = (n0 + o1) & 15
            o3 = (n3 + o0) & 15
            o2 = (n2 + o3) & 15
            p = o2
            h[i] = o0 | o1 << 4 | o2 << 8 | o3 << 12
    elif kind == 2:                                 # byte deltas
        p = 0
        for i, v in enumerate(h):
            b0 = (v + p) & 0xFF
            b1 = ((v >> 8) + b0) & 0xFF
            p = b1
            h[i] = b0 | b1 << 8
    elif kind == 3:                                 # halfword deltas
        p = 0
        for i, v in enumerate(h):
            p = (p + v) & 0xFFFF
            h[i] = p
    elif kind == 4:                                 # low / high byte deltas
        lo = hi = 0
        for i, v in enumerate(h):
            lo = (lo + v) & 0xFF
            hi = (hi + v) & 0xFF00
            h[i] = lo | hi
    else:
        return out
    res = bytearray()
    for v in h:
        res += bytes((v & 0xFF, v >> 8))
    return res + out[len(res):]


def decompress(data, pos):
    head = struct.unpack_from("<I", data, pos)[0]
    if head & 0xFF != 0x70:
        raise ValueError(f"not a $70 resource at {pos:#x}")
    size = head >> 8
    bits = _Bits(data, pos + 4)
    h = bits.read(8)
    coding = h >> 3 & 3
    if coding == 1:
        huff = _Huffman(bits, 4)
        lit = lambda: (huff.read(bits) << 4) | huff.read(bits)
    elif coding == 2:
        huff = _Huffman(bits, 8)
        lit = lambda: huff.read(bits)
    else:
        lit = lambda: bits.read(8)
    mode = {1: _mode1, 2: _mode2, 3: _mode3, 4: _mode4}.get(h & 7, _mode_default)
    out = bytearray()
    mode(bits, lit, size, out)
    out = out[:size]
    return bytes(_filter(out, h >> 5))


def resource(g, index, table=0x7086AC):
    """Entry `index` of Advance's resource table (u32 GBA pointers)."""
    p = struct.unpack_from("<I", g, table + 4 * index)[0] - 0x08000000
    return decompress(g, p)


if __name__ == "__main__":
    g = open(sys.argv[1], "rb").read()
    sys.stdout.buffer.write(resource(g, int(sys.argv[2], 0)))
