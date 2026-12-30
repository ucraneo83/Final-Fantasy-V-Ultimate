
# the assembler
ASM = ca65
ASMFLAGS = -g -I include
VERSION_EXT =

# the linker
LINK = ld65
LINKFLAGS =

# list of ROM versions
# ff5-ult: FF5 Ultimate (japanese sources, 4 MB, Advance content); ff5-en
# (RPGe) is still buildable on its own but is not part of FF5 Ultimate
VERSIONS = ff5-jp ff5-ult
OBJ_DIR = obj
ROM_DIR = rom
ROMS = $(foreach V, $(VERSIONS), $(ROM_DIR)/$(V).sfc)

# the SPC program
SPC_PRG = src/sound/ff5-spc.dat

.PHONY: all rip check gba-text clean spc distclean rng lz cmp text world_tilemap \
	battle_bg_tiles battle_bg_flip $(VERSIONS) ff5-en

# disable default suffix rules
.SUFFIXES:

# make all versions
all: $(VERSIONS)

PYTHON := python3
export PYTHONPATH := tools/romtools:$(PYTHONPATH)

# install submodules
setup:
	git submodule update --init --recursive --force

# rip data from ROMs
rip: setup
	$(PYTHON) tools/extract_assets.py

# FF5 Ultimate: the user's FF5 Advance (USA) ROM, never committed
GBA_ROM ?= vanilla_gba/ff5a.gba
GBA_BUILD = build/gba

# dump the whole GBA script (copyrighted text: build/ is untracked)
$(GBA_BUILD)/battle_ult.asm: $(GBA_ROM) tools/gba_battle.py
	mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_battle.py $(GBA_ROM) $@

$(GBA_BUILD)/jobs_ult.asm: $(GBA_ROM) tools/gba_jobs.py
	mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_jobs.py $(GBA_ROM) $@

gba-text: $(GBA_BUILD)/text.en.txt
$(GBA_BUILD)/text.en.txt: $(GBA_ROM) tools/gba_text.py
	mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_text.py $(GBA_ROM) > $@

# build the japanese rom and check it against the original (regression base)
check: ff5-jp
	$(PYTHON) -I tools/check_rom.py $(FF5_JP_PATH) c1bc267d

# shuffle the RNG table
rng:
	$(PYTHON) tools/shuffle_rng.py src/field/rng_tbl.dat

spc: $(SPC_PRG)

# remove all intermediate files
clean:
	$(RM) -r $(ROM_DIR) $(OBJ_DIR)
	find ./src -name "*.cmp" -type f -delete
	find ./src -name "*.lz" -type f -delete
	find ./src -name "*.bgt" -type f -delete
	find ./src -name "*.bgf" -type f -delete
	find ./src/text -name "*.dat" -type f -delete
	$(RM) ./src/field/world_tilemap.dat
	$(RM) $(SPC_PRG)

# remove all ripped assets
distclean: clean
	$(PYTHON) tools/clean_assets.py tools/rip_list_jp.json
	$(PYTHON) tools/clean_assets.py tools/rip_list_en.json
	$(RM) -rf ./src/field/world_tilemap

# ROM filenames
FF5_JP_PATH = $(ROM_DIR)/ff5-jp.sfc
FF5_EN_PATH = $(ROM_DIR)/ff5-en.sfc
FF5_ULT_PATH = $(ROM_DIR)/ff5-ult.sfc

ff5-jp: $(FF5_JP_PATH)
ff5-en: $(FF5_EN_PATH)
ff5-ult: $(FF5_ULT_PATH)

# set up target-specific variables
ff5-jp: VERSION_EXT = jp
ff5-en: VERSION_EXT = en
ff5-ult: VERSION_EXT = ult

ff5-jp: ASMFLAGS += -D ROM_VERSION=0
ff5-en: ASMFLAGS += -D LANG_EN=1 -D ROM_VERSION=0
ff5-ult: ASMFLAGS += -D ROM_VERSION=0 -D ULTIMATE=1 --bin-include-dir $(GBA_BUILD) -I $(GBA_BUILD)

