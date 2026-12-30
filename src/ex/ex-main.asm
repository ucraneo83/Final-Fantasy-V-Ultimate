; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/ex-main.asm                                                    |
; |                                                                         |
; | description: FF5 Ultimate extension code and data (banks e0-ff)         |
; +-------------------------------------------------------------------------+

.p816

.include "macros.inc"
.include "hardware.inc"
.include "const.inc"

.export DlgNextLine_ext, DlgRenderNextLine_ext, DlgAdvance_ext
.export DlgFlush_ext, DlgNmiUndo_ext
.export ItemDescShopEnPtrs
.export ItemDescEnPtrs, JobDescEnPtrs, AbilityDescEnPtrs, BtlGetName_ext
.export BattleMsgEnPtrs, BattleDlgEnPtrs, MapTitleEn_ext, ProphecyEn
.export DlgFontGfx, DlgFontWidth
.export PlayMovie_ext
.export BestKill_ext, BestInit_ext, BestHide_ext, BestCatch_ext, BestEnd_ext
.import _d0ef78
.export OldPreviewName_ext, OldConfirmNames_ext, SaveSram_ext, LoadSram_ext, InitEventFlags_ext, GetJobData_ext, SetJobData_ext
.export AbilityDescSlot_ext, JobList_ext, CharGfxJob_ext, MenuTileCopy_ext, JobIconTileU, JobIconPosU
.export JobStatTbl, JobEquipTbl, JobCmdTbl, JobPassiveAbilityTbl, JobName26, CondemnName9
.export BtlLabelTiles, KeyItemNameU
.export UltJobAbilityPtrs, UltJobAbilityCount
.export CmdPropU, CmdDelayU, CmdDisableU, CmdStatBonusU, CmdMapU, SpecialPropU, DarkArtsMonsters
.export CannonIndex, CannonShots, CmdMenuU, FinisherRows, OathMonsters, DungeonRateU
.export PredictOutcome, PredictRate, PredictHPPower, PredictHPStatus, PredictPower
.export PredictMsg, CondemnTimer, CondemnAnim
.export VwfDrawText_ext, VwfInit_ext, VwfNmi_ext
.export VwfFont, VwfLongTbl, VwfLongCount
.export MenuTextEnPtrs, DlgInsertItem_ext, DlgInsertSpell_ext
.export DlgLoadGlyph_ext, DlgGetPtr_ext, DlgReadByte_ext, DlgReadByte1_ext

; ---------------------------------------------------------------------------

; english dialogue page: 4 lines of DLG_LINE bytes in wDlgBuf ($1b00),
; wDlgDakutenBuf at $1c00 (unused by english text, kept zero)
DLG_LINE = $3c
DLG_WIDTH = DLG_LINE * 4

; code of the letter being drawn (dakuten:code), set by the field renderer
wDlgCode := $1cf0

; set when the partly drawn 16-pixel block was queued (DlgFlush_ext)
wDlgFlush := $1cf4

; bank of the current dialogue (the japanese buffer area $19d3-$1a52 is free
; in the english build; RPGe used the same byte)
wDlgBank := $19d5

; field ram
FIELD_GLYPH_BUF := $1973        ; 4 columns x 12 rows, 1bpp

.segment "ex_code"

; ---------------------------------------------------------------------------

; [ next line start (dialogue loader) ]

; a16 in: buffer offset; out: offset of the next line (DLG_WIDTH at the end)

.a16
.i16
.proc DlgNextLine_ext
        cmp     #DLG_LINE
        bcs     :+
        lda     #DLG_LINE
        rtl
:       cmp     #DLG_LINE * 2
        bcs     :+
        lda     #DLG_LINE * 2
        rtl
:       cmp     #DLG_LINE * 3
        bcs     :+
        lda     #DLG_LINE * 3
        rtl
:       lda     #DLG_WIDTH
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ next line (dialogue renderer) ]

; a8 in: buffer offset (low byte); out: $ab = next line start; z set at the
; end of the page, else a = line number * 2 (index of the line's vram address)

.a8
.i16
.proc DlgRenderNextLine_ext
        xba                             ; b = 0: the caller uses tax (16-bit)
        lda     #0
        xba
        ldx     #0
:       inx2                            ; x = (line + 1) * 2
        sec
        sbc     #DLG_LINE
        bcs     :-
        lda     f:NextLineTbl - 2,x
        sta     $ab
        stz     $ac
        cmp     #DLG_WIDTH
        beq     :+                      ; z set: page done
        txa                             ; z clear: a = (line + 1) * 2
:       rtl

NextLineTbl:
        .byte   DLG_LINE, 0, DLG_LINE * 2, 0, DLG_LINE * 3, 0, DLG_WIDTH, 0
.endproc

; ---------------------------------------------------------------------------

; [ advance the pen after a letter ]

; a8 in: pen position in the current 16-pixel block ($a8); out: a = $a8 =
; position + width of the letter in wDlgCode

.a8
.i16
.proc DlgAdvance_ext
        phx
        ldx     wDlgCode
        cpx     #$0100
        bcc     :+
        clc                             ; kanji (not used in english): 13
        adc     #13
        bra     @done
:       cpx     #$20
        bcc     @done                   ; control code: no width
        clc
        adc     f:DlgFontWidth - $20,x
@done:  sta     $a8
        plx
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ show the partly drawn block before a pause ]

; the field nmi sends one finished 16-pixel block per frame ($a7) and moves
; the vram pointer ($a9) on; letters in an unfinished block would stay hidden
; during a pause (the japanese script put a space before every pause). this
; queues the unfinished block once; DlgNmiUndo_ext then moves the pointer
; back, so the block is sent again when it is finished. a, x, y kept.

