# FF5 Advance ROM map (first survey, 2026-12-08)

Made with `tools/gba_find_tables.py` (from FF3 Ultimate): 16-byte probes at 0, 1/4, 1/2
and 3/4 of every SNES data segment, searched in the GBA ROM; each column is
the GBA offset where the segment would start for that probe (`none`: not
found, so the data differs there; `-`: probe skipped, repetitive data).
Segments found whole are copied as is; partly found ones were changed by
Advance (the P2 diff); the rest moved or changed format.

```
unknown_c0cf00               snes C0CF00 size    340  gba start@: - | none | - | -
unknown_c0d240               snes C0D240 size    100  gba start@: 013B454 | 013B454 | - | -
window_gfx                   snes C0D340 size    640  gba start@: 013A334 | none | none | none
overlay_prop                 snes C0D980 size    57C  gba start@: none | none | none | none
map_overlay                  snes C0DF00 size    600  gba start@: - | none | - | none
key_item_name                snes C0E500 size    100  gba start@: - | none | none | none
menu_data                    snes C0E600 size   18BA  gba start@: none | none | none | none
rng_tbl                      snes C0FEC0 size    100  gba start@: 0141AB8 | 0141AB8 | 0141AB8 | 0141AB8
cutscene_stale1              snes C30170 size     90  gba start@: none | none | none | none
cutscene_data                snes C30200 size   7C4D  gba start@: none | none | none | none
cutscene_stale2              snes C3A06F size    291  gba start@: none | none | none | none
menu_tilemaps                snes C3A300 size   164A  gba start@: none | none | none | none
menu_pal                     snes C3B960 size     A0  gba start@: 01579C4,01C7CB4 | - | none | none
map_pal                      snes C3BB00 size   2C00  gba start@: none | none | none | none
big_font_gfx                 snes C3EB00 size   1300  gba start@: none | none | none | none
world_tilemap                snes C70000 size  12210  gba start@: - | none | none | none
dlg_ptrs                     snes C82220 size   10E0  gba start@: none | none | none | none
event_script                 snes C83320 size  1CC7C  gba start@: none | none | none | none
dlg                          snes CA0000 size   FFF5  gba start@: none | none | none | none
sub_tilemap                  snes CB0000 size  2FA40  gba start@: none | none | none | none
map_pal_anim                 snes CDFA40 size    1C0  gba start@: 026E7F4,026E82A | 026E7F4 | 026E7F4,026E80C | 026E7F4
sine_tbl                     snes CDFC00 size    200  gba start@: 013B554 | 013B554 | 013B554 | -
timer_font_gfx               snes CDFE00 size    200  gba start@: none | none | none | none
npc_script                   snes CE0000 size   2294  gba start@: - | none | none | none
event_trigger                snes CE2400 size   1260  gba start@: none | 03BCE54 | 03BCE58 | 03BCE60
entrance_trigger             snes CE36C0 size   2300  gba start@: none | none | none | none
npc_prop                     snes CE59C0 size   423E  gba start@: - | 03B6576 | 03B65CA | 03B6610
map_prop                     snes CE9C00 size   3400  gba start@: 0136760 | none | none | none
monster_pal                  snes CED000 size   2270  gba start@: none | none | none | 01FEEBC
btlgfx_data1                 snes CEF400 size    C00  gba start@: 011AC34 | none | 0132075 | 011A134
map_tileset                  snes CF0000 size   C540  gba start@: none | none | none | none
map_tile_prop                snes CFC540 size   128C  gba start@: none | none | none | none
minimap_gfx                  snes CFD800 size    800  gba start@: none | none | - | -
world_tilemap_ptrs           snes CFE000 size    A00  gba start@: 012E9F0 | none | none | none
world_tile_prop              snes CFEA00 size    6C0  gba start@: none | 013B994 | 013B514 | -
world_tileset                snes CFF0C0 size    900  gba start@: none | none | none | -
world_tile_attr              snes CFF9C0 size    300  gba start@: - | none | none | -
world_pal                    snes CFFCC0 size    300  gba start@: none | none | none | none
monster_prop                 snes D00000 size   3000  gba start@: 014D228 | none | none | none
battle_prop                  snes D03000 size   2000  gba start@: none | none | none | none
monster_item                 snes D05000 size    600  gba start@: - | none | none | none
monster_control              snes D05600 size    600  gba start@: 014A67C | 014A67C | 014A67C | -
monster_name                 snes D05C00 size    C00  gba start@: none | none | none | none
rand_battle_grp              snes D06800 size    800  gba start@: 0140FB8 | 0140FB8 | 0140FB8 | 0140FB8
map_title                    snes D07000 size    800  gba start@: none | none | none | none
event_battle_grp             snes D07800 size    200  gba start@: 013A374 | 013A374 | 013A374 | -
world_battle_grp             snes D07A00 size    600  gba start@: 013A5B4,013A5F4 | 013A5B4 | 013A5B4,013A5FC | 013A5B4
sub_battle_grp               snes D08000 size    400  gba start@: - | - | 013ABB4 | 013ABB4
world_battle_rate            snes D08400 size     C0  gba start@: - | - | - | -
sub_battle_rate              snes D084C0 size     80  gba start@: - | - | - | 013B0B8
monster_release              snes D08600 size    100  gba start@: 0147D14 | 0147D14 | 0147D14 | 0147D14
monster_special_name         snes D08700 size    200  gba start@: none | none | none | none
monster_pos                  snes D08900 size   1000  gba start@: none | none | none | none
monster_special_prop         snes D09900 size    300  gba start@: none | none | none | -
ai_script                    snes D09C00 size   2BFF  gba start@: none | none | 0241BDC | none
song_script_41               snes D0C800 size    7D9  gba start@: none | none | - | none
monster_stencil              snes D0D000 size    BD4  gba start@: none | none | none | none
btlgfx_data2                 snes D0DBD4 size    8F7  gba start@: none | none | none | none
the_end_gfx                  snes D0E4CB size    71A  gba start@: none | none | none | none
battle_data1                 snes D0EC00 size    391  gba start@: 014581C,02638A9,0266A77,0267283 | none | none | none
battle_dlg                   snes D0F000 size    EBC  gba start@: none | none | none | none
battle_data2                 snes D0FFA0 size     60  gba start@: 01556C0 | - | - | 0131FE8
item_prop1                   snes D10000 size    B80  gba start@: none | none | none | none
attack_prop                  snes D10B80 size    800  gba start@: none | none | none | none
item_name                    snes D11380 size    900  gba start@: - | none | none | none
attack_name                  snes D11C80 size    800  gba start@: none | none | none | none
item_prop2                   snes D12480 size    436  gba start@: 0147F40 | none | - | -
status_name                  snes D128B6 size     C0  gba start@: none | none | none | none
shop_prop                    snes D12A00 size    580  gba start@: none | none | - | none
map_treasures                snes D13000 size    210  gba start@: none | none | none | none
treasure_prop                snes D13210 size    3F0  gba start@: none | none | none | none
battle_msg                   snes D13840 size    6CE  gba start@: - | none | none | none
item_desc                    snes D14000 size    3FE  gba start@: none | none | none | none
level_up                     snes D15000 size    2B5  gba start@: none | none | none | 012CA41
job_ability                  snes D152C0 size    16C  gba start@: none | none | none | none
job_name                     snes D15600 size     B0  gba start@: none | none | none | none
job_prop                     snes D156B0 size    134  gba start@: 0156E04 | none | 0156E14 | 01560BC
battle_cmd_name              snes D15800 size    1E0  gba start@: none | none | none | none
battle_cmd_prop              snes D159E0 size    5A0  gba start@: - | - | - | -
passive_ability_name         snes D16200 size    108  gba start@: none | none | none | none
passive_ability_prop         snes D16308 size    14A  gba start@: - | - | 0155EC4 | -
special_ability_name         snes D16700 size    3B1  gba start@: none | none | none | none
special_ability_prop         snes D16AB1 size    4D8  gba start@: none | none | none | 0149494
char_prop                    snes D17000 size    140  gba start@: none | none | none | none
job_ability_desc             snes D17140 size    67A  gba start@: none | none | none | none
attack_gfx1                  snes D17FA0 size   7060  gba start@: none | - | none | -
small_font_gfx               snes D1F000 size   1000  gba start@: - | none | none | none
battle_char_gfx              snes D20000 size  2B900  gba start@: none | none | none | none
btlgfx_data3                 snes D4B900 size    121  gba start@: 013224C | 0132254 | 0132254,04A3804 | none
battle_bg                    snes D4BA21 size   35D0  gba start@: none | none | none | none
sample_brr_33                snes D4F000 size    E7E  gba start@: none | none | none | none
monster_gfx                  snes D50000 size  33000  gba start@: none | none | none | none
btlgfx_data4                 snes D83000 size   1157  gba start@: none | none | none | none
battle_bg_gfx                snes D84157 size   9EA3  gba start@: none | none | none | none
init_npc_switch              snes D8E000 size     80  gba start@: 0141898 | 0141898 | 0141898 | 0141898
event_cond                   snes D8E080 size   1F28  gba start@: none | 03BAB7C | 03BAB81 | 03BAB81
attack_gfx2                  snes D90000 size   7C50  gba start@: - | none | none | none
map_sprite_gfx               snes DA0000 size  18000  gba start@: - | none | none | none
world_gfx                    snes DB8000 size   5000  gba start@: none | none | none | none
kanji_gfx                    snes DBD000 size   2800  gba start@: none | none | none | none
sample_brr_2f                snes DBF800 size    7A3  gba start@: none | none | none | none
map_gfx                      snes DC0000 size  399E4  gba start@: none | none | none | none
map_anim_gfx                 snes DF9B00 size   6100  gba start@: none | none | none | none
map_sprite_pal               snes DFFC00 size    400  gba start@: none | none | none | none
```

