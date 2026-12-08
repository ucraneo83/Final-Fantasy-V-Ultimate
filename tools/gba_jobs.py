"""Job tables for 26 jobs (FF5 Ultimate, P3a), from the FF5 Advance ROM.

Ultimate keeps the SNES job numbers (Mime 20 and Freelancer 21 are tested by
the engine) and adds Advance's four jobs as 22-25. Advance numbers them
20-23 and puts Mime and Freelancer at 24, 25.

Writes jobs_ult.asm (build/gba, never committed): JobStatTbl, JobEquipTbl,
JobCmdTbl (4 bytes per job), JobPassiveAbilityTbl (2 bytes), and the ability
lists (JobAbilityListPtrs: 16-bit pointers within the bank, JobAbilityCount,
lists of .word ABP, .byte ability), all in SNES job order.

GBA tables (docs/gba_map.md): stats 0x156E04, equipment 0x156E6C (26 x 4),
default commands 0x15616C (26 x 4), innate passives 0x156138 (26 x 2),
ability list pointers 0x155484 (26 x u32, lists of u16 ABP, u16 ability).

Usage: python3 -I gba_jobs.py <gba> <out.asm>
"""
import struct
import sys

JOBS = 26


def gba_job(j):
    """GBA job index of SNES/Ultimate job j."""
    if j < 20:
        return j
    if j < 22:
        return j + 4            # Mime, Freelancer
    return j - 2                # Necromancer, Oracle, Cannoneer, Gladiator


def main():
    g = open(sys.argv[1], "rb").read()
    lines = ["; job tables for 26 jobs (tools/gba_jobs.py; GBA data, not committed)"]

    def table(label, base, size):
        lines.append(f"{label}:")
        for j in range(JOBS):
            k = gba_job(j)
            rec = g[base + size * k:base + size * k + size]
            lines.append("        .byte   " + ",".join(f"${b:02x}" for b in rec)
                         + f"     ; {j}")

    table("JobStatTbl", 0x156E04, 4)
    table("JobEquipTbl", 0x156E6C, 4)
    table("JobCmdTbl", 0x15616C, 4)
    table("JobPassiveAbilityTbl", 0x156138, 2)

    # 25 pointers: Freelancer (GBA 25) has no list
    ptrs = [struct.unpack("<I", g[0x155484 + 4 * k:0x155488 + 4 * k])[0] - 0x08000000
            for k in range(JOBS - 1)]
    ends = sorted(set(ptrs)) + [max(ptrs) + 0x40]
    lists = []
    for j in range(JOBS):
        if gba_job(j) >= len(ptrs):
            lists.append([])
            continue
        p = ptrs[gba_job(j)]
        e = min(x for x in ends if x > p)
        items = []
        for k in range((e - p) // 4):
            ap, ab = struct.unpack("<HH", g[p + 4 * k:p + 4 * k + 4])
            if ap == 0 or ap > 999 or ab > 0xff:
                break
            items.append((ap, ab))
        lists.append(items)
    lines.append("JobAbilityListPtrs:")
    for j in range(JOBS):
        lines.append(f"        .addr   JobAbilityList_{j}")
    lines.append("JobAbilityCount:")
    lines.append("        .byte   " + ",".join(str(len(x)) for x in lists))
    lines.append("JobAbilityList:")
    for j, items in enumerate(lists):
        lines.append(f"JobAbilityList_{j}:")
        for ap, ab in items:
            lines.append(f"        .word   {ap}")
            lines.append(f"        .byte   ${ab:02x}")
    open(sys.argv[2], "w").write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
