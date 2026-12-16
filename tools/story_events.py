#!/usr/bin/env python3
"""List every field event of the Ultimate build with what it does and where
it starts, to find the events of story scenes (test states, portrait checks).

Usage: tools/story_events.py <gba rom> [out.txt]
Reads build/gba/ (event_script_u.dat, event_cond_u.dat, npc_script_u.dat,
event_trigger_u.dat, npc_prop_u.dat, field_event_u.inc, dlg_extra.txt) and
assets/dlg_map.txt; the English lines come from the GBA ROM (never stored).

One block per event:
  event N  at map M (x,y) cond C | npc script S on map M (x,y) | called by E
    dialog D  "first words..."
    flag +0xx / -1xx / +2xx, battle B, map M (x,y), job J, call E, ...
"""
import os
import re
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gba_text  # noqa: E402

B = "build/gba"
SLEN = {o: 1 for o in range(0x80)}
SLEN.update({o: 2 for o in range(0x80, 0xc7)})
SLEN.update({0xba: 3, 0xbb: 3, 0xbc: 3, 0xbd: 3, 0xc7: 2, 0xc8: 3, 0xc9: 3, 0xca: 3,
             0xcb: 3, 0xcd: 3, 0xce: 3, 0xcf: 3, 0xd0: 3, 0xd1: 4, 0xd2: 5, 0xd3: 4,
             0xd4: 4, 0xd5: 4, 0xd6: 4, 0xd7: 4, 0xd8: 3, 0xd9: 3, 0xda: 4, 0xdb: 1,
             0xdc: 2, 0xdd: 4, 0xde: 2, 0xdf: 2, 0xe0: 6, 0xe1: 6, 0xe2: 3, 0xe3: 6,
             0xe4: 1, 0xe5: 1, 0xe6: 1, 0xe7: 1, 0xe8: 3, 0xe9: 2, 0xea: 1, 0xeb: 1,
             0xec: 3, 0xf0: 3, 0xf1: 2, 0xff: 1})
CLEN = {0xf2: 2, 0xf3: 2, 0xf4: 2, 0xf5: 4, 0xf6: 1, 0xf7: 2, 0xf8: 4, 0xf9: 5,
        0xfa: 4, 0xfb: 2, 0xfc: 2, 0xfd: 2, 0xfe: 2, 0xff: 3}
COND = {0xf3: "-2", 0xf4: "+2", 0xfb: "-1", 0xfc: "+1", 0xfd: "-0", 0xfe: "+0"}


def u16(b, o):
    return struct.unpack_from("<H", b, o)[0]


def table(name, scope, inc="field_event_u.inc"):
    data = open(f"{B}/{name}_u.dat", "rb").read()
    ofs = []
    inside = False
    for line in open(f"{B}/{inc}"):
        if line.startswith(f".scope {scope}"):
            inside = True
        elif inside and line.startswith(".endscope"):
            break
        elif inside:
            m = re.match(rf"\s+_(\d+) := {scope} \+ (\d+)", line)
            if m:
                ofs.append(int(m.group(2)))
    ofs.append(len(data))
    return [data[ofs[i]:ofs[i + 1]] for i in range(len(ofs) - 1)]


def per_map(name, scope, size):
    """Per-map record lists (offsets in field_trigger_u.inc)."""
    return [[r[o:o + size] for o in range(0, len(r) - size + 1, size)]
            for r in table(name, scope, "field_trigger_u.inc")]


def cond_events(b):
    """Alternatives of a condition / npc script: [(tests, event)]."""
    out, tests, i = [], [], 0
    while i < len(b):
        op = b[i]
        if op == 0xf0:
            break
        n = CLEN.get(op)
        if n is None:
            break
        if op == 0xff:
            out.append((tests, u16(b, i + 1)))
            tests = []
        elif op in COND:
            tests.append(f"{COND[op]}{b[i + 1]:02x}")
        elif op == 0xf2:                # Ultimate: Dark Art n learned
            tests.append(f"+art{b[i + 1]}")
        i += n
    return out