.proc DlgFlush_ext
        php
        shorta
        pha
        lda     $a8
        beq     :+                      ; nothing drawn in this block
        inc     $a7
        lda     #1
        sta     wDlgFlush
:       pla
        plp
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ nmi: undo the vram pointer move after sending an unfinished block ]

.proc DlgNmiUndo_ext
        php
        shorta
        jsr     ShadowNmi               ; the letters' shadow (face_u.asm)
        lda     wDlgFlush
        beq     :+
        stz     wDlgFlush
        longa
        lda     $a9
        sec
        sbc     #$0040
        sta     $a9
:       plp
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ load a letter's graphics into the field glyph buffer ]

; a16 in: letter code ($20-$ff); out: a8 with b = 0, glyph in $1973-$198a,
; $198b-$19a2 cleared (same as the japanese kana path; the renderer's wait
; code relies on b = 0)

.a16
.i16
.proc DlgLoadGlyph_ext
        sec
        sbc     #$20
        asl3
        sta     $0d
        asl
        clc
        adc     $0d
        tax
        lda     #0                      ; leave b = 0, as the japanese code does
        shorta
        ldy     #0
:       lda     f:DlgFontGfx,x
        sta     FIELD_GLYPH_BUF,y
        lda     #0
        sta     FIELD_GLYPH_BUF + 24,y
        inx
        iny
        cpy     #24
        bne     :-
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ get pointer to dialogue ]

; a16 in: dialogue index; out: $b1 = offset in its bank, wDlgBank = bank

.a16
.i16
.proc DlgGetPtr_ext
        sta     $b1
        asl
        clc
        adc     $b1
        tax
        lda     f:DlgEnPtrs,x
        sta     $b1
        shorta
        lda     f:DlgEnPtrs+2,x
        sta     wDlgBank
        longa
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ read a dialogue byte ]

; x in: offset in the dialogue's bank; a8 out: the byte (DlgReadByte1: x + 1)

.a8
.i16
.proc DlgReadByte1_ext
        inx
        jsl     DlgReadByte_ext
        dex
        rtl
.endproc

.proc DlgReadByte_ext
        phb
        lda     wDlgBank
        pha
        plb
        lda     a:$0000,x
        plb
        cmp     #0                      ; flags from the byte (callers test them)
        rtl
.endproc

; ---------------------------------------------------------------------------

; english field dialogue (GBA script, tools/gba_dlg_import.py, made at build)
DlgEnPtrs:
        .incbin "dlg_en_ptrs.bin"

; [ map title: the GBA title into the dialogue page ]

; a8 in: title index (map property byte 2; GBA list 5811 + index)
; out: a8 = first pixel (the title centred in the 192-pixel area, as the
; japanese 96 - 6 x characters), page at DLG_BUF ending with $00

MAP_TITLE_AREA  = 192
MAP_TITLE_PAD   = 40                    ; characters (blanks after the title)

.a8
.i16
.proc MapTitleEn_ext
        php
        longai
        and     #$00ff                  ; title index (map property)
        asl
        tax
        lda     f:MapTitleEnPtrs,x
        tax
        ldy     #0
        stz     $0d                     ; width
        shorta
@copy:  lda     f:MapTitleEnPtrs & $ff0000,x
        beq     @end
        sta     DLG_BUF,y
        lda     #0
        sta     DLG_DAKUTEN,y
        phx
        lda     DLG_BUF,y
        longa
        and     #$00ff
        tax
        lda     f:DlgFontWidth - $20,x
        and     #$00ff
        clc
        adc     $0d
        sta     $0d
        shorta
        plx
        inx
        iny
        cpy     #DLG_LINE - 1
        bne     @copy
; blanks after the title (not counted in its width): the title window's
; tile columns past the text are drawn from them, not from an old page
@end:   cpy     #MAP_TITLE_PAD
        bcs     :+
        lda     #$ff
        sta     DLG_BUF,y
        lda     #0
        sta     DLG_DAKUTEN,y
        iny
        bra     @end
:       lda     #0
        sta     DLG_BUF,y
        longa
        lda     $0d
        lsr
        sta     $0d
        lda     #MAP_TITLE_AREA / 2
        sec
        sbc     $0d
        bcs     :+
        lda     #0
:       plp
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ battle: full name into the name buffer ]