Text: TEXT bank 0x36DD54 (6009 strings, tools/gba_text.py). Fonts: dialogue
0x3ED9B0 (12 rows), menu 0x3EED00 and 0x3EF854 (8 rows).
Event data (conditions, triggers, NPCs) around 0x3B0000; event scripts are
in a format of their own (no SNES event bytes found, raw or LZ77).

### Event scripts (P3d notes)

- Index: u32 count 0x8A0 (2208 scripts) at 0x3C08D4, then 2208 u32 offsets
  from 0x3C2B58 (0 ... 0x21CE0), read by the script object's constructor
  (0x0DCD7C; vtable 0x708508). Numbering differs from the SNES's 1940
  events (SNES event 432 is Advance's 1525).
- Interpreter (0x0DFD2C): opcode = script byte, exec = vtable +0x0C
  (0x0DCCB8), then the pointer moves by a per-opcode length table. exec
  calls the handler from a table of C++ member pointers at 0x144CCC (8
  bytes per opcode); each handler calls 0x0DCDD0 with a (group, function)
  pair. Opcodes differ from the SNES ones: SNES `b2 04` (wait) is `41 04`,
  SNES `f3 x y wh` (map tiles) is `75 00 x y w h`.
- Job grants in Advance's script: messages 2262-2264 ("Cannoneer",
  "Gladiator", "Oracle") after the Cloister of the Dead's monster hordes
  (Medal of Smiting, 2259-2261); 2311-2312 Necromancer after Enuo. Both are
  in Advance's new content (P5).
