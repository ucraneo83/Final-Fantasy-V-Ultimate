"""Align the Japanese field dialogue (2160 entries) with the FF5 Advance script.

Advance keeps the SNES order but adds 87 entries in front, merges identical
lines (the five inn messages 9-13 become one) and inserts new ones, and its
event scripts use a format of their own. So the mapping is found by content:
a banded dynamic-programming alignment scored on
  - variables: item / gil / spell / Bartz's name ({item} {gp} {spell} {char}
    against {0B4} {0B5} {0B6} {0B3}),
  - speakers (the name before 「 against the name before ":"), with a
    Japanese->English speaker dictionary learned from the alignment itself,
  - digits (numbers written in the text),
  - length (English is about 2.2 times the Japanese character count).
Only identical consecutive Japanese entries share a GBA entry (as Advance did).

Only numbers are written (snes id, gba id, cost): the mapping can be reviewed
and committed without any game text.

Usage: python3 -I gba_dlg_align.py <dlg_jp.json> <gba text dump> <out map> [report]
"""
import collections
import json
import math
import re
import sys

GBA_FIRST, GBA_LAST = 87, 2260
# hand corrections after review (snes id: gba id)
FIXES = {
    8: 95,      # "unlocked" (the aligner took "Status restored!", a GBA-only line)
}
BAND = (40, 320)                 # gba - snes offset range searched
SKIP_GBA = 3.0                   # cost of a GBA entry with no SNES entry
SKIP_SNES = 1000.0               # non-identical SNES entries are never merged
FW = str.maketrans("０１２３４５６７８９", "0123456789")


def jp_features(s):
    vars_ = (s.count("{item}"), s.count("{gp}"), s.count("{spell}"), s.count("{char}"))
    lines = re.split(r"\{n\}|\{page\}", s)
    spk = []
    for ln in lines:
        if ln.startswith("『"):
            spk.append("{char}")             # Bartz speaks with 『 and no name
            continue
        # a bare 「 continues the previous speaker: not a new one
        m = re.match(r"^(\{char\}|[^「{}\s　]{1,10})「", ln)
        if m:
            spk.append(m.group(1))
    digits = re.findall(r"\d+", s.translate(FW))
    plain = re.sub(r"\{[^}]*\}|　", "", s)
    return vars_, spk, digits, len(plain)


def en_features(s):
    vars_ = (s.count("{0B4}"), s.count("{0B5}"), s.count("{0B6}"), s.count("{0B3}"))
    s2 = re.sub(r"\{0A[0-9A-F]\}|\{0B0\}", "", s)
    lines = re.split(r"\{08E\}|\{0D1\}|\{0B7\}", s2)
    spk = []
    for ln in lines:
        m = re.match(r"^\s*(\{0B3\}|[A-Z][A-Za-z.' -]{0,20}):\s", ln)
        if m:
            spk.append("{char}" if m.group(1) == "{0B3}" else m.group(1).strip())
    digits = re.findall(r"\d+", re.sub(r"\{[^}]*\}", "", s))
    plain = re.sub(r"\{[^}]*\}", "", s).strip()
    return vars_, spk, digits, len(plain)


def cost(j, e, spkmap):
    jv, js, jd, jl = j
    ev, es, ed, el = e
    c = 3.0 * sum(abs(a - b) for a, b in zip(jv, ev))
    if js or es:
        if len(js) != len(es):
            c += 1.5 * abs(len(js) - len(es))
        for a, b in zip(js, es):
            m = spkmap.get(a)
            if m is None:
                c += 0.4
            elif m != b:
                c += 1.5
    if jd or ed:
        c += 1.0 * len(set(jd) ^ set(ed))
    c += 1.2 * abs(math.log((el + 6) / (2.2 * jl + 6)))
    return c


