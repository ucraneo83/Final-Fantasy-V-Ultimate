#!/usr/bin/env python3
"""The battle's ATB gauge, in the shape of Advance's (src/ex/grad_u.asm).

usage: battle_gauge.py <out.inc>

Advance's: a thin grey frame with round ends, the window's own colour inside,
a bar of 3 lines (white between grey) that is one yellow line once full; the
frame keeps its grey. In 2bpp it needs a palette of its own (bg3 palette 3,
no text's): colour 1 the window (the gradient's hdma), 2 grey, 3 the bar's
(white or yellow, set for each gauge by the same hdma).

5 cells (columns 25-29): the left end, 3 of 8 pixels of bar, the right end with
4: a bar of 28 pixels. The tiles are put over the font's in the battle's vram,
at codes the battle's text does not use.
"""
import sys

BAR = 28
LEFT, FULL_MID, FULL_RIGHT = 0x0A, 0x0C, 0x51
MID = [0xF6 + k for k in range(9)]              # 0-8 pixels
RIGHT = [0x0B, 0xCC, 0xD0, 0xD1, 0x50]          # 0-4 pixels
BLOCKS = [(0x0A, 3), (0x50, 2), (0xCC, 1), (0xD0, 2), (0xF6, 9)]


def mid(k, full=False, width=8):
    """the frame's lines and k pixels of bar"""
    line, blank = "2" * width, "1" * width
    edge = blank if full else "2" * k + "1" * (width - k)
    return [line, blank, edge, "3" * k + "1" * (width - k), edge, blank, line, blank]


def right(k, full=False):
    ends = ["22", "12", "11", "11", "11", "12", "22", "11"]
    caps = ["11", "21", "22", "22", "22", "21", "11", "11"]
    return [m + e + c for m, e, c in zip(mid(k, full, 4), ends, caps)]


def tiles():
    out = {LEFT: ["11111122", "11111221", "11112211", "11112211", "11112211", "11111221", "11111122", "11111111"],
           FULL_MID: mid(8, True), FULL_RIGHT: right(4, True)}
    out.update({c: mid(k) for k, c in enumerate(MID)})
    out.update({c: right(k) for k, c in enumerate(RIGHT)})
    return {c: [sum((int(ch) >> b & 1) << 7 - x for x, ch in enumerate(r)) for r in rows for b in (0, 1)]
            for c, rows in out.items()}


def main():
    t = tiles()
    assert sorted(t) == sorted(b + i for b, n in BLOCKS for i in range(n))
    byte = lambda v: "        .byte   " + ",".join(f"${x:02x}" for x in v)
    out = ["; tools/battle_gauge.py", "BtlGaugeGfx:"]
    for b, n in BLOCKS:
        out += [f"BtlGauge{b:02X}:"] + [byte(t[b + i]) for i in range(n)]
    # by the turn timer / 4 (0: a moment left ... 31: just started), then full
    out.append("BtlGaugeCells:")
    for i in range(32):
        px = (BAR * (32 - i) + 16) // 32
        out.append(byte([LEFT] + [MID[min(8, max(0, px - 8 * k))] for k in range(3)] + [RIGHT[max(0, px - 24)]]))
    out.append(byte([LEFT] + [FULL_MID] * 3 + [FULL_RIGHT]))
    open(sys.argv[1], "w").write("\n".join(out) + "\n")


if __name__ == "__main__":
    main()