def main():
    g = open(sys.argv[1], "rb").read()
    dec = gba_text.load_table(g)
    ptrs = gba_text.strings(g)
    dmap = {}
    for line in open("assets/dlg_map.txt"):
        if not line.startswith("#"):
            p = line.split()
            dmap[int(p[0])] = int(p[1])
    for i, t in enumerate(open(f"{B}/dlg_extra.txt").read().split()):
        dmap[2160 + i] = int(t)

    def text(d):
        t = dmap.get(d)
        if t is None:
            return "?"
        s = gba_text.decode(g, ptrs[t], dec)
        s = re.sub(r"\{[0-9A-F]{3}\}", " ", s)
        return re.sub(r"\s+", " ", s).strip()[:90]

    events = table("event_script", "EventScript")
    conds = table("event_cond", "EventCond")
    npcs = table("npc_script", "NPCScript")
    where = {}
    for m, trs in enumerate(per_map("event_trigger", "EventTrigger", 4)):
        for t in trs:
            for tests, e in cond_events(conds[u16(t, 2)]):
                where.setdefault(e, []).append(
                    f"map {m} ({t[0]},{t[1]}) cond {u16(t, 2)} {' '.join(tests)}".rstrip())
    for m, recs in enumerate(per_map("npc_prop", "NPCProp", 7)):
        for r in recs:
            s = u16(r, 0) & 0x3fff
            if s < len(npcs):
                for tests, e in cond_events(npcs[s]):
                    where.setdefault(e, []).append(
                        f"npc {s} map {m} ({r[3]},{r[4] & 0x3f}) {' '.join(tests)}".rstrip())
    body = []
    for e, b in enumerate(events):
        lines, i = [], 0
        while i < len(b):
            op = b[i]
            n = SLEN.get(op, 1)
            a = b[i + 1:i + n]
            if len(a) < n - 1:
                break
            if op in (0xc8, 0xf0):
                d = u16(a, 0) & 0x7fff
                lines.append(f"  dialog {d} \"{text(d)}\"")
            elif op in (0xa2, 0xa3, 0xa4, 0xa5, 0xde, 0xdf):
                bank = {0xa2: 0, 0xa3: 0, 0xa4: 1, 0xa5: 1, 0xde: 2, 0xdf: 2}[op]
                sign = "+" if op in (0xa2, 0xa4, 0xde) else "-"
                lines.append(f"  flag {sign}{bank}{a[0]:02x}")
            elif op in (0xbd, 0xe2):
                k = a[0] & 0x7f
                if a[1] == 0xfe or (a[1] != 0xff and (a[1] & 0xc0) == 0x40):
                    k += 128                # advance's battles 128-143
                lines.append(f"  battle {k}" + (" (can lose)" if op == 0xe2 else ""))
            elif op in (0xe0, 0xe1, 0xe3):
                lines.append(f"  map {u16(a, 0) & 0x3ff} ({a[2] & 0x3f},{a[3]})")
            elif op == 0xcd:
                lines.append(f"  call {u16(a, 0)}")
                where.setdefault(u16(a, 0), []).append(f"called by {e}")
            elif op == 0xc6:
                lines.append(f"  job {a[0]}")
            elif op == 0xb4:
                lines.append(f"  song {a[0]:02x}")
            elif op == 0xb7:
                lines.append(f"  party {a[0]:02x}")
            elif op == 0xff:
                break
            i += n
        body.append(lines)
    out = []
    for e, lines in enumerate(body):
        w = where.get(e, [])
        out.append(f"event {e}" + ("  <- " + "; ".join(w[:4]) if w else ""))
        out += lines
    s = "\n".join(out) + "\n"
    if len(sys.argv) > 2:
        open(sys.argv[2], "w").write(s)
    else:
        sys.stdout.write(s)


if __name__ == "__main__":
    main()
