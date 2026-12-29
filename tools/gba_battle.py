"""Battle tables with Advance's new entries (FF5 Ultimate, P3b).

Writes battle_ult.asm (build/gba, never committed: GBA data) with, in the
SNES record layouts and Advance's attack encoding (byte 4 = attack type
$00-$8F, the SNES "hits dead targets" bit 7 of byte 4 moved to bit 2 of
byte 0; docs/gba_map.md):

  CmdPropU         99 x 8   battle command properties (SNES 96)
  CmdDelayU        99       command time delay
  CmdDisableU      99 x 2   statuses (1, 2) that grey the command out
  CmdStatBonusU    99 x 4   command stat bonuses
  CmdMapU          99       command -> command routine index ($35-$3B new)
  SpecialPropU    180 x 8   special ability attack properties (SNES 105;
                            Advance's Oath, Condemn, Predict, Combine...;
                            Predict's outcomes $61-$6A get attack type $86)
  CmdMenuU         99       battle menu of each command
  CannonIndex      16       Open Fire: random 0-15 -> shot
  CannonShots     4 x 12    Open Fire shots
  FinisherRows    5 x 16    Finisher outcome by job level and random
  OathMonsters     16       Oath: demon by random 0-15
  DungeonRateU    4 x 2     dungeon encounter rate values (SNES _c0cb09)
  DarkArtsMonsters n x 3   monster (u16) whose kill by a Necromancer
                           teaches Dark Arts spell (u8)
  PredictOutcome  10 x 8    Predict outcome: status 1-4, element, case
  PredictRate/HPPower/HPStatus/Power  10 each  Predict's percentage tables
  PredictMsg      50        countdown messages (stage 5..1 x outcome)
  CondemnTimer     5        Condemn timer reduction by Oracle job level
  CondemnAnim      8        Condemn effect animation (SNES spell ids)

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
    rows("CmdDisableU", [g[0x147BE8 + 2 * i:0x147BEA + 2 * i] for i in range(99)])
    rows("CmdStatBonusU", [g[0x155FAC + 4 * i:0x155FAC + 4 * i + 4] for i in range(99)])
    rows("CmdMapU", [g[0x14591E:0x14591E + 99]])
    sp = attack8(0x1498DC, 180)
    # Predict's outcomes ($61-$6A, Param2 power, Param3 element) are type
    # $82 in Advance, as its rank records ($B0-$B2, Param2 countdown):
    # Ultimate gives the outcomes attack type $86 (unused by Advance)
    sp = [r[:4] + b"\x86" + r[5:] if 0x61 <= i <= 0x6A else r for i, r in enumerate(sp)]
    rows("SpecialPropU", sp)
    # Cannoneer's Open Fire (attack type $84): shot index by random 0-15,
    # shots of 12 bytes (status 1-4, power, message, kill flag)
    # battle menu for each command (99): Advance's own menus $20-$23 (Dark
    # Arts, Predict, Combine, Condemn)
    rows("CmdMenuU", [g[0x132E08:0x132E08 + 99]])
    rows("CannonIndex", [g[0x12CE84:0x12CE84 + 16]])
    rows("CannonShots", [g[0x12CE54 + 12 * k:0x12CE54 + 12 * k + 12] for k in range(4)])
    # Gladiator's Finisher: outcome (0 fails, 1 fights, 2 Finisher) by
    # Gladiator job level 0-4 (rows) and random 0-15
    rows("FinisherRows", [g[0x12CE94 + 16 * k:0x12CE94 + 16 * k + 16] for k in range(5)])
    # Necromancer's Oath: demon (monster id, low byte of Advance's u16) by
    # random 0-15
    rows("OathMonsters", [g[0x12CD84:0x12CD84 + 32:2]])
    # Dark Arts learned when a Necromancer kills these monsters (Advance
    # 0x12CDC4: u16 monster, u8 spell index 0-8 = attack $F3 + index):
    # GBA ids 0-255 as the SNES, bosses 512-639 are SNES 256-383; Advance's
    # new monsters (256-511) and bosses (640+) come with P5
    da = []
    for k in range(27):
        m = g[0x12CDC4 + 4 * k] | g[0x12CDC5 + 4 * k] << 8
        if m < 256 or 512 <= m < 640:
            da.append((m if m < 256 else m - 256, g[0x12CDC6 + 4 * k]))
    lines.append("DarkArtsMonsters:")
    for m, n in da:
        lines.append(f"        .word   ${m:04x}")
        lines.append(f"        .byte   {n}")
    lines.append("        .word   $ffff                   ; end")
    # Oracle (Advance 0x05820C, 0x058968, 0x0590BC, 0x05B8DC, 0x05858C):
    # Predict's outcome records (0x12CC50: status 1-4, element, case), its
    # percentages by case (0x12CCA0) and by the target's HP digit (0x12CCB4
    # power, 0x12CCC8 status), base power by outcome (0x12CCF0), countdown
    # messages (0x12CD0C: GBA text ids, battle message = id - 2546, stage 5
    # first, 10 outcomes each); Condemn's timer reduction by Oracle job
    # level (0x12CE34) and effect animations (0x12CE39)
    rows("PredictOutcome", [g[0x12CC50 + 8 * k:0x12CC58 + 8 * k] for k in range(10)])
    for lab, a in (("PredictRate", 0x12CCA0), ("PredictHPPower", 0x12CCB4),
                   ("PredictHPStatus", 0x12CCC8), ("PredictPower", 0x12CCF0)):
        rows(lab, [bytes(g[a + 2 * k] for k in range(10))])
    rows("PredictMsg", [bytes((g[0x12CD0C + 2 * k] | g[0x12CD0D + 2 * k] << 8) - 2546 for k in range(50))])
    rows("CondemnTimer", [g[0x12CE34:0x12CE39]])
    rows("CondemnAnim", [g[0x12CE39:0x12CE41]])
    # dungeon encounter rate values by rate index (Advance lowered 2 and 3)
    rows("DungeonRateU", [g[0x13C1EC:0x13C1F4]])
    open(sys.argv[2], "w").write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