- SNES event command $C6 takes the bit number, not the job: the job menu
  reads $0840-$0842 bit 7 first (job = b1 & $F8 | 7 - b1 & 7). Ultimate:
  b1 $18-$1F set the Ultimate save block + 1 (job 24 = $1F, 25 = $1E).

## Gameplay tables (P2, 2026-12-08)

Found by voting on short probes and by field match matrices (SNES field j
against GBA byte k over all records); converters in `tools/gba_tables.py`.

| SNES table | GBA offset | GBA layout |
|---|---|---|
| monster_prop | 0x14D228 (ids 0-287), 0x14B2A8 (SNES bosses 256+ = GBA 512+) | 36 bytes: SNES 0-29, u16 AI index, byte 31 as u16, 2 pad |
| monster_item | 0x147FBC (+512*8 for bosses) | 4 x u16 item |
| monster_special_prop | 0x146D44 (bosses at GBA 512+) | 2 bytes + 2 pad |
| monster_control | 0x14A67C (bosses at GBA 512+) | as SNES |
| weapon_prop | 0x155810 | 12 bytes: SNES 8-11, 0, 1, 4, 2, 3, 5-7 |
| armor_prop | 0x1468D0 | 12 bytes: SNES 6-9, 0, 1, 4, 2, 3, 5, 10, 11 |
| item_prop (usable) | 0x1496BC | 8 bytes: SNES 4-7, 0, 1, 3, 2 |
| attack_prop | 0x149E7C | 8 bytes: SNES 4-7, 0-3; SNES byte 4 bit 7 ored into byte 0 bit 2 |
| battle_cmd_prop | 0x1478D0 | as attack_prop (commands 83-95: Advance's new job commands) |
| special_ability_prop | 0x1498DC | as attack_prop |
| equip_type | 0x147F40 | as SNES (types 31-63 new) |
| armor element / status | 0x147E38 / 0x147E98 | 8-byte records, only the used entries |
| battle_prop (formations) | 0x14FAA8 | 28 bytes: SNES 0-3, 8 x u16 monster, SNES 12-15, u32 new |
| rand / world / sub battle groups | 0x140FB8 / 0x13A5B4 / 0x13ABB4 | as SNES |
| event_battle_grp | 0x13A374 | as SNES, 144 entries (85-93 and 112-143 new: formations $250-$258, $260-$27E) |
| world / sub battle rate | 0x13AFF8 / 0x13B0B8 | as SNES |
| monster_release | 0x147D14 | as SNES |
| job stats | 0x156E04 | as SNES, Advance's 4 jobs inserted at 20-23 |
| job abilities | 0x1554E8 | u16 AP, u16 ability |
| shops | 0x1572FC | 20 bytes: u16 type, 8 x u16 item, pad |
| item prices | 0x1561D8 | 12 bytes, u32 price first |
| level-up exp/hp/mp | 0x145A28 | 8 bytes per level: u32 exp, u16 hp, u16 mp |
| chests / map chest index | 0x142000 / 0x141BB8 | 8 bytes (u16 contents) / u16 per map |
| passive stat / prop / equip | 0x155E10 / 0x155F48 / 0x155EAC | as SNES |
| magic sword attacks | 0x1572D4 | as SNES |
| AI scripts | 0x241EDC, u32 offsets at 0x241384 (726) | $FC marks a random-choice action; battle structure offsets 6 lower |

## Battle commands (P3b)

Advance's command dispatch: `switch` at 0x0F368A on the routine index (60
cases at 0x0F36C8; each case stub loads the routine address), routine
index from the command id through the map at 0x14591E (the SNES
`_d0ed02`, extended to $62). The SNES commands keep their indices 0-$34.