%.lz: %
	$(PYTHON) tools/ff5_compress.py $< lzss

%.cmp: %
	$(PYTHON) tools/ff5_compress.py $< multi

# list of all include files
INC_FILES = $(wildcard include/*.inc) $(wildcard include/*/*.inc)

# target-specific object filenames
OBJ_FILES_JP = $(foreach M,$(MODULES),$(OBJ_DIR)/$(M)-jp.o)
OBJ_FILES_EN = $(foreach M,$(MODULES),$(OBJ_DIR)/$(M)-en.o)
OBJ_FILES_ULT = $(foreach M,$(MODULES),$(OBJ_DIR)/$(M)-ult.o) $(OBJ_DIR)/ex-ult.o

# FF5 Ultimate extension module (banks e0-ff); its GBA-derived data is made
# under build/gba at build time from the user's GBA ROM
EX_SRC := $(wildcard src/ex/*)
EX_GBA_DATA = $(GBA_BUILD)/battle_ult.asm $(GBA_BUILD)/jobs_ult.asm $(GBA_BUILD)/dlg_font.bin $(GBA_BUILD)/dlg_width.bin \
	$(GBA_BUILD)/dlg_en.bin $(GBA_BUILD)/dlg_en_ptrs.bin $(GBA_BUILD)/menu_text_en.asm \
	$(GBA_BUILD)/names_en.asm $(GBA_BUILD)/desc_en.asm $(GBA_BUILD)/menu_vwf_font.bin \
	$(GBA_BUILD)/battle_text_en.asm $(GBA_BUILD)/portraits_u.bin
$(GBA_BUILD)/portraits_u.bin: $(GBA_ROM) tools/gba_portraits.py tools/gba_monsters.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_portraits.py $(GBA_ROM) $@
$(GBA_BUILD)/battle_text_en.asm: $(GBA_ROM) tools/gba_battle_text.py tools/ff5u_charmap.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_battle_text.py $(GBA_ROM) $@
$(GBA_BUILD)/menu_vwf_font.bin: $(GBA_ROM) tools/gba_menu_vwf_font.py tools/ff5u_charmap.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_menu_vwf_font.py $(GBA_ROM) $@
$(GBA_BUILD)/desc_en.asm: $(GBA_ROM) tools/gba_desc.py tools/ff5u_charmap.py $(GBA_BUILD)/menu_vwf_font.bin
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_desc.py $(GBA_ROM) $(GBA_BUILD)/menu_vwf_font.bin $@
$(OBJ_DIR)/gfx-ult.o: $(GBA_BUILD)/small_font_en.2bpp $(GBA_BUILD)/battle_char_new.4bpp

# battle sprites and palettes of Advance's four jobs (Galuf: his SNES Mime)
$(GBA_BUILD)/battle_char_new.4bpp $(GBA_BUILD)/battle_char_pal_new.pal &: $(GBA_ROM) tools/gba_sprites.py \
		src/gfx/battle_char_gfx/gfx_0040.4bpp src/gfx/battle_char_pal/pal_0040.pal
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_sprites.py $(GBA_ROM) $(GBA_BUILD) src/gfx/battle_char_gfx/gfx_0040.4bpp src/gfx/battle_char_pal/pal_0040.pal

# Advance's new monsters as SNES ids 384-511 (P4): records and formation bits
MONSTER_NEW = $(foreach N,monster_prop_new monster_item_new monster_control_new monster_release_new monster_special_new battle_hi monster_namehi_new,$(GBA_BUILD)/$(N).dat) $(GBA_BUILD)/monster_ai_new.asm $(GBA_BUILD)/monster_gfxprop_u.dat \
	$(foreach N,monster_gfx_new.dat monster_pal_new.pal monster_stencil_small_new.dat monster_stencil_large_new.dat battle_prop_new.dat monster_pos_new.dat,$(GBA_BUILD)/$(N))
$(OBJ_DIR)/battle-ult.o $(OBJ_DIR)/gfx-ult.o: $(MONSTER_NEW)
MONSTER_SNES = src/gfx/monster_stencil_small.dat src/gfx/monster_stencil_large.dat src/gfx/monster.pal src/battle/monster_release.dat
$(MONSTER_NEW) &: $(GBA_ROM) tools/gba_monsters.py src/gfx/gfx-main.asm $(MONSTER_SNES)
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_monsters.py $(GBA_ROM) $(GBA_BUILD) src/gfx/gfx-main.asm $(MONSTER_SNES)

# english name tables (fixed-length, short) and full names
ULT_NAMES = item_name magic_name attack_name monster_name monster_special_name status_name battle_cmd_name passive_ability_name special_ability_name job_name char_name shop_name
ULT_NAME_DATS = $(foreach N,$(ULT_NAMES),$(GBA_BUILD)/$(N)_ult.dat)
$(OBJ_DIR)/text-ult.o $(OBJ_DIR)/menu-ult.o: $(ULT_NAME_DATS) $(GBA_BUILD)/name_grid.inc
$(ULT_NAME_DATS) $(GBA_BUILD)/names_en.asm $(GBA_BUILD)/name_grid.inc $(GBA_BUILD)/credits_label.inc $(GBA_BUILD)/credits_codes.inc $(GBA_BUILD)/psychic_stats.inc $(GBA_BUILD)/extra_u.inc $(GBA_BUILD)/btl_hands_u.inc &: $(GBA_ROM) text_jp tools/gba_names.py tools/ff5u_charmap.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_names.py $(GBA_ROM) src/text $(GBA_BUILD)

# Advance's bestiary: the entry of each monster (P6)
$(OBJ_DIR)/ex-ult.o: $(GBA_BUILD)/extra_u.inc src/ex/extra.asm src/ex/menu_u.asm $(GBA_BUILD)/bestiary_u.inc $(GBA_BUILD)/achieve_u.inc $(GBA_BUILD)/music_u.inc $(GBA_BUILD)/config_u.inc
$(GBA_BUILD)/config_u.inc: $(GBA_ROM) tools/gba_config_u.py tools/ff5u_charmap.py
	$(PYTHON) -I tools/gba_config_u.py $(GBA_ROM) $(GBA_BUILD)
$(GBA_BUILD)/music_u.inc: $(GBA_ROM) tools/gba_music.py tools/ff5u_charmap.py
	$(PYTHON) -I tools/gba_music.py $(GBA_ROM) $(GBA_BUILD)
$(GBA_BUILD)/achieve_u.inc: $(GBA_ROM) tools/gen_achievements.py $(GBA_BUILD)/menu_vwf_font.bin $(wildcard assets/achievements/achievements.txt)
	$(PYTHON) -I tools/gen_achievements.py $(GBA_ROM) $(GBA_BUILD)
$(GBA_BUILD)/bestiary_u.inc: $(GBA_ROM) tools/gba_bestiary.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_bestiary.py $(GBA_ROM) $(GBA_BUILD)

# Advance's battle backgrounds reduced to the SNES battle screen (P5b, R4)
$(OBJ_DIR)/btlgfx-ult.o: $(GBA_BUILD)/battle_bg_u.dat $(GBA_BUILD)/battle_bg_u.inc
$(OBJ_DIR)/btlgfx-ult.o: $(GBA_BUILD)/btl_hands_u.inc
$(OBJ_DIR)/btlgfx-ult.o: $(GBA_BUILD)/battle_bg_u2.dat $(GBA_BUILD)/battle_bg_u3.dat
$(OBJ_DIR)/btlgfx-ult.o: $(GBA_BUILD)/credits_label.inc $(GBA_BUILD)/credits_codes.inc
$(OBJ_DIR)/btlgfx-ult.o: src/btlgfx/credits_vwf.asm
$(GBA_BUILD)/battle_bg_u.dat $(GBA_BUILD)/battle_bg_u2.dat $(GBA_BUILD)/battle_bg_u3.dat $(GBA_BUILD)/battle_bg_u.inc &: $(GBA_ROM) src/gfx/attack_pal/pal_0006.pal tools/gba_battle_bg.py tools/gba_battle_bg2.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_battle_bg.py $(GBA_ROM) src/gfx/attack_pal/pal_0006.pal src/gfx/attack_pal/pal_0007.pal $(GBA_BUILD)

# Advance's battle effects (tools/gba_effects.py, ex/effect_u.asm)
EFF_FILES = $(GBA_BUILD)/eff_data.inc $(GBA_BUILD)/eff_scripts.inc $(GBA_BUILD)/eff_script_ptrs.inc
$(OBJ_DIR)/ex-ult.o: src/ex/effect_u.asm
$(OBJ_DIR)/btlgfx-ult.o $(OBJ_DIR)/ex-ult.o: $(EFF_FILES)
$(EFF_FILES) &: $(GBA_ROM) src/btlgfx/btlgfx-main.asm tools/gba_effects.py tools/gba_effects.json
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_effects.py $(GBA_ROM) src/btlgfx/btlgfx-main.asm $(GBA_BUILD)

# Advance's new weapons in battle (tools/gba_weapon_anim.py)
$(OBJ_DIR)/btlgfx-ult.o: $(GBA_BUILD)/weapon_anim_u.inc
$(OBJ_DIR)/ex-ult.o: $(GBA_BUILD)/weapon_pal_u.inc
$(GBA_BUILD)/weapon_anim_u.inc $(GBA_BUILD)/weapon_pal_u.inc &: $(GBA_ROM) tools/gba_weapon_anim.py src/gfx/attack_pal/pal_0006.pal
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_weapon_anim.py $(GBA_ROM) src/gfx/attack_pal $(GBA_BUILD)

# the field's yes/no window in English (tools/gba_yesno.py)
$(OBJ_DIR)/gfx-ult.o: $(GBA_BUILD)/window_ult.4bpp
$(GBA_BUILD)/window_ult.4bpp: $(GBA_ROM) src/gfx/window_jp.4bpp tools/gba_yesno.py tools/gba_font.py tools/ff5u_charmap.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_yesno.py $(GBA_ROM) src/gfx/window_jp.4bpp $@

# the title menu's sprites (tools/gba_title.py)
$(OBJ_DIR)/ex-ult.o: $(GBA_BUILD)/title_menu.dat
$(GBA_BUILD)/title_menu.dat: $(GBA_ROM) assets/title_ribbon.txt tools/gba_title.py tools/gba_font.py tools/gba_miss.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_title.py $(GBA_ROM) $@

# Advance's own opening (tools/gba_intro.py)
$(OBJ_DIR)/ex-ult.o: $(GBA_BUILD)/intro_u.inc
$(GBA_BUILD)/intro_u.inc: $(GBA_ROM) tools/gba_intro.py tools/gba_intro.json tools/gba_font.py tools/gba_text.py tools/gba_miss.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_intro.py $(GBA_ROM) $(GBA_BUILD)

# the achievements' icons (tools/gen_achieve_icons.py)
$(OBJ_DIR)/ex-ult.o: $(GBA_BUILD)/achieve_icons.dat
$(GBA_BUILD)/achieve_icons.dat: $(GBA_ROM) tools/gen_achieve_icons.py tools/gba_monsters.py $(GBA_BUILD)/battle_char_new.4bpp $(wildcard assets/achievements/*.png)
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gen_achieve_icons.py $(GBA_ROM) $(GBA_BUILD)

# the menus' L and R tabs (tools/gba_buttons.py)
$(OBJ_DIR)/ex-ult.o: $(GBA_BUILD)/menu_tabs.dat $(GBA_BUILD)/menu_buttons.dat
$(GBA_BUILD)/menu_tabs.dat $(GBA_BUILD)/menu_buttons.dat &: $(GBA_ROM) tools/gba_buttons.py tools/gba_miss.py tools/ff5u_charmap.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_buttons.py $(GBA_ROM) $(GBA_BUILD)/menu_tabs.dat $(GBA_BUILD)/menu_buttons.dat

# the temple on the sea floor (tools/gba_temple.py)
$(OBJ_DIR)/ex-ult.o: $(GBA_BUILD)/temple_tiles.dat $(GBA_BUILD)/temple_u.inc src/ex/temple_u.asm
$(GBA_BUILD)/temple_tiles.dat $(GBA_BUILD)/temple_u.inc &: $(GBA_ROM) tools/gba_temple.py tools/gba_miss.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_temple.py $(GBA_ROM) $(GBA_BUILD)/temple_tiles.dat $(GBA_BUILD)/temple_u.inc

# the shop's marks (tools/gba_shop.py)
$(OBJ_DIR)/ex-ult.o: $(GBA_BUILD)/shop_marks.dat
$(GBA_BUILD)/shop_marks.dat: $(GBA_ROM) tools/gba_shop.py tools/gba_miss.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_shop.py $(GBA_ROM) $@

# the battle's "MISS" (tools/gba_miss.py)
$(OBJ_DIR)/gfx-ult.o: $(GBA_BUILD)/battle_sprites1_ult.3bpp
$(GBA_BUILD)/battle_sprites1_ult.3bpp: $(GBA_ROM) src/gfx/battle_sprites1_jp.3bpp tools/gba_miss.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_miss.py $(GBA_ROM) src/gfx/battle_sprites1_jp.3bpp $@

# the hand without its shadow (tools/hand_sprite.py)
$(OBJ_DIR)/gfx-ult.o: $(GBA_BUILD)/battle_sprites2_ult.3bpp
$(GBA_BUILD)/battle_sprites2_ult.3bpp: src/gfx/battle_sprites2.3bpp tools/hand_sprite.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/hand_sprite.py src/gfx/battle_sprites2.3bpp $@

$(OBJ_DIR)/ex-ult.o: $(GBA_BUILD)/btl_gauge.inc
$(GBA_BUILD)/btl_gauge.inc: tools/battle_gauge.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/battle_gauge.py $@

$(GBA_BUILD)/small_font_en.2bpp: $(GBA_ROM) src/gfx/small_font_jp.2bpp tools/gba_small_font.py tools/ff5u_charmap.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_small_font.py $(GBA_ROM) src/gfx/small_font_jp.2bpp $@

$(GBA_BUILD)/menu_text_en.asm: $(GBA_ROM) src/text/menu_text_jp.json tools/gba_menu_text.py tools/ff5u_charmap.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_menu_text.py $(GBA_ROM) src/text/menu_text_jp.json $@
$(OBJ_DIR)/ex-ult.o: $(EX_SRC) $(INC_FILES) $(EX_GBA_DATA)
	@mkdir -p $(OBJ_DIR)
	$(ASM) $(ASMFLAGS) -l $(@:o=lst) src/ex/ex-main.asm -o $@

# english field dialogue: GBA script mapped onto the SNES dialogue ids
$(GBA_BUILD)/dlg_en.bin $(GBA_BUILD)/dlg_en_ptrs.bin &: $(GBA_ROM) src/text/dlg_jp.json \
		assets/dlg_map.txt tools/gba_dlg_import.py tools/gba_font.py tools/gba_text.py tools/ff5u_charmap.py \
		$(GBA_BUILD)/dlg_extra.txt
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_dlg_import.py $(GBA_ROM) src/text/dlg_jp.json assets/dlg_map.txt \
		$(GBA_BUILD)/dlg_en.bin $(GBA_BUILD)/dlg_en_ptrs.bin $(GBA_BUILD)/dlg_en_report.txt \
		$(GBA_BUILD)/dlg_extra.txt

$(GBA_BUILD)/dlg_font.bin $(GBA_BUILD)/dlg_width.bin &: $(GBA_ROM) tools/gba_font.py tools/ff5u_charmap.py
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_font.py $(GBA_ROM) $(GBA_BUILD)/dlg_font.bin $(GBA_BUILD)/dlg_width.bin

LZ_LIST = $(wildcard src/field/overlay_prop/overlay_prop_*.dat) \
$(wildcard src/field/sub_tilemap/*.dat) \
$(wildcard src/field/map_tileset/*.dat) \
$(wildcard src/field/map_tile_prop/*.dat) \
$(wildcard src/gfx/battle_bg_gfx/*.4bpp) \
src/gfx/the_end.4bpp \
src/cutscene/unknown_c34469.dat \
src/cutscene/unknown_c34e34.dat \
src/cutscene/unknown_c350d4.dat \
src/cutscene/unknown_c351ef.dat


CMP_LIST = src/cutscene/unknown_c30200.dat \
src/cutscene/unknown_c30200.dat \
src/cutscene/unknown_c302b3.dat \
src/cutscene/unknown_c30368.dat \
src/cutscene/unknown_c305f9.dat \
src/cutscene/unknown_c305fd.dat \
src/cutscene/unknown_c30663.dat \
src/cutscene/unknown_c3067c.dat \
src/cutscene/unknown_c306f5.dat \
src/cutscene/unknown_c309d2.dat \
src/cutscene/unknown_c30d89.dat \
src/cutscene/unknown_c30da3.dat \
src/cutscene/unknown_c30e1b.dat \
src/cutscene/unknown_c30e70.dat \
src/cutscene/unknown_c30f4a.dat \
src/cutscene/unknown_c30f70.dat \
src/cutscene/unknown_c31177.dat \
src/cutscene/unknown_c31243.dat \
src/cutscene/unknown_c31c65.dat \
src/cutscene/unknown_c31c69.dat \
src/cutscene/unknown_c31d25.dat \
src/cutscene/unknown_c31d48.dat \
src/cutscene/unknown_c31dfe.dat \
src/cutscene/unknown_c31e83.dat \
src/cutscene/unknown_c32d22.dat \
src/cutscene/unknown_c3331f.dat \
src/cutscene/unknown_c33342.dat \
src/cutscene/unknown_c333f6.dat \
src/cutscene/unknown_c3362b.dat \
src/cutscene/unknown_c3383c.dat \
src/cutscene/unknown_c33909.dat \
src/cutscene/unknown_c34452.dat \
src/cutscene/unknown_c34df8.dat \
src/cutscene/unknown_c35b1e.dat \
src/cutscene/unknown_c366d8.dat \
src/cutscene/unknown_c372e7.dat \
src/cutscene/unknown_c37445.dat \
src/cutscene/unknown_c3750d.dat \
src/cutscene/unknown_c3759a.dat \
src/cutscene/unknown_c3765c.dat \
src/cutscene/unknown_c377ae.dat \
src/cutscene/unknown_c37891.dat \
src/cutscene/unknown_c37a07.dat \
src/cutscene/unknown_c37a69.dat \
src/cutscene/unknown_c37b92.dat

LZ_FILES = $(addsuffix .lz, $(LZ_LIST))
CMP_FILES = $(addsuffix .cmp, $(CMP_LIST))

lz: $(LZ_FILES)
cmp: $(CMP_FILES)

# Advance's events 1940-2200, event conditions 704-815, NPC scripts 928-1151
# and the dialogue they add (P5.3), translated to the SNES's event language
EVENTS_NEW = $(foreach N,event_script_u event_cond_u npc_script_u init_npc_switch_u,$(GBA_BUILD)/$(N).dat) $(GBA_BUILD)/field_event_u.inc $(GBA_BUILD)/dlg_extra.txt
$(OBJ_DIR)/field-ult.o: $(EVENTS_NEW)
$(EVENTS_NEW) &: $(GBA_ROM) tools/gba_events.py assets/dlg_map.txt src/field/event_script.dat src/field/event_cond.dat src/field/npc_script.dat
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_events.py $(GBA_ROM) $(GBA_BUILD) $(GBA_BUILD)/events_report.txt

# Advance's new maps 512-546 (P5.2): layers, map properties, per-map
# triggers and chests for 547 maps, generated from the GBA ROM
MAPS_NEW = $(foreach N,map_prop_new entrance_trigger_u event_trigger_u npc_prop_u map_treasures_u treasure_prop_u sub_battle_grp_new sub_battle_rate_new rand_battle_grp_new,$(GBA_BUILD)/$(N).dat) $(GBA_BUILD)/field_trigger_u.inc
$(OBJ_DIR)/field-ult.o: $(MAPS_NEW)
$(MAPS_NEW) &: $(GBA_ROM) tools/gba_maps.py $(EVENTS_NEW) tools/gba_lz.py tools/ff5_compress.py $(filter src/field/sub_tilemap/%,$(LZ_FILES))
	@mkdir -p $(GBA_BUILD)
	$(PYTHON) -I tools/gba_maps.py $(GBA_ROM) $(GBA_BUILD)

# list of modules
MODULES = field btlgfx battle menu cutscene sound text gfx

# generate rules for making each module
define MAKE_MODULE
$1_SRC := $(wildcard src/$1/*) $(wildcard src/$1/*/*)
$$(OBJ_DIR)/$1-%.o: $$($1_SRC) $$(INC_FILES)
	@mkdir -p $$(OBJ_DIR)
	$$(ASM) $$(ASMFLAGS) -l $$(@:o=lst) src/$1/$1-main.asm -o $$@
