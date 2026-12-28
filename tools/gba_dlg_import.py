"""Import the FF5 Advance field dialogue into the FF5 Ultimate encoding.

The output is copyrighted text: it is written under build/ at build time from
the user's ROMs and never committed. Only assets/dlg_map.txt (numbers: SNES
dialogue id -> GBA text id, made by tools/gba_dlg_align.py) is committed.

Encoding (field renderer, src/ex/ex-main.asm):
  $00 end, $01 new line, $02 Bartz's name, $0C short wait, $0F close the page
  without a key press, $10 gil, $11 item, $12 spell, $17 n wait n,
  $18 n the speaker's portrait n (first byte of a page; src/ex/face_u.asm),
  letters, digits and symbols in the FF5 Ultimate encoding
  (tools/ff5u_charmap.py; $FF space, $C7 em dash; $F0 and $F1 blanks of 16
  and 8 pixels, tools/gba_font.py).
A page is 4 lines; a line holds at most 208 px and 59 bytes. On a page with
a portrait every line starts 40 pixels in ($F0 $F0 $F1) and holds 168 px.

GBA codes: $08E new line, $0B7 wait for a key (end of a box), $0D1 end of a
speaker's box, $0A5-$0B2 the speaker's portrait (shown on every box up to
$0D1), $0B3 name, $0B4 item, $0B5 gil,
$0B6 spell, $0B8 close without a key (kept only where the Japanese entry has
{page}), $0B9 short wait, $0BA-$0BD timed waits (the Japanese {wait:n} values
are kept when both have as many waits), $0C7 em dash, $0CB/$0CC arrows down and left.

Usage: python3 -I gba_dlg_import.py <gba> <dlg_jp.json> <dlg_map.txt>
                                     <out data.bin> <out ptrs.bin> [report]
                                     [extra.txt]
extra.txt (tools/gba_events.py): GBA text ids appended after the SNES's
dialogue (2160, 2161, ...), for Advance's new events.
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gba_text      # noqa: E402
import gba_font      # noqa: E402
import ff5u_charmap  # noqa: E402

BASE_BANK = 0xE1         # dialogue data starts at E1/0000 (cfg/ff5-ult.cfg)
WIDTH = 208
BYTES = 59
LINE_PX, LINE_BYTES = WIDTH, BYTES   # (convert sets them for each box)
FACES = True                         # portraits on (False: text only)
FACE_PX = 40                         # a portrait page's indent
INDENT = bytes([0xF0, 0xF0, 0xF1])   # 16 + 16 + 8 pixels (tools/gba_font.py)
LINES = 4
EM_DASH = ff5u_charmap.EM_DASH
GCODE = {}            # GBA glyph -> FF5U code
# Advance's timed waits in the SNES's units of 64 frames (measured: $0BB is 128
# frames, $0BC 192; with these the totals are the Japanese ones nearly always)
WAIT_DEFAULT = {0xBA: 1, 0xBB: 2, 0xBC: 3, 0xBD: 4}
# the prologue's castle: its script runs in time with the Opening Theme and
# English takes 7 pages for 3. The waits of each page, (units of 64 frames,
# short waits of 60): with the waits tools/gba_events.py takes from the script
# (EVENT_WAITS) the wind drake leaves on the same frame as in the original
PAGE_WAITS = {22: ((1, 1), (2, 1), (2, 1), (1, 1)), 23: ((1, 1), (2, 1)), 24: ((1, 1), (1, 2)),
              # the last battle, the epilogue: the Japanese totals
              1692: ((1, 0), (1, 0), (1, 0), (1, 0), (3, 0)), 1722: ((3, 0), (2, 0)), 1741: ((1, 0), (2, 0)),
              1757: ((2, 0), (2, 0)), 1762: ((1, 0), (2, 0)), 1785: ((3, 0), (3, 0)),
              2133: ((1, 0), (1, 0)), 2134: ((1, 0), (1, 0))}
VAR_PX = {0x02: 36, 0x10: 30, 0x11: 80, 0x12: 60}   # name, gil, item, spell
# Advance draws arrows of the control pad here (the Japanese texts say 'down' and
# 'left' in the same places: Cid on diving, the beginners' house on the rows)
BUTTONS = {0xCB: "Down", 0xCC: "Left"}


class Line:
    def __init__(self):
        self.codes = []      # list of (kind, value): ("c", code) or ("ctl", bytes)

    def text_px(self, widths):
        px = 0
        for kind, v in self.codes:
            if kind == "c":
                px += widths.get(v, 0)
            elif kind == "var":
                px += VAR_PX[v]
        return px


def gba_boxes(codes):
    """Split a GBA string into boxes (lists of lines of tokens) and the
    portrait of each (None: no portrait)."""
    boxes, box, line = [], [], []
    faces, face = [], None
    for c in codes:
        if (0xA5 <= c <= 0xB2 or c == 0xD1) and any(map(len, box)):
            # another speaker in the middle of a box: its end (0B7) is missing
            # (once: Ghido's "Trees, my dear boy", with "!?" from the hero)
            boxes.append(box)
            faces.append(face)
            box, line = [], []
        if 0xA5 <= c <= 0xB2:
            face = c - 0xA5
            continue
        if c == 0xD1:
            face = None
            continue
        if c == 0x8E:
            box.append(line)
            line = []
        elif c == 0xB7:
            box.append(line)
            boxes.append(box)
            faces.append(face)
            box, line = [], []
        else:
            line.append(c)
    if line or box:
        box.append(line)
        boxes.append(box)
        faces.append(face)
    # a box starting with a new line right after the previous box: the GBA
    # writes "{0B7}{08E}" between boxes; drop that leading empty line
    for b in boxes[1:]:
        if len(b) > 1 and not b[0]:
            b.pop(0)
    return boxes, faces


def hyphen(para):
    """a line that ends within a word (fire-, a-): the next goes on without a space"""
    letters = {ch_code[c] for c in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"}
    return len(para) > 1 and para[-1] == ("c", ch_code["-"]) and para[-2][0] == "c" and para[-2][1] in letters


def by_sentence(toks, npages, fit):
    """one paragraph on npages pages (lists of lines), each ending with a sentence, or a dash; the most
    even way. None: it does not work out"""
    if npages == 1:
        o = fit([toks])
        return [o] if len(o) <= LINES else None
    best = None
    ends = {ch_code[c] for c in ".!?"}
    for k in range(1, len(toks) - 1):
        kind, v = toks[k - 1]
        stop = toks[k] == ("c", ch_code[" "]) and kind == "c" and v in ends
        dash = (kind, v) == ("c", EM_DASH)
        if not stop and not dash:
            continue
        first = fit([toks[:k]])
        if len(first) > LINES:
            break
        rest = by_sentence(toks[k + 1:] if stop else toks[k:], npages - 1, fit)
        if rest:
            n = [len(first)] + [len(q) for q in rest]
            cost = (dash, max(n) - min(n))
            if best is None or cost < best[0]:
                best = cost, [first] + rest
    return best and best[1]


def convert(codes, jp, widths, space_w, log, page_waits=None):
    jp_waits = [int(n) for n in re.findall(r"\{wait:(\d+)\}", jp)]
    gba_waits = [c for c in codes if 0xBA <= c <= 0xBD]
    use_jp_waits = len(jp_waits) == len(gba_waits)
    assert page_waits is None or len(page_waits) == len(gba_waits)
    keep_page = "{page}" in jp
    wait_i = 0
    out = bytearray()
    boxes, faces = gba_boxes(codes)
    for bi, box in enumerate(boxes):
        face = faces[bi] if FACES else None
        LINE_PX = WIDTH - (FACE_PX if face is not None else 0)
        LINE_BYTES = BYTES - (len(INDENT) if face is not None else 0)
        head = bytes([0x18, face]) if face is not None else b""
        lead = INDENT if face is not None else b""
        if face is not None:
            STATS["portraits"] += 1
        # tokens per line
        lines = []
        tail = bytearray()       # waits / page flag: placed at the end of the box
        for raw in box:
            toks = []
            for c in raw:
                if c < 0x8D:
                    toks.append(("c", GCODE[c]))
                elif c == 0xB3:
                    toks.append(("var", 0x02))
                elif c == 0xB4:
                    toks.append(("var", 0x11))
                elif c == 0xB5:
                    toks.append(("var", 0x10))
                elif c == 0xB6:
                    toks.append(("var", 0x12))
                elif c == 0xC7:
                    toks.append(("c", EM_DASH))
                elif c in BUTTONS:
                    for ch in BUTTONS[c]:
                        toks.append(("c", ch_code[ch]))
                elif c == 0xB9:
                    toks.append(("ctl", bytes([0x0C])))
                elif 0xBA <= c <= 0xBD:
                    if page_waits:
                        n, short = page_waits[wait_i]
                        tail += bytes([0x17, n]) + bytes([0x0C]) * short
                    else:
                        n = jp_waits[wait_i] if use_jp_waits else WAIT_DEFAULT[c]
                        tail += bytes([0x17, n])
                    wait_i += 1
                elif c == 0xB8:
                    if keep_page:
                        tail += b"\x0f"
                else:
                    log.append(f"unknown code {c:#x}")
            lines.append(toks)
        # fit lines to the window. Advance's lines are wider than the SNES
        # window: a box with a line too wide is joined into one paragraph and
        # wrapped again (breaking each line alone left stubs like "them all."),
        # then split into pages of even length (5 lines = 3 + 2, not 4 + 1)
        sp = ("c", ch_code[" "])

        def px(t):
            return sum(widths.get(v, 0) if k == "c" else VAR_PX[v] if k == "var" else 0
                       for k, v in t)
        for toks in lines:
            while toks and toks[-1] == sp:
                toks.pop()
        if any(px(t) > LINE_PX or len(t) > LINE_BYTES for t in lines):
            para = []
            for toks in lines:
                while toks and toks[0] == sp:
                    toks.pop(0)
                if not toks:
                    continue
                if para and para[-1] != ("c", EM_DASH) and not hyphen(para):
                    para.append(sp)
                para += toks
            lines = [para]
            STATS["reflowed"] += 1
        def fit(lines):
            fitted = []
            for toks in lines:
                while px(toks) > LINE_PX and toks and toks[0] == sp:
                    toks = toks[1:]
                while px(toks) > LINE_PX or len(toks) > LINE_BYTES:
                    # break at the last space that fits
                    w, cut = 0, None
                    for k, (kind, v) in enumerate(toks):
                        w += widths.get(v, 0) if kind == "c" else VAR_PX.get(v, 0) if kind == "var" else 0
                        if w > LINE_PX or k >= LINE_BYTES:
                            break
                        if (kind, v) == ("c", ch_code[" "]):
                            cut = k
                    if cut is None:
                        log.append("line too wide, no space to break")
                        break
                    fitted.append(toks[:cut])
                    toks = toks[cut + 1:]
                fitted.append(toks)
            return fitted

        fitted = fit(lines)
        # emit the box, a page at a time: as many pages as its lines need, each
        # to the end of a sentence if that works out, else of even length
        npages = (len(fitted) + LINES - 1) // LINES
        if npages > 1:
            STATS["split"] += 1
            alone = len(lines) == 1 and ("c", ch_code[":"]) not in lines[0][20:]    # (no second speaker in it)
            pages = by_sentence(lines[0], npages, fit) if alone else None
            if pages:
                STATS["sentences"] += 1
            else:
                per = (len(fitted) + npages - 1) // npages
                pages = [fitted[p * per:(p + 1) * per] for p in range(npages)]
            for chunk in pages[:-1]:
                out += head
                for li, toks in enumerate(chunk):
                    if li:
                        out.append(0x01)
                    if toks:
                        out += lead
                    for kind, v in toks:
                        out += bytes([v]) if kind in ("c", "var") else v
                out += bytes([0x01] * (LINES + 1 - len(chunk)))
            fitted = pages[-1]
        out += head
        for li, toks in enumerate(fitted):
            if li:
                out.append(0x01)
            if toks:
                out += lead
            for kind, v in toks:
                out += bytes([v]) if kind in ("c", "var") else v
        last = bi == len(boxes) - 1
        out += tail
        if last:
            out.append(0x00)
        else:
            # move to the next page: from line n of a page, 5 - n new lines
            n = (len(fitted) - 1) % LINES + 1
            out += bytes([0x01] * (LINES + 1 - n))
    return bytes(out)


ch_code = {}
STATS = {"reflowed": 0, "split": 0, "sentences": 0, "portraits": 0}


def main():
    gba_rom, jp_json, map_txt, out_bin, out_ptrs = sys.argv[1:6]
    report = sys.argv[6] if len(sys.argv) > 6 else None
    extra = [int(x) for x in open(sys.argv[7]).read().split()] if len(sys.argv) > 7 else []
    g = open(gba_rom, "rb").read()
    _, glyphs = gba_font.read_font(g, gba_font.DLG_FONT)
    GCODE.update(ff5u_charmap.glyph_codes(g, len(glyphs)))
    widths = {GCODE[i]: w for i, (w, _) in enumerate(glyphs)}
    ch_code.update(ff5u_charmap.char_codes(g))
    ptrs = gba_text.strings(g)
    jp = json.load(open(jp_json, encoding="utf8"))["text"]
    mapping = {}
    for line in open(map_txt):
        if line.startswith("#"):
            continue
        s, j = line.split()[:2]
        mapping[int(s)] = int(j)
    data = bytearray()
    ptr_tbl = bytearray()
    cache = {}
    rep = []
    jp = jp + [""] * len(extra)
    for k, t in enumerate(extra):
        mapping[len(jp) - len(extra) + k] = t
    for i in range(len(jp)):
        j = mapping[i]
        log = []
        if j in cache:
            enc = cache[j]
        else:
            enc = convert(list(gba_text.codes(g, ptrs[j])), jp[i], widths,
                          widths[ch_code[" "]], log, PAGE_WAITS.get(i))
        # keep each entry inside one bank
        if (len(data) & 0xFFFF) + len(enc) > 0x10000:
            data += bytes(0x10000 - (len(data) & 0xFFFF))
        if j in cache:
            off = cache_off[j]
        else:
            off = len(data)
            data += enc
            cache[j] = enc
            cache_off[j] = off
        ptr_tbl += bytes([off & 0xFF, (off >> 8) & 0xFF, BASE_BANK + (off >> 16)])
        if log:
            rep.append(f"{i} -> {j}: " + "; ".join(log))
    open(out_bin, "wb").write(data)
    open(out_ptrs, "wb").write(ptr_tbl)
    if report:
        with open(report, "w") as f:
            f.write("\n".join(rep) + "\n")
    print(f"wrap: {STATS}")
    print(f"dialogue: {len(jp)} entries, {len(data)} bytes, {len(rep)} with notes",
          file=sys.stderr)


cache_off = {}

if __name__ == "__main__":
    main()