| Command | Routine index | GBA routine |
|---|---|---|
| $57-$5B Dark Arts L1-5 | $2B (Magic) | the SNES magic command, new spell school |
| $5C Oath | $35 | 0x0579E0 |
| $5D Condemn | $36 | 0x0583B0 |
| $5E Predict | $37 | 0x05820C |
| $5F Open Fire | $38 | 0x0584D4 |
| $60 Combine | $39 | 0x058098 |
| $61 Bladeblitz | $3A | 0x057450 |
| $62 Finisher | $3B | 0x057714 |

Other switch tables: attack types 0x0E7B9C (case = SNES type + 1), timer
effects 0x07F46C, AI conditions 0x0F7E2C.

### Porting Advance's battle code (P3b notes)

- Helper names: `tools/gba_helpers.py` (call-list alignment). Also named by
  hand: 0x0F08E0 Random_0_99, 0x0E5308 CalcFinalDamageMSword (Advance keeps
  the SNES source order of routines), 0x0F6218 trailing call after each
  command (damage numbers).
- Advance's battle state is one structure (r0 / r4 / r5 / r7 = base). Known
  offsets: +0xF44C target character pointer, +0xF45E-+0xF469 = SNES $56-$61
  (AtkMissed $56, Param1-3 $57-$59, TargetDead $61; +0xF458 Attack $50,
  +0xF45A M $52, +0xF45C Defense $54), +0x10F34 NextGFXQueueSlot, +0x10F35
  ProcSequence, +0x10FE8 MultiCommand, +0x10FE9 AtkType[], +0x1107F
  Strength, +0x11080 Agility, +0x11083 Level, +0xFC9B TempDance, +0xFCE0 the
  GFX queue (5-byte entries, as the SNES GFXQueue), +0x1EA8 attacker
  character pointer. +0xF44A: an action index of Advance's own; +0x1D522:
  Open Fire's shot per action (Ultimate: one byte, $7E:FFFF).