def align(J, E, spkmap):
    n = len(J)
    INF = float("inf")
    lo, hi = BAND
    # dp over (i, j): best cost with SNES 0..i-1 placed and last GBA used < j
    best = {}
    back = {}
    prev = {GBA_FIRST - 1: (0.0, None)}          # gba index of last match -> cost
    rows = []
    for i in range(n):
        cur = {}
        jmin, jmax = max(GBA_FIRST, i + lo), min(GBA_LAST, i + hi)
        # option: merge into previous match (same GBA entry)
        for pj, (pc, _) in prev.items():
            if pj >= GBA_FIRST and J[i][4] == J[i - 1][4]:
                c = pc + 0.0
            elif pj >= GBA_FIRST:
                c = pc + SKIP_SNES
            else:
                continue
            if c < cur.get(pj, (INF,))[0]:
                cur[pj] = (c, (pj, "merge"))
        # option: match a later GBA entry (skipping the ones between)
        # best previous state before jj: min over pj < jj of
        # pc + SKIP_GBA * (jj - pj - 1) = (pc - SKIP_GBA * pj) + SKIP_GBA * (jj - 1)
        pitems = sorted(prev.items())
        k, run, runp = 0, INF, None
        for jj in range(min(jmin, pitems[0][0] + 1), jmax + 1):
            while k < len(pitems) and pitems[k][0] < jj:
                v = pitems[k][1][0] - SKIP_GBA * pitems[k][0]
                if v < run:
                    run, runp = v, pitems[k][0]
                k += 1
            if jj < jmin or runp is None:
                continue
            c = run + SKIP_GBA * (jj - 1) + cost(J[i][:4], E[jj], spkmap)
            if c < cur.get(jj, (INF,))[0]:
                cur[jj] = (c, (runp, "match"))
        # keep the band small: prune to the best 400 states
        if len(cur) > 400:
            cur = dict(sorted(cur.items(), key=lambda kv: kv[1][0])[:400])
        rows.append(cur)
        prev = cur
    # backtrack
    j = min(prev, key=lambda k: prev[k][0])
    out = [None] * n
    for i in range(n - 1, -1, -1):
        c, (pj, how) = rows[i][j]
        out[i] = (j, how)
        j = pj
    return out


def main():
    jp = json.load(open(sys.argv[1], encoding="utf8"))["text"]
    gba = {}
    for line in open(sys.argv[2], encoding="utf8"):
        k, v = line.rstrip("\n").split("\t", 1)
        gba[int(k)] = v
    J = [jp_features(s) + (s,) for s in jp]
    E = {k: en_features(gba[k]) for k in range(GBA_FIRST, GBA_LAST + 1)}
    spkmap = {}
    for rnd in range(3):
        res = align(J, E, spkmap)
        co = collections.Counter()
        for i, (j, how) in enumerate(res):
            if how != "match":
                continue
            js, es = J[i][1], E[j][1]
            if len(js) == len(es):
                for a, b in zip(js, es):
                    co[(a, b)] += 1
        spkmap = {}
        for (a, b), c in co.most_common():
            if a not in spkmap and c >= 2:
                spkmap[a] = b
        print(f"round {rnd}: {len(spkmap)} speakers", file=sys.stderr)
    for i, j in FIXES.items():
        res[i] = (j, "fixed")
    with open(sys.argv[3], "w") as f:
        f.write("# snes_dlg gba_text cost how (made by tools/gba_dlg_align.py)\n")
        for i, (j, how) in enumerate(res):
            f.write(f"{i} {j} {cost(J[i][:4], E[j], spkmap):.2f} {how}\n")
    if len(sys.argv) > 4:
        with open(sys.argv[4], "w", encoding="utf8") as f:
            for i, (j, how) in enumerate(res):
                c = cost(J[i][:4], E[j], spkmap)
                f.write(f"{i}\t{j}\t{c:.2f}\t{how}\t{jp[i][:60]}\t{gba[j][:90]}\n")


if __name__ == "__main__":
    main()
