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