- Character structure: Advance's offsets are the SNES ones moved by the
  16-bit equipment fields (+10 from Status1, +11 from MonsterAttack;
  RH/LH weapon are u16 at +0x1A/+0x1C).
- Attack type $84 (Open Fire): shot = shots[index[random 0-15]], 12-byte
  shots (status 1-4, power, message, kill flag); Attack = power +
  0..power/8, M = level^2/256 + 4, Defense = target magic defense (0x05C508).
- Predict (routine $37, 0x05820C): if the Oracle already has a prediction
  pending (+0x1D490[action] != 0) message $6F; otherwise stores each
  participant's HP digit (+0x1D480[k], HP mod 10), queues name $5E,
  animation $54 and an action of attack type $82 with special record
  [character +0x6C] (SpecialPropU 160-169 have type $83). Attack type $82
  (0x05CE30) registers the countdown (Param2) for the Oracle, or cancels it
  (+0x1D47C = $FF) if the Oracle is dead, stone or zombie; the countdown
  messages ($48-$6E "Countdown to ...", $71-$7A "The future brings ...") and
  the delayed effect are handled elsewhere in Advance's turn loop (to find).
- Advance's character structure, command block: +0x65 ActionFlag, +0x66
  Command, +0x67 MonsterTargets, +0x68 PartyTargets, +0x6A SelectedItem
  (u16), +0x6C SelectedItem (byte), +0x6D the second action (0x093A30,
  0x0F1090). The SNES block is $56-$5F, so shifts differ inside it
  (CreatureType $65 is at +0x79).
- Condemn (routine $36, 0x0583B0): as the SNES special-ability commands
  (Animals, Gaia): TempSpell = SelectedItem, the 8-byte record of
  SpecialPropU[TempSpell] copied to the attack info, the selected targets,
  then CastSpell.
- Battle menus (0x096C0C, switch at 0x096C98 on the command's menu id, 36
  cases): $01-$09 the SNES magic menus, which open the list menu 0x09731C
  with list ids 9-$11 as the SNES ($CD39: spellblade 9 ... x-magic $11);
  Advance adds $20 Dark Arts (list $1F), $21 Predict (list $21), $23
  Condemn (list $20) on the same list menu, and $22 Combine (the item menu
  with a mode of its own, 0x099560). The SNES list menu shows the 130-entry
  battle spell list ($2D34, flags $2F3C) scrolled to a school: the three
  new lists need entries past 130 (P4, with the new spells).
- Battle list menus (0x0962C4, switch on the list id at +0xC86C, 35
  cases, the SNES `_c13a96`): ids 9-$11 open the magic list with school
  0-8, as the SNES; Advance adds $1F Dark Arts (school 9, 0x099638), $20
  Condemn (school 10, 0x099614), $21 Predict (school 11, 0x0995F0), $22
  Combine (0x0995E0). School table 0x132DC0 (6 bytes: first, last, rows):
  0 spellblade 00-11, 1 white 12-23, 2 black 24-35, 3 time 36-47, 4
  summon 48-56, 5 blue 5F-7D, 6 song 57-5E, 7 red 12-35, 8 x-magic 00-56,
  9 Dark Arts 7F-88, 10 Condemn 8C-93, 11 Predict 94-96 (three ranks). So
  Advance's battle spell list has about 151 entries per character (the
  SNES `CharSpells`, $2D34: ID, Level, MP, Targetting, Flags x 130, 650
  bytes a character).
- Special ability records by attack type: $82 0x61-0x6A (10: countdown in
  Param2, status in Param3), $83 0xA0-0xA9 (Predict's outcomes Cleansing
  ... Pestilence, Param1 0-7), $85 0x6B-0x9A (Combine's 48 shots, Flame
  Shot ... Mini Cannon), $84 Open Fire, $80 Bladeblitz, $81 Finisher.
  Advance's special names are shifted against the records (Combine -2,
  Predict -3).
