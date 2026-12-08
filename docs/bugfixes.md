# SNES bugs and FF5 Advance (P2b, 2026-12-08)

FF5 Advance's battle code is a C port of the SNES code, and a faithful one: it
even reproduces some SNES bugs on purpose (the knife formula keeps only bit 0
of the agility term). So each bug the disassembly marks was checked in
Advance's code (Thumb, disassembled with capstone) and only the ones Advance
fixed are fixed in Ultimate, under `ULTIMATE`. The vanilla build is unchanged.

How the GBA routines were found: Advance dispatches attack types, timer
effects and AI conditions through `switch` jump tables (attack types at
0x0E7B9C, GBA case = SNES type + 1; timer effects at 0x07F46C; AI conditions
at 0x0F7E2C); other routines by their constants and struct offsets (GBA
character struct: SNES offset + 10 from Status1 to the stats, +11 from the
monster attack, always-status at +0x85).

## Fixed in Advance, fixed in Ultimate

| SNES routine | Bug | Advance (GBA address) | Ultimate fix |
|---|---|---|---|
| ApplyGear (stat bonuses) | negative equipment bonuses not sign-extended: -1 adds 255, and a stat pushed below 0 wraps | sign-extends (`ldrsb`), clamps below 0 to 0 (0x0ECE68) | `BtlStatBonusSign_ext` sign-extends both bonuses; the existing -1000 check then clamps |
| TimerEffectOld | a stat at 0 becomes 255; monster attack only lowered from 129 up | lowers stats and level only above 1, attack only above 0 (0x0E113C) | `TimerEffectOld_ext`, same rules |
| HandleReactions (party, 1st and 2nd reaction) | after waking a sleeping or charmed target, a non-singing target jumps to the barrier check, so barrier can trigger while paralyzed or berserk | branches to the disabling-status check (0x0FA6FE, 0x0FAD62) | branch target |
| HandleReactions (2nd reaction) | two jumps go back into the first reaction loop | stays in the second loop (0x0FAD48, 0x0FAD7A) | jump target `CheckTargets2Loop` |
| AICondition01 | "dead" test ORs the low HP byte with itself: a target with 256 HP counts as at 0 HP | tests the 16-bit HP (0x0F6BBC) | `CurHP+1` |
| LoadStatsEquipmentAI | a monster's initial HP Leak timer starts from Status3 bit 3 (Haste) | reads Status4 (0x0F27A8) | `Status4` |

## Not fixed in Advance (left as in the SNES)

| SNES routine | Bug | Advance |
|---|---|---|
| KnifeDamage | agility term only contributes 0 or 1 | same, explicitly `(Agi*Lv>>7) & 1` (0x0E44D4) |
| Attack1D (Scan) | the status scan uses bit $08 instead of $04 | same (0x0E9780) |
| HandleReactions | Sword Slap missing from the physical command list | same list (0x0FA3BC and 3 more) |
| HandleUncontrolledParty | no death check: berserkers act as soon as they are raised | same (0x0F1988) |
| AddAttack (Power Drink) | only raises the monster attack bytes | same (0x0E6810) |
| LevelUp | Giant Drink's saved max HP not updated on level up | level up writes only the max HP (0x0E2E70) |

## Not checked or harmless

- Harmless as the disassembly notes: ProcessMenuCommandData (second party
  targets not cleared), Attack62, ApplyEquipmentStatus (wrong target, no
  effect), CheckForDeath (8-bit increment of a 0 HP), blue spell learn loop,
  CheckTargetRedirect (always-charm, no gear gives it), TimerEffectSing
  (monsters never sing), Save/RestoreActionData (the low byte of the word
  table is the right value).
- AdvanceStartingATB (`$0E` not cleared before the initiative loop): its GBA
  code was not found; not changed.
- Fixes named by players (Kiss of Blessing, item duplication, skipping Lenna
  in the third world, walking through walls): their exact mechanics are on fan
  wikis this environment cannot reach; to be checked with a description of
  each.
