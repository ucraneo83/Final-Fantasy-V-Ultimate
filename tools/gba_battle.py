"""Battle tables with Advance's new entries (FF5 Ultimate, P3b).

Writes battle_ult.asm (build/gba, never committed: GBA data) with, in the
SNES record layouts and Advance's attack encoding (byte 4 = attack type
$00-$8F, the SNES "hits dead targets" bit 7 of byte 4 moved to bit 2 of
byte 0; docs/gba_map.md):

  CmdPropU         99 x 8   battle command properties (SNES 96)
  CmdDelayU        99       command time delay
  CmdStatBonusU    99 x 4   command stat bonuses
  CmdMapU          99       command -> command routine index ($35-$3B new)
  SpecialPropU    170 x 8   special ability attack properties (SNES 105;
                            Advance's Oath, Condemn, Predict, Combine...)

Usage: python3 -I gba_battle.py <gba> <out.asm>
"""
import sys

ITEM4 = [4, 5, 6, 7, 0, 1, 2, 3]       # Advance's 8-byte records: second half first


def main():
    g = open(sys.argv[1], "rb").read()
    lines = ["; battle tables with Advance's entries (tools/gba_battle.py; GBA data, not committed)"]

    def rows(label, recs):
        lines.append(f"{label}:")
        for r in recs:
            lines.append("        .byte   " + ",".join(f"${b:02x}" for b in r))

    def attack8(base, n):
        return [bytes(g[base + 8 * i + p] for p in ITEM4) for i in range(n)]

    rows("CmdPropU", attack8(0x1478D0, 99))
    rows("CmdDelayU", [g[0x147CB0:0x147CB0 + 99]])
    rows("CmdStatBonusU", [g[0x155FAC + 4 * i:0x155FAC + 4 * i + 4] for i in range(99)])
    rows("CmdMapU", [g[0x14591E:0x14591E + 99]])
    rows("SpecialPropU", attack8(0x1498DC, 170))
    open(sys.argv[2], "w").write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