- Undead (0x05726C): party target with Undead ($A1) in a slot or a
  Necromancer (GBA job 20); called after each SNES undead test (8 in the
  attack types) and in two of Advance's own attack routines (0x059500,
  0x05CB60).
- ABP Up / EXP Up (0x0573A0, 0x0573F8): value * 150 / 100 for a character
  with $A2 / $A4 in a slot, called from the victory loot code (0x0E27AE,
  0x0E2836).
- Combine (routine $39, 0x058098): the two items chosen (u16, +0xEA16 and
  +0xEA1E per action) give index 0x05721C(ammo, item) = table 0x12CBF0
  [ammo * 16 + item], ammo $100-$102 = 0-2 (Buckshot, Blastshot, Blitzshot;
  Ultimate items $79-$7B), item by 0x05705C: $FC Flame Scroll 0, $FD 1,
  $FE 2, $62 Ash 3, $5A Shuriken 4, $5B Fuma 5, $E7 Turtle Shell 6, $EA
  Dragon Fang 7, $EB Dark Matter 8, $F2 Goliath Tonic 9, $F3 Power Drink 10,
  $F5 Iron Draft 11, $F4 Speed Shake 12, $F6 Hero Cocktail 13, $EC Gold
  Needle 14, $ED Mallet 15; special record = $6B + index, cast with
  TempIsEffect. Attack type $85 (0x05BB50): misses targets with Status3 bit
  1 (+0x26) or AlwaysStatus3 bit 1, then by Param3 (cases 1-9, table
  0x05BC58) damage (0x05CB2C) plus a status, 1000/2000/3000 for Needle
  (0x05CAA8), double damage versus dragons/humans (0x05CBE8), a SNES attack
  type routine (0x0EA514) for Vulner. The guide (Djibriel, GameFAQs) lists
  the same 48 shots with their effects.
- Condemn (from the guide): eight countdown effects, single target, no MP,
  never misses, fails on Heavy and on a target already condemned; timer 15,
  10, 7 or 5 ticks by the Oracle's job level (Condemn, Predict, ABP Up, Read
  Ahead learned), halved by Haste, doubled by Slow, stopped by Stop:
  Rejuvenation (heal, also undead), Recuperation (status removal),
  Brimstone (fire), Black Frost (ice), Judgment (lightning), Salientia
  (toad), Doom (death, no exp loss), Still Wing (stop). Names are special
  ability names $AA-$B1.
- Predict (from the guide): three ranks (attacks $FD-$FF, countdown 5, 4,
  3); the outcome by the last digit of the caster's MP: 0 Cleansing, 1
  Deluge (toad), 2 Eruption (sap), 3 Starfall (death), 4 Rockslide, 5
  Divine Judgment (restores MP), 6 Healing Wind (dispel), 7 Blessing
  (regen), 8 Hurricane (silence), 9 Pestilence (poison, own party); power
  by the last digit of the target's HP (special records $A0-$A9, type
  $83). Countdown engine: 0x058968, 0x05A334, 0x05A3D0 (timer tick
  0x07F31C).
- Dark Arts learning (0x0E2A20): table 0x12CDC4 (u16 monster, u8 spell), the
  killer of each monster recorded at the end of the death routine
  (0x0E35C0: +0x1D470 + target index).

## Backgrounds (checked 2026-12-08)

- Field tilesets: the SNES ones, pixel for pixel. All 39 SNES map graphics
  sets are found tile for tile in Advance's LZ77 blocks (0x2C8818-0x343A70,
  8-byte header `01 00 00 00`, tile count): 6872 of 6872 tiles identical
  (Advance adds a few tiles to some sets). Nothing to import.
- Battle backgrounds: repainted. Table 0x1305F8, 34 entries of three
  pointers (same order as the SNES's 34): LZ77 tiles (header 1, 544 4bpp
  tiles), tilemap (header 2, 0x220 entries, 32 x 17, palette in bits
  12-15), palette (header 3, 96 colours). 256 x 136 pixels, nearly every
  tile unique (2 of them, ids 14 and 31, are small: 59 and 66 tiles).
