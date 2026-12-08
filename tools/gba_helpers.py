"""Map FF5 Advance's battle helper functions to the SNES routines (P3b).

Advance's battle code is a faithful port: each SNES command routine and
attack type has a Thumb function calling the same helpers in the same order,
plus a trailing call (0x0F6218, damage numbers). Aligning the call lists of
the SNES routines (src/battle/battle-main.asm) with Advance's (command
switch 0x0F36C8, attack type switch 0x0E7B9C, case = SNES index + 1) names
the helpers, so Advance's new routines can be translated call by call.

Prints `gba_address snes_name votes` (addresses only; nothing from the ROM is
written). Needs capstone.

Usage: python3 -I gba_helpers.py <gba> <battle-main.asm>
"""
import collections
import re
import struct
import sys

import capstone

VENEER = {0x101fb0 + 4 * k: f"r{k + 1}" for k in range(12)}


def main():
    g = open(sys.argv[1], "rb").read()
    src = open(sys.argv[2]).read()
    md = capstone.Cs(capstone.CS_ARCH_ARM, capstone.CS_MODE_THUMB)
    md.skipdata = True

    def u32(a):
        return struct.unpack("<I", g[a:a + 4])[0]

    def calls(start):
        regs, out = {}, []
        for i in md.disasm(g[start:start + 0x1000], 0x08000000 + start):
            a = i.address - 0x08000000
            if i.mnemonic == "ldr" and "[pc" in i.op_str:
                off = int(i.op_str.split("#")[-1].rstrip("]"), 16) if "#" in i.op_str else 0
                regs[i.op_str.split(",")[0]] = u32(((a + 4) & ~3) + off)
            if i.mnemonic == "bl":
                t = int(i.op_str.lstrip("#"), 16) - 0x08000000
                out.append(((regs.get(VENEER[t], 1) - 1) if t in VENEER else t) & 0xFFFFFF)
            if (i.mnemonic == "pop" and "pc" in i.op_str) or (i.mnemonic == "bx" and i.op_str == "r0"):
                break
        while out and out[-1] == 0x0F6218:
            out.pop()
        return out

    def switch(table, n):
        funcs = {}
        for k in range(n):
            stub = u32(table + 4 * k) - 0x08000000
            for o in range(0, 24, 2):
                h = struct.unpack("<H", g[stub + o:stub + o + 2])[0]
                if h >> 11 == 0b01001:
                    v = u32(((stub + o + 4) & ~3) + (h & 0xFF) * 4)
                    if v & 1:
                        funcs[k] = v - 1 - 0x08000000
                        break
        return funcs

    def snes_calls(name):
        m = re.search(r"(?:\.proc\s+" + name + r"\b|:::?" + name + r":)(.*?)(?:\.endproc|\n\.proc )",
                      src, re.S)
        return re.findall(r"\bjs[rl]\s+([A-Za-z_][\w:]*)", m.group(1)) if m else None

    votes = collections.defaultdict(collections.Counter)
    pairs = []
    cmd = switch(0x0F36C8, 0x3C)
    for k, name in enumerate(re.findall(r"\.addr\s+(CommandTable[0-9A-F]{2})", src)):
        if k in cmd:
            pairs.append((name, cmd[k]))
    att = switch(0x0E7B9C, 0x91)
    names = re.findall(r"^\.proc\s+(Attack[0-9A-F]{2})\b", src, re.M)
    for name in names:
        k = int(name[6:], 16) + 1
        if k in att:
            pairs.append((name, att[k]))
    for name, f in pairs:
        s, c = snes_calls(name), calls(f)
        if s is not None and len(s) == len(c):
            for a, b in zip(s, c):
                votes[b][a] += 1
    for addr in sorted(votes):
        (best, n), = votes[addr].most_common(1)
        print(f"{addr:06x} {best} {n}")


if __name__ == "__main__":
    main()
