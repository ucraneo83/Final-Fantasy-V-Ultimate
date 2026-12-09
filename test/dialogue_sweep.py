"""Static sweep of the imported dialogue (build/gba/dlg_en*.bin): run from the repository after make ff5-ult: python3 test/dialogue_sweep.py"""
import collections
import re
import sys

sys.path.insert(0, "tools")
import ff5u_charmap

g = open("vanilla_gba/ff5a.gba", "rb").read()
cc = ff5u_charmap.char_codes(g)
inv = {v: k for k, v in cc.items()}
w = open("build/gba/dlg_width.bin", "rb").read()      # width of code $20 + i
ptrs = open("build/gba/dlg_en_ptrs.bin", "rb").read()
data = open("build/gba/dlg_en.bin", "rb").read()
n = len(ptrs) // 3
off = [(ptrs[3 * i] | ptrs[3 * i + 1] << 8 | ptrs[3 * i + 2] << 16) - 0xE10000 for i in range(n)]
CTL1 = {0x00, 0x01, 0x02, 0x0C, 0x0F, 0x10, 0x11, 0x12}
issues = collections.defaultdict(list)
stats = collections.Counter()
for i in range(n):
    s = off[i]
    e = off[i + 1] if i + 1 < n else len(data)
    b = data[s:e]
    if not b or b[-1] != 0:
        issues["no end"].append(i)
    px = 0
    lines = 1
    k = 0
    linebytes = 0
    while k < len(b):
        c = b[k]
        k += 1
        if c == 0:
            break
        if c == 0x17:                      # n wait n
            k += 1
            continue
        if c == 0x01:
            lines += 1
            if px > 208:
                issues["line over 208 px"].append(i)
            px = 0
            linebytes = 0
            continue
        if c in (0x02, 0x10, 0x11, 0x12, 0x0C, 0x0F):
            px += {0x02: 36, 0x10: 30, 0x11: 80, 0x12: 60}.get(c, 0)
            continue
        if c < 0x20:
            issues["unknown control $%02x" % c].append(i)
            continue
        wd = w[c - 0x20] if c >= 0x20 else 0
        if wd == 0 and c != 0xFF:
            issues["code with no width $%02x" % c].append(i)
        if c not in inv and c != 0xFF:
            issues["code not in the FF5U charmap $%02x" % c].append(i)
        px += wd or 3
        linebytes += 1
        if linebytes > 59:
            issues["line over 59 bytes"].append(i)
        stats["chars"] += 1
    if px > 208:
        issues["last line over 208 px"].append(i)
    stats["entries"] += 1
print(stats)
for k, v in sorted(issues.items()):
    print(f"{k}: {len(v)} entries, first {v[:12]}")