- SNES battle background: BG2 in mode 2, tiles $80-$FF only (128 tiles,
  VRAM $0800-$0FFF), 2 palettes (bit 7 of the layout byte picks palette 1
  or 2), 32 x 20 layout (256 x 160). In a Goblin battle VRAM words
  $1800-$1BFF, $4C00-$4FFF, $5C00-$5FFF and $6800-$6FFF read empty, BG
  palettes 5 and 6 unused: not enough for Advance's 544 tiles and 6
  palettes as they are. A clustering preview (tools to come, P5b) keeps
  natural scenes at 256 tiles; 128 tiles is visibly blocky.

## New monsters (checked 2026-12-09)

- Formations (0x14FAA8, 28 bytes): Advance's new ones are $200-$27E (127,
  past the SNES's 512: $200-$245 random battles of the new dungeons,
  $250-$258 and $260-$27E event battles with the boss flag, the rest unused); monster IDs are u16, $FF empty, and the SNES boss
  flag (Flags $20, SNES byte 15) still adds 256 to every slot.
- Stat records (36 bytes; u16 at +30 the name id, u16 at +32 the AI
  script): ordinary 0x14D228 (ids 0-287), bosses 0x14B2A8 (boss-flag id k
  = record k).
- New ordinary monsters: ids 256-280 (25), used without the boss flag next
  to SNES monsters in the same formation (e.g. $222: $10A, $A2, $A2). Name
  ids 384-395 (Soul Eater ... Hades), 279 and 280 reuse SNES names.
- New bosses: boss-flag ids $80-$99 (26: Grand Aevis, Dark Elemental,
  Omega Mk.II x3, Guardian x2, Launcher x2, Wave Cannon, Archeodemon,
  Enuo x2, the summons Ifrit ... Bahamut, Neo Shinryu, Gil Turtle, Omega,
  Tonberry) and $A0-$D5 (54: the Cloister of the Dead's rematches of SNES
  bosses with new stats). Names 396-404 and SNES boss names.
- SNES: BattleMonsterID is 16-bit per slot (>255 boss), but the formation
  has one boss flag for all slots, and CopyMonsterStats picks the stat
  table from slot 0. IDs 384-511 (boss flag + $80-$FF) are unused: the new
  bosses map there as they are (384 + k - $80 ... 469), the 25 new
  ordinary monsters after them (470-494), which needs a per-slot high bit
  for formations mixing them with SNES monsters.