; a8: index (as the japanese handler reads it), x: kind (BTLNAME_*)
; out: the name at BTL_NAME_BUF ($7e1b00, the field's dialogue page, idle in
; battle), ending with $00; a = 0 (16 bits), x = 0 (the draw loop's index)

BTL_NAME_BUF := $7e1b00

BTLNAME_ITEM    = 0                     ; item
BTLNAME_ATTACK  = 1                     ; < $57 spell, else attack - $57
BTLNAME_JOB     = 2
BTLNAME_CMD     = 3                     ; < $80 command, else passive - $80
BTLNAME_SPECIAL = 4                     ; animals, conjure, combine, terrain
BTLNAME_MSPEC   = 5                     ; monster special attack
BTLNAME_MONSTER = 6

.a8
.i16
.proc BtlGetName_ext
        phb
        php
        longai
        and     #$00ff
        sta     f:BTL_NAME_BUF + $40    ; index
        txa
        asl
        tax
        jmp     (.loword(@kinds),x)
@kinds: .addr   @item, @attack, @job, @cmd, @special, @mspec, @monster
@item:  lda     #.loword(ItemNameEnPtrs)
        bra     @get
@attack:
        lda     f:BTL_NAME_BUF + $40
        cmp     #$57
        bcs     :+
        lda     #.loword(MagicNameEnPtrs)
        bra     @get
:       sec
        sbc     #$57
        sta     f:BTL_NAME_BUF + $40
        lda     #.loword(AttackNameEnPtrs)
        bra     @get
@job:   lda     #.loword(JobNameEnPtrs)
        bra     @get
@cmd:   lda     f:BTL_NAME_BUF + $40
        cmp     #$80
        bcs     :+
        lda     #.loword(BattleCmdNameEnPtrs)
        bra     @get
:       sec
        sbc     #$80
        sta     f:BTL_NAME_BUF + $40
        lda     #.loword(PassiveNameEnPtrs)
        bra     @get
@special:
        lda     #.loword(SpecialNameEnPtrs)
        bra     @get
@mspec: lda     #.loword(MonsterSpecialNameEnPtrs)
        bra     @get
@monster:
        lda     #.loword(MonsterNameEnPtrs)
@get:   sta     f:BTL_NAME_BUF + $42    ; pointer table (bank of the names)
        lda     f:BTL_NAME_BUF + $40
        asl
        clc
        adc     f:BTL_NAME_BUF + $42
        tax
        lda     f:ItemNameEnPtrs & $ff0000,x
        tax                             ; the name
        pea     $7e7e
        plb
        plb
        ldy     #0
        shorta
@copy:  lda     f:ItemNameEnPtrs & $ff0000,x
        sta     a:BTL_NAME_BUF & $ffff,y
        beq     @done
        inx
        iny
        cpy     #$003f
        bne     @copy
        lda     #0
        sta     a:BTL_NAME_BUF & $ffff,y
@done:  longa
        lda     #0                      ; b = 0 too: the letter routine's tax
        plp                             ; uses all 16 bits
        plb
        ldx     #0
        rtl
.endproc

; ---------------------------------------------------------------------------

; [ insert an item / spell name into the dialogue page ]

; y in: page offset ($ab); out: y past the name. item id $16a2, spell $16a3.

DLG_BUF := $1b00
DLG_DAKUTEN := $1c00

.a8
.i16
.proc DlgInsertItem_ext
        lda     $16a2
        longa
        and     #$00ff
        asl
        tax
        lda     f:ItemNameEnPtrs,x
        bra     DlgInsertName
.endproc

.proc DlgInsertSpell_ext
        lda     $16a3
        longa
        and     #$00ff
        asl
        tax
        lda     f:MagicNameEnPtrs,x
        ; fallthrough
.endproc

.proc DlgInsertName
        .a16
        tax
        lda     #0                      ; b = 0 for the caller
        shorta
:       lda     f:ItemNameEnPtrs & $ff0000,x  ; names are in this bank
        beq     :+
        sta     DLG_BUF,y
        lda     #0
        sta     DLG_DAKUTEN,y
        iny
        inx
        bra     :-
:       rtl
.endproc

; ---------------------------------------------------------------------------


; ---------------------------------------------------------------------------

; proportional menu text
.include "vwf_menu.asm"
.include "face_u.asm"

; PSX movies through MSU-1 (opening before the title, ending before The End)
.include "movie.asm"

; Advance's bestiary (P6)
.include "bestiary.asm"

; [ name screen: Default (jml from the menu bank, a8): Bartz's name as
;   Advance's ($0990, CharName's first), then drawn as after a letter ]
.export NameDefault_ext
.import CharName, NameRedrawU
.import InitNPCSwitch                   ; field-main.asm
.a8
NameDefault_ext:
        ldx     #0
:       lda     f:CharName,x
        sta     f:$7e0990,x
        inx
        cpx     #6
        bne     :-
        longa
        lda     #5                      ; the name cursor after the last
        sta     f:$7e2b92               ; letter (as typing it)
        shorta
        jml     NameRedrawU