endef

$(foreach M, $(MODULES), $(eval $(call MAKE_MODULE,$(M))))

# temporary compressed cutscene program file
LZ_DIR = temp_lz
CUTSCENE_LZ = $(LZ_DIR)/cutscene.lz
CUTSCENE_LZ_ASM = $(LZ_DIR)/cutscene_lz.asm

$(OBJ_DIR)/ff5-spc.o: src/sound/ff5-spc.asm $(INC_FILES)
	@mkdir -p $(OBJ_DIR)
	$(ASM) $(ASMFLAGS) -l $(@:o=lst) $< -o $@

$(SPC_PRG): cfg/ff5-spc.cfg $(OBJ_DIR)/ff5-spc.o
	$(LINK) $(LINKFLAGS) -o $@ -C $< $(OBJ_DIR)/ff5-spc.o

# list of all text files
TEXT_JSON_JP = $(wildcard src/text/*jp.json)
TEXT_JSON_EN = $(wildcard src/text/*en.json) \
src/text/dlg_jp.json \
src/text/monster_special_name_jp.json \
src/text/map_title_jp.json \
src/text/char_name_jp.json
TEXT_DAT_JP = $(TEXT_JSON_JP:json=dat)
TEXT_DAT_EN = $(TEXT_JSON_EN:json=dat)

text_jp: $(TEXT_DAT_JP)
text_en: $(TEXT_DAT_EN)
text: text_jp text_en

src/text/%.dat: src/text/%.json
	$(PYTHON) tools/encode_text.py $<

src/field/world_tilemap.dat: $(wildcard src/field/world_tilemap/world_tilemap_*.dat)
	$(PYTHON) tools/encode_world_tilemap.py

world_tilemap: src/field/world_tilemap.dat

battle_bg_tiles: $(addsuffix .bgt, $(wildcard src/gfx/battle_bg_tiles/*.scr))

%.bgt: %
	$(PYTHON) tools/encode_battle_bg_tiles.py $<

battle_bg_flip: $(addsuffix .bgf, $(wildcard src/gfx/battle_bg_flip/*.dat))

%.bgf: %
	$(PYTHON) tools/encode_battle_bg_flip.py $<

# rules for making ROM files
# run linker twice: 1st for the cutscene program, 2nd for the ROM itself
$(FF5_JP_PATH): cfg/ff5-jp.cfg spc text_jp cmp lz world_tilemap battle_bg_tiles battle_bg_flip $(OBJ_FILES_JP)
	@mkdir -p $(LZ_DIR) $(ROM_DIR)
	$(LINK) $(LINKFLAGS) -o "" -C $< $(OBJ_FILES_JP)
	$(PYTHON) tools/encode_cutscene.py $(CUTSCENE_LZ:lz=bin) $(CUTSCENE_LZ)
	@printf '.segment "cutscene_code_lz"\n.incbin "cutscene.lz"' > $(CUTSCENE_LZ_ASM)
	$(ASM) --bin-include-dir $(LZ_DIR) $(CUTSCENE_LZ_ASM) -o $(CUTSCENE_LZ).o
	$(LINK) $(LINKFLAGS) --dbgfile $(@:sfc=dbg) -m $(@:sfc=map) -o $@ -C $< $(OBJ_FILES_JP) $(CUTSCENE_LZ).o
	@$(RM) -r $(LZ_DIR)
	$(PYTHON) tools/fix_checksum.py $@

$(FF5_EN_PATH): cfg/ff5-en.cfg spc text_en cmp lz world_tilemap battle_bg_tiles battle_bg_flip $(OBJ_FILES_EN)
	@mkdir -p $(LZ_DIR) $(ROM_DIR)
	$(LINK) $(LINKFLAGS) -o "" -C $< $(OBJ_FILES_EN)
	$(PYTHON) tools/encode_cutscene.py $(CUTSCENE_LZ:lz=bin) $(CUTSCENE_LZ)
	@printf '.segment "cutscene_code_lz"\n.incbin "cutscene.lz"' > $(CUTSCENE_LZ_ASM)
	$(ASM) --bin-include-dir $(LZ_DIR) $(CUTSCENE_LZ_ASM) -o $(CUTSCENE_LZ).o
	$(LINK) $(LINKFLAGS) --dbgfile $(@:sfc=dbg) -m $(@:sfc=map) -o $@ -C $< $(OBJ_FILES_EN) $(CUTSCENE_LZ).o
	@$(RM) -r $(LZ_DIR)
	$(PYTHON) tools/fix_checksum.py $@

$(FF5_ULT_PATH): cfg/ff5-ult.cfg tools/gba_tables.py $(GBA_ROM) spc text_jp cmp lz world_tilemap battle_bg_tiles battle_bg_flip $(OBJ_FILES_ULT)
	@mkdir -p $(LZ_DIR) $(ROM_DIR)
	$(LINK) $(LINKFLAGS) -o "" -C $< $(OBJ_FILES_ULT)
	$(PYTHON) tools/encode_cutscene.py $(CUTSCENE_LZ:lz=bin) $(CUTSCENE_LZ)
	@printf '.segment "cutscene_code_lz"\n.incbin "cutscene.lz"' > $(CUTSCENE_LZ_ASM)
	$(ASM) --bin-include-dir $(LZ_DIR) $(CUTSCENE_LZ_ASM) -o $(CUTSCENE_LZ).o
	$(LINK) $(LINKFLAGS) --dbgfile $(@:sfc=dbg) -m $(@:sfc=map) -o $@ -C $< $(OBJ_FILES_ULT) $(CUTSCENE_LZ).o
	@$(RM) -r $(LZ_DIR)
	$(PYTHON) -I tools/gba_tables.py apply $@ $(@:sfc=map) $(GBA_ROM) $(GBA_BUILD)/tables_report.txt
	$(PYTHON) tools/fix_checksum.py $@