- Monster graphics: 0x130790, 736 pairs of pointers per monster id (bosses
  512 + k): LZ77 tiles (header 1, tile count, 4bpp, the w x h rectangle row
  by row, empty tiles included) and a palette (header 3, 16 colours); size
  in tiles at 0x145D40 (4 bytes: w, h, flags). A monster's picture is its
  entry here, not its name: "Enuo" ($8D), its hands ($8E) and "Neo
  Shinryu" ($96) are hidden controllers with the 1 x 1 empty tile of the
  SNES's hidden parts; the bodies seen are $8C/$8F (Enuo, 14 x 17) and $85
  (Shinryu's tiles, a new palette). 0x11795C is attack animation graphics.

## New maps (P5.2, started 2026-12-09)

- Map properties: 0x136760, 28-byte records (u16 map id, then the SNES's
  record from byte 2; 497 of the 512 SNES maps identical in their first 26
  bytes), 547 maps: Advance adds 512-546 (35). Its loader (0x066118)
  copies the record to RAM (+0x1010 of the field object). Layer ids of the
  new maps go past the SNES's 323 tilemaps.
- SNES side: MapProp is read as map index x 26 (bank CE has room after it
  since the monster palettes moved); layers are 10-bit tilemap ids into 323
  SNES-LZ tilemaps (SubTilemapPtrs).
- Tilemaps: the layer reader (0x0655E4) takes the 10-bit layer id - 1 from
  the copied record (+0x101C) to 0x02ADB4, which reads a pointer from a
  table built in EWRAM at 0x020000A4 during the map load (empty again by
  the end of the frame) and decompresses it with 0x08000E30 (Thumb, a
  custom format: header byte $70 and a 24-bit size, $1000 for a 64 x 64
  layer; several modes, Huffman-like). The pointers come from the resource
  table 0x7086AC (549 u32 pointers; 380 entries of type $70, about the
  SNES's 323 tilemaps plus Advance's new ones; the opening's Tycoon layers
  are entries 37-39 at 0x2A0CDC, 0x2A0FDC, 0x2A10CC).
- Decompressor (ported to `tools/gba_lz.py`, identical output to the
  routine run in the emulator on all 380 layers): bit stream read MSB
  first from little-endian u32 words; header byte H. H bits 3-4: literals
  as two canonical Huffman symbols of 4 bits (1), one of 8 bits (2) or raw
  bytes; H bits 0-2: LZ variant (0/5-7: 2-bit op, 2 distance classes; 1:
  flag bit, 4 classes, length 4 bits + 3; 2: flag bit, 7 classes, class 7
  = long run or literal run with a 4-bit varint; 3: the same on 16-bit
  words, 3 classes; 4: literals only); distance classes are 4-bit widths
  with running bases; H bits 5-7: delta filter (nibbles, bytes, halfwords,
  low/high bytes).
- Layers: layer id L is resource entry L + 27. Ids 1-323 are the SNES's
  (315 identical; the 8 SNES slots holding a 1-byte placeholder, ids 30,
  53, 118, 119, 145, 173, 185, 301, are filled by Advance), 324-380 new.
- Per-map tables, all 547 maps, SNES record layouts kept:
  exits 0x13CA84 (u16 first record per map, 548 entries) + 0x13CECC
  (12 bytes: x, y, u16 map, flags, ?, ?, dest x, dest y, 3 pad; SNES byte
  3 = map bits 8-9 | flags); event triggers 0x3BCE0C and NPCs 0x3B6514
  (u16 byte offsets from the table start, 4- and 7-byte SNES records);
  chests 0x141BB8 (u16 first chest, one per map, no total) + 0x142000;
  random battles: groups per map 0x13ABB4 (u16), rates 0x13B0B8 (2 bits),
  battle groups 0x140FB8 (Advance's 256-283 for the new maps).
- Advance's additions are numbered right after the SNES's: new event
  conditions from 704 ($2C0), new NPC scripts from 928 ($3A0), chests
  252-336, map titles 164-197 (GBA strings 5811 + i).
- Advance also edits a few SNES maps: event triggers added on maps 4, 206
  and 319, NPCs changed or added on 35 maps (P5.4, how the new areas are
  reached).


## Events (P5.3, 2026-12-09)

- Event id -> script: u16 table at 0x142C58 (script index + 1, 0 = none;
  identical scripts are shared). Scripts: u32 offsets at 0x3C08D8 (2208),
  data at 0x3C2B58. Command lengths: 0x144B70 (0 = the handler moves the
  pointer itself); handlers at 0x144CCC (C++ member pointers, second word).
- Conditions 0x3BAA9C (816) and NPC scripts 0x3BE268 (1152): u16 offsets
  from the table start, the SNES's formats plus $F4/$F3 (flag $02xx set /
  clear) and one $F2 x y test.
- Command mapping (Advance -> SNES): see `tools/gba_events.py`. Shape:
  $00-$2C mostly 1-byte party actions and waits (Advance $12-$1C = SNES
  $00-$0C, $1D-$2B = $70-$7E, $7C-$9C = $20-$40), $2D-$32 flags/dialogue/
  shop ($A0-$A5), $33/$34 flags $02xx (Advance only), object actions $A6+
  (operand = object; SNES $80+object, action), $5C dialogue (Advance text
  index; bit 15 kept), $61 call (script index + 1), $62/$63/$64 repeat and
  parallel blocks with absolute start/end offsets (SNES $CE/$CF/$C7 with a
  length), $75/$76 tile changes (flags, x, y, w-1, h-1), $77 end.
- Advance's third flag bank lives at its save data + 0x7BC (the $00xx bank
  at + 0x6EC); $FB n tests bit $F3 + n of the learned-attacks bits (the
  Dark Arts), $73 asks a yes/no question and runs a script on yes, $FC is
  the timer.