; [ field: a battle (ExecBattle_ext), the field's $7f:0000-$54ff kept ]
; The battle's proportional windows (btlgfx/vwf_battle.asm) use $7f:0000-$54ff,
; where the field keeps its map layouts; after an event battle the field
; (ReloadSubMap) does not load them again, so the map came back garbled.
; Kept in SRAM banks $32-$34 ($6000-$7fff each) while the battle runs.
.export BattleWrap_ext
.import ExecBattle_ext
BattleWrap_ext:
        php
        phb
        longai
        pha
        phx
        phy
        ldx     #$0000
        ldy     #$6000
        lda     #$1fff
        mvn     #$7f, #$32
        ldx     #$2000
        ldy     #$6000
        lda     #$1fff
        mvn     #$7f, #$33
        ldx     #$4000
        ldy     #$6000
        lda     #$14ff
        mvn     #$7f, #$34
        ply
        plx
        pla
        plb
        plp
        jsl     ExecBattle_ext
        php
        phb
        longai
        pha
        phx
        phy
        ldx     #$6000
        ldy     #$0000
        lda     #$1fff
        mvn     #$32, #$7f
        ldx     #$6000
        ldy     #$2000
        lda     #$1fff
        mvn     #$33, #$7f
        ldx     #$6000
        ldy     #$4000
        lda     #$14ff
        mvn     #$34, #$7f
        ply
        plx
        pla
        plb
        plp
        rtl
.a8
.i16

; achievements (P6): the old Steam list (tools/gen_achievements.py)
.include "achieve_u.inc"
.include "achieve.asm"

; the cleared game's save after "The End" (P6)
.include "clear_save.asm"

; the music player (P6): Advance's titles (tools/gba_music.py)
.include "music_u.inc"
.include "music.asm"
.include "extra.asm"                    ; the load screen's Extra
.include "menu_u.asm"                   ; menu screens as Advance (R4)
.include "grad_u.asm"                   ; the other windows' gradient
.include "title_u.asm"                  ; the title screen's menu

; Advance's own opening, before the title at power-on
.pushseg
.include "intro_u.asm"
.popseg
.pushseg
.include "temple_u.asm"                 ; the temple settles on the sea floor
.popseg
.include "shop_u.asm"                   ; the shop's dance and marks

; Config as Advance's (P6, the GBA menu look; tools/gba_config_u.py)
.include "config_u.inc"
.include "config_u.asm"

; ---------------------------------------------------------------------------


; ---------------------------------------------------------------------------


; ---------------------------------------------------------------------------

; english dialogue font (GBA dialogue font, made at build by tools/gba_font.py
; from the user's FF5 Advance ROM): codes $20-$ff, 24 bytes each
DlgFontGfx:
        .incbin "dlg_font.bin"

; advance width of each code ($20-$ff)
DlgFontWidth:
        .incbin "dlg_width.bin"

; ---------------------------------------------------------------------------


; ===========================================================================
; Ultimate save block (P3a): 192 bytes of work ram the game never uses,
; saved right after each $600-byte save slot (the slots are $700 apart in
; sram, so $600-$6FF of each slot was free). Layout: docs/save.md.
ULT_SAVE        = $7eff40
ULT_SAVE_SIZE   = $c0

; extended save block (P6, as FF3 Ultimate's ex/save_ex.asm): sram is 16 KB;
; its second 8 KB page ($31:6000-$7fff) holds a 1 KB live block the game
; uses directly (long addressing) and a 1 KB copy for each save slot
; ($31:6400 + slot * $400), copied on load and save. A slot saved by an
; older build has no magic word: its block starts empty.
SAVE_EX_LIVE    = $316000
SAVE_EX_COPY    = $316400
SAVE_EX_SIZE    = $0400
SAVE_EX_MAGIC   = SAVE_EX_LIVE          ; word
SAVE_EX_MAGIC_VALUE = $3555             ; "U5"
SAVE_EX_ACH     = SAVE_EX_LIVE + $10    ; achievements: 12 bytes (planned)
SAVE_EX_KILLS   = SAVE_EX_LIVE + $40    ; bestiary: u16 kills per entry (323)

.include "bestiary_u.inc"               ; BestMonEntry (tools/gba_bestiary.py)

; [ clear the live block and mark it ]
.a16
.i16
SaveExClear:
        php
        longai
        lda     #0
        ldx     #SAVE_EX_SIZE - 2
:       sta     f:SAVE_EX_LIVE,x
        dex2
        bpl     :-
        lda     #SAVE_EX_MAGIC_VALUE
        sta     f:SAVE_EX_MAGIC
        plp
        rts

; [ a = slot pointer in bank $30 ($6000 + slot * $700): x = its copy ]
.a16
.i16
SaveExCopyAddr:
        ldx     #.loword(SAVE_EX_COPY) + 3 * SAVE_EX_SIZE
        cmp     #$7500
        bcs     :+
        ldx     #.loword(SAVE_EX_COPY) + 2 * SAVE_EX_SIZE
        cmp     #$6e00
        bcs     :+
        ldx     #.loword(SAVE_EX_COPY) + SAVE_EX_SIZE
        cmp     #$6700
        bcs     :+
        ldx     #.loword(SAVE_EX_COPY)
:       rts

; The bestiary counts as Advance (0x080E308C): not as each monster dies but
; when the battle ends, by the monster in each slot. Counted: the slots killed
; or hidden with no HP left; not those that fled, were caught or erased; some
; battles have rules of their own (BestRules). Nothing if the party fell.
BEST_DEAD       = SAVE_EX_LIVE + $35c   ; bit 7-n: slot n was killed (Advance
                                        ; +$1D5F4); these are not saved data
BEST_CAUGHT     = SAVE_EX_LIVE + $35d   ; ... caught (+$1D5F6)
BEST_HID        = SAVE_EX_LIVE + $35e   ; ... hidden, no HP (+$1D5F7, +$1D5F8)
BEST_MASK       = SAVE_EX_LIVE + $35f   ; the slots that count
BEST_FLED       = ACH_T                 ; ... fled (+$1D5F5; the achievements'
                                        ; work variable, not used in battle)
BB_OVER         = $7e7bde
BB_ID           = $7e4020               ; BattleMonsterID
BB_HP           = $7e2206               ; monster slot 0's HP
BB_ESCAPED      = $7e7cae               ; MonsterEscaped
BB_INACTIVE     = $7e7c0a               ; InactiveMonsters
BB_SANDWORM     = $7e7c4c               ; SandwormBattle
BB_ENCOUNTER    = $7e04f0               ; EncounterIndex

; [ battle start: no slot yet ] (MonsterInit_ext)
BestInit_ext:
        php
        shorta
        lda     #0
        sta     f:BEST_DEAD
        sta     f:BEST_CAUGHT
        sta     f:BEST_HID
        plp
        rtl

; [ a monster died (a16 = its id, x = slot * 2) ]
; called from KillCharacter (battle-main.asm); keeps x and y
.a16
.i16
BestKill_ext:
        php
        longai
        jsr     AchKill                 ; achievements (achieve.asm)
        phx
        txa
        lsr
        tax
        jsr     BestSlotHP
        bne     @done                   ; erased: it kept its HP
        shorta
        lda     f:BestSlotBit,x
        ora     f:BEST_DEAD
        sta     f:BEST_DEAD
        longa
@done:  plx
        plp
        rtl

; [ z set if monster slot x has no HP left (a16; keeps x) ]
.a16
BestSlotHP:
        phx
        txa
        xba
        lsr                             ; slot * $80
        tax
        lda     f:BB_HP,x
        plx
        cmp     #0
        rts

; [ monster slot x is hidden (Attack60, Attack62): not revivable, and slain if
;   it had no HP left; keeps x ]
.a8
BestHide_ext:
        lda     f:BestSlotBit,x
        ora     f:BB_INACTIVE
        sta     f:BB_INACTIVE
        php
        longa
        jsr     BestSlotHP
        shorta
        bne     :+
        lda     f:BestSlotBit,x
        ora     f:BEST_HID
        sta     f:BEST_HID
:       tdc                             ; (the battle's code wants b = 0)
        plp
        rtl

; [ the monster of slot $0e is caught (CatchNew_ext) ]
BestCatch_ext:
        ldx     $0e
        lda     f:BestSlotBit,x
        ora     f:BEST_CAUGHT
        sta     f:BEST_CAUGHT
        rtl

; [ the battle ends (EndBattle, in place of its jsl _d0ef78) ]
BestEnd_ext:
        php
        longi
        shorta
        ldx     #0                      ; the slots that fled
        lda     #0
@fled:  xba
        lda     f:BB_ESCAPED,x
        beq     :+
        xba
        ora     f:BestSlotBit,x
        xba
:       xba
        inx
        cpx     #8
        bne     @fled
        sta     f:BEST_FLED
        lda     f:BB_OVER
        and     #$60
        beq     @won
        cmp     #$20
        bne     @done                   ; the party fell
        lda     #0                      ; the battle's own end (its time ran
        sta     f:BEST_MASK             ; out, its script): only some count
        ldy     #1
        bra     @rules
@won:   lda     f:BB_SANDWORM           ; Sandworm: once, whatever its holes
        beq     :+
        longa
        lda     f:BB_ID + 2 * 3
        jsr     BestCount
        bra     @done
.a8
:       lda     f:BEST_CAUGHT
        ora     f:BEST_FLED
        eor     #$ff
        xba
        lda     f:BEST_DEAD
        ora     f:BEST_HID
        sta     f:BEST_MASK
        xba
        and     f:BEST_MASK
        sta     f:BEST_MASK
        ldy     #0
@rules: jsr     BestRule
        longa
        ldx     #0
@slot:  phx
        txa
        lsr
        tax
        shorta
        lda     f:BestSlotBit,x
        and     f:BEST_MASK
        longa
        beq     @next                   ; (z from the and)
        plx
        phx
        lda     f:BB_ID,x
        jsr     BestCount
@next:  plx
        inx2
        cpx     #16
        bne     @slot
@done:  plp
        jml     _d0ef78

; [ the battle's own rule, if it has one; y = 0 won or left, 1 its own end ]
.a8
BestRule:
        ldx     #0
@find:  longa
        lda     f:BestRules,x
        cmp     #$ffff
        beq     @none
        cmp     f:BB_ENCOUNTER
        shorta
        bne     @next
        tya
        cmp     f:BestRules+2,x
        beq     @found
@next:  inx6
        bra     @find
@none:  shorta
        rts
@found: lda     f:BestRules+3,x         ; those that fled or were killed too
        beq     @some
        bmi     @dead
        lsr
        bcc     @only
        lda     f:BEST_FLED
        bra     @add
@dead:  lda     f:BEST_DEAD
        bra     @add
@only:  lda     f:BestRules+4,x         ; one of these: these alone
        and     f:BEST_MASK
        beq     @ret
        lda     f:BestRules+5,x
        sta     f:BEST_MASK
        rts
@some:  lda     f:BestRules+4,x         ; if one of these counts (0: always)
        beq     :+
        and     f:BEST_MASK
        beq     @ret
:       lda     f:BestRules+5,x         ; these do
@add:   ora     f:BEST_MASK
        sta     f:BEST_MASK
@ret:   rts

; how: 0 some -> add, 1 the fled too, 2 some -> only add, $80 the killed
.macro best_rule bat, own, how, some, add
        .word   bat
        .byte   own, how, some, add
.endmacro

BestRules:
        best_rule 474, 0, 1, 0, 0       ; bosses that end the battle by leaving
        best_rule 457, 0, 1, 0, 0
        best_rule 464, 0, 1, 0, 0
        best_rule 511, 0, 1, 0, 0
        best_rule 452, 0, 2, $f8, $80   ; five slots of one entry: once
        best_rule 495, 0, 0, $5e, $80   ; Neo Exdeath: his parts die, he counts
        best_rule 599, 0, 0, $ff, $10
        best_rule 481, 1, $80, 0, 0
        best_rule 501, 1, $80, 0, 0
        best_rule 405, 1, 0, 0, $80
        .word   $ffff

BestSlotBit:
        .byte   $80,$40,$20,$10,$08,$04,$02,$01

; [ monster a16: +1 on its entry (or two entries), at most 9999; keeps y ]
.a16
BestCount:
        cmp     #512
        bcs     @ret                    ; ($ffff: an empty slot)
        pha
        asl
        tax
        lda     f:BestMonEntry,x
        jsr     @add
        ldx     #0
@again: lda     f:BestMonAgain,x
        bmi     @done
        cmp     1,s
        bne     :+
        lda     f:BestMonAgain+2,x
        phx
        jsr     @add
        plx
:       inx4
        bra     @again
@done:  pla
@ret:   rts

@add:   beq     @no                     ; (z from the caller's lda)
        dec
        asl
        tax
        lda     f:SAVE_EX_KILLS,x
        cmp     #9999
        bcs     @no
        inc
        sta     f:SAVE_EX_KILLS,x
@no:    rts

; [ new game: init event flags (_c0048ed) and clear the Ultimate block ]
.a8
.i16
InitEventFlags_ext:
        ldy     $06
        tya
:       sta     $09f4,y                 ; Advance's chests 256-336 and its
        iny                             ; flags $02xx ($09f4-$0a13, unused
        cpy     #$0060                  ; by the snes), then the event flags
        bne     :-
        ldx     #ULT_SAVE_SIZE-1
:       sta     f:ULT_SAVE,x
        dex
        bpl     :-
        jsr     SaveExClear             ; bestiary, achievements: empty
        rtl

; [ save sram: Y = slot pointer in bank $30 (menu _c2bef7) ]
; leaves the registers as the original copy did
.a16
SaveSram_ext:
        ldx     #$0500
        lda     #$05ff
        phb
        phy
        mvn     #$00,#$30               ; $0500-$0AFF -> slot
        ldx     #.loword(ULT_SAVE)
        lda     #ULT_SAVE_SIZE-1
        mvn     #^ULT_SAVE,#$30         ; block -> slot + $600
        lda     1,s                     ; slot pointer
        jsr     SaveExCopyAddr
        txy
        ldx     #.loword(SAVE_EX_LIVE)
        lda     #SAVE_EX_SIZE - 1
        mvn     #^SAVE_EX_LIVE,#^SAVE_EX_LIVE ; live block -> the slot's copy
        ldx     #$0b00
        lda     #$ffff
        ply
        plb
        rtl

; [ load sram: A = slot pointer in bank $30 (menu _c2bf2e) ]
LoadSram_ext:
        pha                             ; slot pointer
        tax
        ldy     #$0500
        lda     #$05ff
        phb
        mvn     #$30,#$00               ; slot -> $0500-$0AFF
        ldy     #.loword(ULT_SAVE)
        lda     #ULT_SAVE_SIZE-1
        mvn     #$30,#^ULT_SAVE         ; slot + $600 -> block
        plb
        pla
        phb
        jsr     SaveExCopyAddr
        ldy     #.loword(SAVE_EX_LIVE)
        lda     #SAVE_EX_SIZE - 1
        mvn     #^SAVE_EX_LIVE,#^SAVE_EX_LIVE ; the slot's copy -> live block
        plb
        lda     f:SAVE_EX_MAGIC
        cmp     #SAVE_EX_MAGIC_VALUE
        beq     :+
        jsr     SaveExClear             ; saved by an older build: empty
:       jsr     OldSave
        jsr     FixedNames
        ldy     #$0b00
        lda     #$ffff
        rtl

; [ the four names the player never chooses (Lenna, Galuf, Faris, Krile):
;   Advance's, for every character who has joined (name not empty). A save
;   made before the join event was fixed holds the SNES's kana there ]
.a16
.i16
FixedNames:
        php
        phx
        phy
        shorta
        ldx     #6
@n:     lda     f:$7e0990,x
        cmp     #$ff
        beq     @skip
        ldy     #6
:       lda     f:CharName,x
        sta     f:$7e0990,x
        inx
        dey
        bne     :-
        bra     @next
@skip:  longa
        txa
        clc
        adc     #6
        tax
        shorta
@next:  cpx     #30
        bne     @n
        ply
        plx
        plp
        rts

; [ a save of the SNES game: no Ultimate block (all $ff), old names ]
; its block is cleared (as New Game) and the names ($0990, 4 x 6) get the
; FF5U codes of the 2005 English patch's letters ($0990, 5 x 6)
.a16
OldSave:
        php
        ldx     #ULT_SAVE_SIZE - 2
:       lda     f:ULT_SAVE,x
        cmp     #$ffff
        bne     @done
        dex2
        bpl     :-
        lda     #0
        ldx     #ULT_SAVE_SIZE - 2
:       sta     f:ULT_SAVE,x
        dex2
        bpl     :-
        shorta
        ldx     #29                     ; 5 names (Krile's last)
@name:  lda     $0990,x
        phx
        longa
        and     #$00ff
        tax
        shorta
        lda     f:OldNameU,x
        plx
        cmp     #0
        beq     :+
        sta     $0990,x
:       dex
        bpl     @name
        ldx     #NPC_SWITCH_NEW - 1     ; advance's npc switches (936-1023):
:       lda     f:InitNPCSwitch+117,x   ; never set by the snes, they start
        sta     $0a54+117,x             ; as a new game's (Omega Mk.II, the
        dex                             ; Cloister's old man, the shards...)
        bpl     :-
        longa
        jsr     RenameOld5
@done:  plp
        rts
.a8
NPC_SWITCH_NEW = 128 - 117

; [ is the Ultimate block of the slot at x (bank $30) all $ff? carry set ]
; (a save of the SNES game); keeps x and y
.a16
.i16
OldBlockCheck:
        phx
        phy
        ldy     #ULT_SAVE_SIZE / 2
:       lda     f:$300000,x
        cmp     #$ffff
        bne     @no
        inx2
        dey
        bne     :-
        ply
        plx
        sec
        rts
@no:    ply
        plx
        clc
        rts

; [ load screen list: a slot's first name (direct page $f0-$f5, menu _f4ef) ]
; x = the slot's address in bank $30; names of an SNES save are converted
; from the 2005 English patch's letters (OldSave does the same on loading)
OldPreviewName_ext:
        php
        longai
        phx
        txa
        clc
        adc     #$0600
        tax
        jsr     OldBlockCheck
        bcc     @out
        ldx     #5
@n:     longa
        lda     $f0,x
        and     #$00ff
        phx
        tax
        shorta
        lda     f:OldNameU,x
        plx
        cmp     #0
        beq     :+
        sta     $f0,x
:       dex
        bpl     @n
@out:   longa
        ldx     #$01f0                  ; the name shown (menu dp $f0)
        jsr     RenameOld
        plx
        jsr     ClearStar               ; cleared game: a star (clear_save.asm)
        plp
        rtl

; [ "start with this data?": the five names just copied to $0990 ]
; x = the slot's block (what the copy left in x: slot + $600)
OldConfirmNames_ext:
        php
        longai
        phx
        phy
        jsr     OldBlockCheck
        bcc     @out
        ldx     #29
@n:     longa
        lda     f:$7e0990,x
        and     #$00ff
        phx
        tax
        shorta
        lda     f:OldNameU,x
        plx
        cmp     #0
        beq     :+
        sta     f:$7e0990,x
:       dex
        bpl     @n
@out:   longa
        jsr     RenameOld5
        jsr     FixedNames
        ply
        plx
        plp
        rtl

; [ the five names at $0990: RenameOld ]
.a16
RenameOld5:
        ldx     #$0990
:       jsr     RenameOld
        txa
        clc
        adc     #6
        tax
        cpx     #$0990 + 5 * 6
        bne     :-
        rts

; [ the 2005 English patch's default names, Butz and Cara, become Advance's
;   Bartz and Krile (any save: they are only those defaults letter for
;   letter); x = a name (6 bytes, bank $7e), kept ]
.a16
RenameOld:
        lda     f:$7e0004,x
        cmp     #$ffff                  ; four letters
        bne     @done
        lda     f:$7e0000,x
        cmp     #$6bd4                  ; "Bu"
        bne     @cara
        lda     f:$7e0002,x
        cmp     #$7f61                  ; "tz"
        bne     @done
        lda     #$62d4                  ; "Ba"
        sta     f:$7e0000,x
        lda     #$6166                  ; "rt"
        sta     f:$7e0002,x
        lda     #$ff7f                  ; "z"
        sta     f:$7e0004,x
        rts
@cara:  cmp     #$62de                  ; "Ca"
        bne     @done
        lda     f:$7e0002,x
        cmp     #$6266                  ; "ra"
        bne     @done
        lda     #$667a                  ; "Kr"
        sta     f:$7e0000,x
        lda     #$6867                  ; "il"
        sta     f:$7e0002,x
        lda     #$ff60                  ; "e"
        sta     f:$7e0004,x
@done:  rts

; ===========================================================================
; job level / abp per character and job (P3a). Jobs 0-21: $0843 + character
; * $2C + job * 2 (SNES). Jobs 22-25: the Ultimate save block + 2, character
; * 8 + (job - 22) * 2. Menu direct page ($0100): $7E character, $D8 job,
; $DA level, $DC abp, $DE abp to the next level.
ULT_JOBDATA     = ULT_SAVE + 2

; [ A = job: X = address of its level/abp word in bank $7E ]
.a16
JobDataAddr:
        and     #$00ff
        cmp     #22
        bcs     @new
        asl
        pha
        lda     $7e
        and     #$00ff
        tax
        lda     f:@char,x
        and     #$00ff
        clc
        adc     $01,s
        adc     #$0843
        tax
        pla
        rts
@new:   sbc     #22                     ; carry set
        asl
        pha
        lda     $7e
        and     #$00ff
        asl3
        clc
        adc     $01,s
        adc     #.loword(ULT_JOBDATA)
        tax
        pla
        rts
@char:  .byte   $00,$2c,$58,$84

; [ menu _c2e464: store level $DA and abp $DC of job $D8 ]
SetJobData_ext:
        php
        longa
        lda     $d8
        jsr     JobDataAddr
        lda     $da
        and     #$000f
        asl4
        xba
        ora     $dc
        sta     f:$7e0000,x
        plp
        rtl

; [ menu _c2e47d: get level, abp and abp to the next level of job $D8 ]
GetJobData_ext:
        php
        longa
        lda     $d8
        jsr     JobDataAddr
        lda     f:$7e0000,x
        pha
        and     #$0fff
        sta     $dc
        pla
        xba
        lsr4
        and     #$000f
        sta     $da
        lda     $d8
        asl
        tax
        lda     $da
        asl
        clc
        adc     $da
        adc     f:UltJobAbilityPtrs,x
        tax
        lda     f:UltJobAbilityPtrs & $ff0000,x
        sta     $de
        plp
        rtl
.a8


; ===========================================================================
; job screen for 26 jobs (P3a)

; display order, as Advance: jobs 0-19, Advance's 22-25, Mime, Freelancer
JobOrder:
        .byte   0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,22,23,24,25,20,21

; [ menu _c2cecc: list of available jobs at $7E:7A00, $FF at the end ]
; jobs 0-23: bits of $0840-$0842 (bit 7 first), 24-25: Ultimate block + 1
.a16
JobList_ext:
        phb
        php
        shorta
        lda     #0                      ; B = 0: tax/tay copy 16 bits
        xba
        lda     #$7e
        pha
        plb
        ldx     #$0100
        lda     #$ff
:       sta     $79ff,x
        dex
        bne     :-
        ldy     #0                      ; position in JobOrder
@next:  tyx
        lda     f:JobOrder,x
        pha
        cmp     #24
        bcs     @ext
        lsr3
        tax
        lda     $0840,x                 ; byte of the job
        sta     $e2
        lda     $01,s
        and     #$07
        bra     @bit
@ext:   lda     f:ULT_SAVE+1
        sta     $e2
        lda     $01,s
        sec
        sbc     #24
@bit:   tax                             ; shift the job's bit to bit 7
        lda     $e2
:       dex
        bmi     :+
        asl
        bra     :-
:       asl                             ; carry = available
        pla
        bcc     @skip
        sta     $7a00,y                 ; overwritten below if compacted
@skip:  iny
        cpy     #26
        bne     @next
        ldx     #0                      ; compact: available jobs in order
        ldy     #0
:       lda     $7a00,x
        cmp     #$ff
        beq     :+
        sta     $7a00,y
        iny
:       inx
        cpx     #26
        bne     :--
        lda     #$ff
:       cpy     #26
        beq     :+
        sta     $7a00,y
        iny
        bra     :-
:       plp
        plb
        rtl

; [ battle magic list schools (btlgfx _c137b6): first slot, last slot,
;   cursor memory pointer, last scroll row ]
; 0-8 as the SNES (d8/3316); Advance's 9 Dark Arts, 10 Condemn, 11 Predict
; (its table 0x132DC0), two columns as blue magic (attack names), cursor
; memory in the Ultimate block
.export SchoolPropU
SchoolPropU:
        .byte   $00,$11,$51,$04,$02,$00,$00,$00
        .byte   $12,$23,$61,$04,$02,$00,$00,$00
        .byte   $24,$35,$71,$04,$02,$00,$00,$00
        .byte   $36,$47,$81,$04,$02,$00,$00,$00
        .byte   $48,$56,$91,$04,$01,$00,$00,$00
        .byte   $5f,$7c,$a1,$04,$0b,$00,$00,$00
        .byte   $57,$5e,$d1,$04,$00,$00,$00,$00
        .byte   $12,$35,$b1,$04,$08,$00,$00,$00
        .byte   $00,$56,$c1,$04,$19,$00,$00,$00
        .byte   $7f,$88,$70,$ff,$01,$00,$00,$00
        .byte   $8c,$93,$80,$ff,$00,$00,$00,$00
        .byte   $94,$96,$90,$ff,$00,$00,$00,$00

; [ btlgfx item lists: A = the item's "can't" flags ($2b34), or in Combine
;   mode (flag $7e:ffa0) $00 for ammo ($79-$7b) and Combine's 16 items,
;   $ff for others ]
.export ItemModeFlags_ext
.import CombineItems
ItemModeFlags_ext:
        lda     f:$7effa0
        bne     @comb
        lda     f:$7e2b34,x
        rtl
@comb:  phx
        lda     f:$7e2734,x             ; item id
        cmp     #$79
        bcc     :+
        cmp     #$7c
        bcc     @yes
:       ldx     #15
:       cmp     f:CombineItems,x
        beq     @yes
        dex
        bpl     :-
        plx
        lda     #$ff
        rtl
@yes:   plx
        lda     #$00
        rtl

; [ menu _c2d304: copy one 32-byte sprite tile, X = source, Y = 7E:dest ]
; The SNES picks the source bank among d2, d3 and d4; Ultimate's 26-job
; sprites are in banks e8-eb. Bank = $e2 + carry of the address add; the
; copy is "mvn bank,$7e; rtl" written to $7E:FFF0 (Ultimate's ram block)
.a16
MenuTileCopy_ext:
        lda     $e2
        adc     $8e
        and     #$00ff
        xba
        ora     #$006b                  ; rtl
        xba
        sta     f:$7efff2               ; source bank, rtl
        lda     #$7e54                  ; mvn, destination bank
        sta     f:$7efff0
        lda     #$001f
        jsl     $7efff0
        rtl

; [ menu _c2d2db: A = job of the character graphics ($EB) ]
; (jobs 22-25 have their own graphics in the 26-job tables: P3c)
.a16
CharGfxJob_ext:
        lda     $eb
        and     #$001f
        rtl

; [ menu: A = ability id -> description slot (AbilityDescEnPtrs) ]
.a8
AbilityDescSlot_ext:
        bit     #$80
        beq     :+
        and     #$7f
        clc
        adc     #$4e
        rtl
:       cmp     #$57
        bcc     :+
        adc     #117-$57-1              ; carry set
:       rtl

; tile slot of each job's icon (by job id) and icon xy by screen position
JobIconTileU:
        .byte   $00,$02,$04,$06,$08,$0a,$0c,$0e,$40,$42,$44,$46,$48,$4a,$4c,$4e,$80,$82,$84,$86,$88,$8a,$8c,$8e,$c0,$c2
JobIconPosU:
        .byte   $24,$38
        .byte   $40,$38
        .byte   $5c,$38
        .byte   $78,$38
        .byte   $94,$38
        .byte   $b0,$38
        .byte   $cc,$38
        .byte   $32,$52
        .byte   $4e,$52
        .byte   $6a,$52
        .byte   $86,$52
        .byte   $a2,$52
        .byte   $be,$52
        .byte   $24,$6c
        .byte   $40,$6c
        .byte   $5c,$6c
        .byte   $78,$6c
        .byte   $94,$6c
        .byte   $b0,$6c
        .byte   $cc,$6c
        .byte   $32,$86
        .byte   $4e,$86
        .byte   $6a,$86
        .byte   $86,$86
        .byte   $a2,$86
        .byte   $be,$86
.a8

.segment "dlg_en"

; c-bank-aligned english dialogue text (e1/0000-)
DlgEn:
        .incbin "dlg_en.bin"

; ---------------------------------------------------------------------------

; english text tables (made at build from the GBA script); each group keeps
; its pointers and strings together, and readers take the bank from them
.segment "ex_text"

; job tables for 26 jobs (P3a, tools/gba_jobs.py)
.scope UltJobs
.include "jobs_ult.asm"
.endscope
JobStatTbl              := UltJobs::JobStatTbl
JobEquipTbl             := UltJobs::JobEquipTbl
JobCmdTbl               := UltJobs::JobCmdTbl
JobPassiveAbilityTbl    := UltJobs::JobPassiveAbilityTbl
UltJobAbilityPtrs       := UltJobs::JobAbilityListPtrs
UltJobAbilityCount      := UltJobs::JobAbilityCount

; battle tables with Advance's entries (P3b, tools/gba_battle.py)
.include "battle_ult.asm"


; item, job and ability descriptions (tools/gba_desc.py)
.include "desc_en.asm"

; menu labels (tools/gba_menu_text.py)
.include "menu_text_en.asm"

; battle messages and battle dialogue (tools/gba_battle_text.py)
.include "battle_text_en.asm"

; ---------------------------------------------------------------------------

; full names of every list and short -> full names (tools/gba_names.py)
.segment "ex_names"
.include "names_en.asm"

; ---------------------------------------------------------------------------

.include "effect_u.asm"                 ; advance's battle effects

.include "face2_u.asm"                  ; the portraits' later parts
