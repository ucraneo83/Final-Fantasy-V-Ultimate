; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/menu_u.asm                                                     |
; |                                                                         |
; | description: the field menus' screens laid out as Advance's (R4)        |
; +-------------------------------------------------------------------------+

; The menu's screens are tilemaps (bank C3 scripts) shown through per-line
; scroll tables: the SNES's table format only steps forward (each entry 4
; lines further down the tilemap). Advance orders some screens differently
; (the Item screen: the list above the description), so a table may also be
; raw: $ff, then entries of count and offset as the hdma reads them, $00.
; The tilemaps and the code that draws into them stay as they are.

.export ScrollTbl_ext, PartySpr_ext
.import _c0f384, PartySprItemU, _c2d04c

MU_T            = $317b30               ; scratch (sram, not saved)

.a16
.i16

; [ the scroll table loader's start (_c2c1fd; replaces "phb / php / stz $85") ]
; x: table (bank C3), y: hdma table (bank $7e, the data bank)

ScrollTbl_ext:
        phb                             ; as the loader: b, then p, kept
        php                             ; under the return address
        shorta
        lda     1,s
        sta     f:MU_T
        lda     2,s
        sta     f:MU_T + 1
        lda     3,s
        sta     1,s
        lda     4,s
        sta     2,s
        lda     5,s
        sta     3,s
        lda     f:MU_T
        sta     4,s
        lda     f:MU_T + 1
        sta     5,s
        stz     $85
        stz     $86
        lda     f:$c30000,x
        cmp     #$fe
        beq     @far
        cmp     #$ff
        bne     @done
        inx                             ; raw: copied; the loader ends it
:       lda     f:$c30000,x
        beq     @done
        sta     a:$0000,y
        lda     f:$c30001,x
        sta     a:$0001,y
        lda     f:$c30002,x
        sta     a:$0002,y
        inx3
        iny3
        bra     :-
@done:  rtl
@far:   longa                           ; $fe: the raw table is in this bank
        lda     f:$c30001,x
        tax
        shorta
:       lda     f:StatScrollA_ext & $ff0000,x
        beq     @end
        sta     a:$0000,y
        lda     f:StatScrollA_ext & $ff0000 + 1,x
        sta     a:$0001,y
        lda     f:StatScrollA_ext & $ff0000 + 2,x
        sta     a:$0002,y
        inx3
        iny3
        bra     :-
@end:   ldx     #.loword(ScrollEndU)    ; the loader: an empty table
        rtl

; Status: screen line, lines, first tilemap line (offset = tilemap line -
; screen line - 1: the first screen line shows line 1 at offset 0)
.macro  sline   d, n, t
        .byte   n
        .word   ((t) - (d) - 1) & $01ff
.endmacro
.export StatScrollA_ext, StatScrollB_ext
.import ScrollEndU
StatScrollA_ext:
        sline   0, 8, 0
        sline   8, 8, 8                 ; the top window: its border
        sline   16, 8, 24               ; name
        sline   24, 12, 36              ; job
        sline   36, 12, 52              ; job level
        sline   48, 8, 72
        sline   56, 8, 88               ; LV
        sline   64, 12, 100             ; HP
        sline   76, 12, 116             ; MP
        sline   88, 16, 128             ; both windows' borders
        sline   104, 8, 152             ; strength
.repeat 8, k
        sline   112 + 12 * k, 12, 164 + 16 * k
.endrep
        sline   208, 8, 288
        sline   216, 8, 0
        .byte   0
StatScrollB_ext:
        sline   0, 8, 0
        sline   8, 8, 8                 ; the title window
        sline   16, 16, 24
        sline   32, 64, 40
        sline   96, 8, 48               ; the bottom window
        sline   104, 8, 64              ; "Command"
        sline   112, 4, 60              ; (a blank line; a border tile's
        sline   116, 4, 76              ; first lines are see-through)
        sline   120, 8, 88
        sline   128, 12, 100
        sline   140, 12, 116
        sline   152, 28, 132
        sline   180, 8, 168             ; can equip / captured
        sline   188, 28, 180
        sline   216, 8, 0
        .byte   0

; the main menu's commands: Job and Ability, the rest, then time and gil where
; the SNES has them; 14 lines a command
.export MainScroll_ext, OrderScroll_ext
.macro  blankrow d, n                   ; n lines of row 2, between the borders
        sline   d, n, 16
.endmacro
MainScroll_ext:
        sline   0, 8, 0
        sline   8, 8, 8                 ; the first window's border
        blankrow 16, 2
        sline   18, 8, 24               ; Job
        blankrow 26, 6
        sline   32, 8, 40               ; Ability
        blankrow 40, 1
        sline   41, 8, 48
        sline   49, 8, 56               ; the second's
        blankrow 57, 1
.repeat 7, k
        sline   58 + 14 * k, 8, 64 + 8 * k
.if k < 6
        blankrow 66 + 14 * k, 6
.endif
.endrep
        blankrow 150, 1
        sline   151, 8, 120
        .byte   12
        .word   12
        .byte   12
        .word   16
        .byte   4
        .word   20
        .byte   12
        .word   24
        .byte   12
        .word   28
        .byte   12
        .word   32
        .byte   0
OrderScroll_ext:
        sline   0, 8, 0
        sline   8, 8, 8
        blankrow 16, 9
        sline   25, 8, 24
        blankrow 33, 8
        sline   41, 8, 48
        sline   49, 100, 64             ; nothing below
        sline   149, 74, 64
        .byte   0

.a16
; [ the party beside its window ("use on whom", _c2af1b) ]

.a16
PartySpr_ext:
        longa                           ; (a8 after an item was used; the
        ldx     #.loword(_c0f384)       ; routine leaves a 16 bits wide)
        lda     $43                     ; menu state 7: Item
        and     #$00ff
        cmp     #7
        bne     :+
        ldx     #.loword(PartySprItemU)
:       c2call  _c2d04c
        rtl

; ---------------------------------------------------------------------------

; The windows' gradient, as Advance's menus: the window colour brighter at
; the top of the screen (5 steps of 31) and darker to the bottom (11 steps),
; a little of each channel in its neighbour (blue takes some green, ...).
; Each window is filled with colour 1 of its layer's palette 0 (grey text 1;
; the save screen also bg2's 4-7): hdma channel 1 writes one of these 12
; colours a line, a new shade every 13 lines. The table is made when the
; colour is set (_c2d447: every menu's start, and Config's gauges), in sram
; past the field data that battles keep there (BattleWrap_ext: to $34:74FF).

.export GradBuild_ext, GradPal_ext, GradNmi_ext

GR_TBL          = $347500               ; 18 x 53 bytes + the end (to $78BA)
GR_C            = $317b40               ; 3 words: the channels
GR_MAX          = GR_C + 6              ; the largest of them
GR_LVL          = GR_C + 8              ; this shade's level of it
GR_OUT          = GR_C + 10             ; its colour
GR_T            = GR_C + 12
GR_BAND         = GR_C + 14
GR_BANDS        = 18
GR_LINES        = 13

GradEntries:                            ; cgram: bg1-4 palettes 0 and 1, bg2 4-7
        .byte   $01, $05, $21, $25, $41, $45, $61, $65, $31, $35, $39, $3d, $01

.a16
.i16
GradBuild_ext:
        php
        phb
        longai
        phx
        phy
        lda     #0
        sta     f:SH_ON                 ; (shop_u.asm)
        sta     f:SH_LOAD
        sta     f:ACH_LOAD              ; (achieve.asm)
        jsr     GrSetup
        lda     #0
        sta     f:GR_BAND
        ldx     #0                      ; x: the table
@band:  jsr     GrColor
        shorta
        lda     #$80 | GR_LINES
        sta     f:GR_TBL,x
        inx
        ldy     #0
@line:  phx
        tyx
        lda     f:GradEntries,x
        plx
        sta     f:GR_TBL,x              ; address (twice), colour
        sta     f:GR_TBL + 1,x
        lda     f:GR_OUT
        sta     f:GR_TBL + 2,x
        lda     f:GR_OUT + 1
        sta     f:GR_TBL + 3,x
        inx4
        iny
        cpy     #GR_LINES
        bne     @line
        longa
        lda     f:GR_LVL
        dec
        sta     f:GR_LVL
        lda     f:GR_BAND
        inc
        sta     f:GR_BAND
        cmp     #GR_BANDS
        jne     @band
        shorta
        lda     #0
        sta     f:GR_TBL,x
        longa
        ply
        plx
        plb
        plp
        rtl

; [ the channels of the window colour, their largest, the first level ]
GrSetup:
        lda     f:$7e0971               ; the window colour
        and     #$001f
        sta     f:GR_C                  ; red
        lda     f:$7e0971
        lsr5
        and     #$001f
        sta     f:GR_C + 2              ; green
        lda     f:$7e0972
        lsr2
        and     #$001f
        sta     f:GR_C + 4              ; blue
; a zero (small) channel takes a part of its neighbours: red green / 2,
; green 3/8 of blue or red / 4, blue red / 2 or green / 4
        lda     f:GR_C                  ; (green first: from the plain ones)
        pha
        lda     f:GR_C + 2
        pha
        lda     f:GR_C + 4
        pha
        asl
        adc     1,s
        lsr3
        ldx     #2
        jsr     GrMax
        lda     5,s
        lsr2
        jsr     GrMax
        lda     3,s
        lsr
        ldx     #0
        jsr     GrMax
        lda     5,s
        lsr
        ldx     #4
        jsr     GrMax
        lda     3,s
        lsr2
        jsr     GrMax
        pla
        pla
        pla
        lda     f:GR_C                  ; the largest
        cmp     f:GR_C + 2
        bcs     :+
        lda     f:GR_C + 2
:       cmp     f:GR_C + 4
        bcs     :+
        lda     f:GR_C + 4
:       sta     f:GR_MAX
        clc
        adc     #5
        sta     f:GR_LVL
        rts

; [ GR_OUT: the colour at GR_LVL (at least 0); x kept ]
GrColor:
        lda     f:GR_LVL                ; the shade: blue, green, red
        bpl     :+
        lda     #0
:       sta     f:GR_LVL
        lda     #0
        sta     f:GR_OUT
        ldy     #4
@chan:  phx
        tyx
        lda     f:GR_C,x
        plx
        jsr     GrScale
        pha
        lda     f:GR_OUT
        asl5
        ora     1,s
        sta     f:GR_OUT
        pla
        dey2
        bpl     @chan
        rts

; channel x (0, 2, 4) at least a
GrMax:  cmp     f:GR_C,x
        bcc     :+
        sta     f:GR_C,x
:       rts

; a = a * GR_LVL / GR_MAX, at most 31 (black stays black)
GrScale:
        sta     f:GR_T
        cmp     #0                      ; (GR_MAX is 0 only when all are)
        beq     @done
        phx
        lda     #0
        ldx     #5                      ; 5 bits, the top one first
@mul:   asl
        pha
        lda     f:GR_T
        bit     #$0010
        beq     :+
        pla
        clc
        adc     f:GR_LVL
        pha
:       lda     f:GR_T
        asl
        sta     f:GR_T
        pla
        dex
        bne     @mul
        ldx     #0
:       cmp     f:GR_MAX
        bcc     :+
        sec
        sbc     f:GR_MAX
        inx
        bra     :-
:       txa
        cmp     #$0020
        bcc     :+
        lda     #$001f
:       plx
@done:  rts

; [ nmi: channel 1 for the palette dma ($ca bit 1); a kept ]
.a8
GradPal_ext:
        bit     #$02
        beq     @done
        pha
        lda     #$02                    ; as _c0f5b9
        sta     f:hDMA1::CTRL
        lda     #<hCGDATA
        sta     f:hDMA1::HREG
        lda     #$00
        sta     f:hDMA1::ADDR
        sta     f:hDMA1::SIZE
        sta     f:hCGADD
        lda     #$73
        sta     f:hDMA1::ADDR + 1
        lda     #$7e
        sta     f:hDMA1::ADDR_B
        lda     #$02
        sta     f:hDMA1::SIZE + 1
        pla
@done:  rtl

; [ nmi, last: channel 1 for the gradient, the frame's hdma on ]
GradNmi_ext:
        lda     f:SH_LOAD               ; the shop's marks (shop_u.asm)
        beq     :+
        jsr     ShopTiles
:       lda     f:ACH_LOAD              ; the achievements' icons (achieve.asm)
        beq     :+
        jsr     AchTiles
:       lda     #$03
        sta     f:hDMA1::CTRL
        lda     #<hCGADD
        sta     f:hDMA1::HREG
        lda     #<GR_TBL
        sta     f:hDMA1::ADDR
        lda     #>GR_TBL
        sta     f:hDMA1::ADDR + 1
        lda     #^GR_TBL
        sta     f:hDMA1::ADDR_B
        lda     f:$7e750e
        ora     #$02
        sta     f:hHDMAEN
        rtl

.a8

; ---------------------------------------------------------------------------

; [ the index of the button pressed (replaces _c2a33a's body); L and R show the
;   previous / next character in Job, Ability, Equip, Status and Magic ]
; a8 i16, dp $0100, b = $7e; called from the menu's loop (_c2a2e9: jsr, jsl)

.export MenuPad_ext
.import _c0e7d2, _c0ea64

MP_STEP         = $317b34               ; scratch (sram, not saved)
MP_CHAR         = $317b36

MenuPad_ext:
        php
        longai
        ldx     #0
:       lda     $0a                     ; buttons pressed
        and     f:_c0e7d2,x
        bne     :+
        inx3
        cpx     #$0012
        bne     :-
:       lda     f:_c0e7d2 + 2,x
        and     #$00ff
        bne     @ret
        lda     $0a
        and     #$0030                  ; r, l
        bne     @lr
@ret:   plp
        rtl
@none:  longa
        lda     #0
        plp
        rtl
@lr:    and     #$0010
        beq     :+
        lda     #2                      ; r: + 1
:       dec                             ; l: - 1
        sta     f:MP_STEP
        shorta
        lda     $2d11                   ; after a job or ability change: this
        ora     $2d12                   ; character's equipment first, as Advance
        bne     @none
        lda     $43                     ; the menu state, the cursor's part
        cmp     #$02
        bne     :+
        lda     $54                     ; Ability: its slots
        cmp     #$04
        beq     @go
        bra     @none
:       cmp     #$03
        bne     :+
        lda     $6f                     ; Job: none picked to be confirmed
        bne     @none
        lda     $54
        cmp     #$06
        beq     @go
        bra     @none
:       cmp     #$04
        bne     :+
        lda     $54                     ; Equip: the commands, the slots
        cmp     #$08
        beq     @go
        cmp     #$07
        beq     @go
        bra     @none
:       cmp     #$05
        bne     :+
        lda     $54                     ; Status
        cmp     #$0a
        beq     @go
        bra     @none
:       cmp     #$08
        bne     @none
        lda     $54                     ; Magic: the kinds
        cmp     #$12
        bne     @none
@go:    longa
        lda     $71
        and     #$0003
        sta     f:MP_CHAR
        ldy     #3                      ; the three others
@next:  lda     f:MP_CHAR
        clc
        adc     f:MP_STEP
        and     #$0003
        sta     f:MP_CHAR
        asl
        tax
        lda     f:_c0ea64,x             ; the character's block
        tax
        shorta
        lda     a:$0500,x
        bit     #$40                    ; nobody here
        bne     @skip
        lda     $43
        cmp     #$05                    ; Status opens for all
        beq     @found
        lda     a:$051a,x               ; as the main menu (_c2b429)
        and     #$c2
        bne     @skip
        lda     $43
        cmp     #$02                    ; Ability: who has learned one
        bne     @found
        longa
        lda     f:MP_CHAR
        tax
        shorta
        lda     a:$08f3,x
        bne     @found
@skip:  longa
        dey
        bne     @next
        jmp     @none
.a8
@found: lda     f:MP_CHAR
        sta     $71
        ora     #$08                    ; the main menu's cursor record
        sta     $5a
        stz     $74
        plp
        pla                             ; this call's return addresses (jsl,
        pla                             ; jsr): on as a screen left with B
        pla
        pla
        pla
        c2call  _c2e0a8                 ; the cursor's sound
        c2call  _c2b2bd                 ; fade out
        shorta
        lda     $43
        jml     _c2a06b

; ---------------------------------------------------------------------------

; [ a menu screen has opened: Advance's L and R tabs on the window's corners in
;   Job, Ability, Equip, Status and Magic, where L and R show another
;   character ]
; a16 i16, data bank $7e; the screen is off. As in Advance they stay up in the
; lists and with one character, and go with a job or ability change until its
; equipment is seen to (MenuPad_ext)

.export MenuTabs_ext, MenuTabsBack_ext, JobChanged_ext, AbilChanged_ext

TABS_OAM        = $0218                 ; sprites 6, 7: free here, behind the hands
TABS_TILE       = $24                   ; blank in the menu's sprite tiles
TABS_VRAM       = $2000 + 16 * TABS_TILE
TABS_Y          = 4
TABS_L          = 8
TABS_R          = 233

.a16
MenuTabs_ext:
        php
        longai
        jsr     TabsHere
        bcc     @done
        lda     #TABS_VRAM
        sta     f:hVMADDL
        ldx     #.loword(MenuTabsGfx)
        jsr     @row
        lda     #TABS_VRAM + $0100
        sta     f:hVMADDL
        ldx     #.loword(MenuTabsGfx) + 128
        jsr     @row
        jsr     TabsSprites
@done:  plp
        rtl
@row:   shorta
        lda     #$80
        sta     f:hVMAINC
        longa
        ldy     #64
:       lda     f:MenuTabsGfx & $ff0000,x
        sta     f:hVMDATAL
        inx2
        dey
        bne     :-
        rts

; [ back from "on whom" (_c2af91, which clears sprites 0-23) ]
; data bank $7e
MenuTabsBack_ext:
        php
        longai
        jsr     TabsHere
        bcc     :+
        jsr     TabsSprites
:       plp
        rtl

.a8
; [ a job, an ability has been changed ($2d11, $2d12): the tabs go ]
; a8, data bank $7e
JobChanged_ext:
        lda     #$01
        sta     $2d11
        bra     TabsOff
AbilChanged_ext:
        lda     #$01
        sta     $2d12
TabsOff:
        lda     #$f0
        sta     a:TABS_OAM + 1
        sta     a:TABS_OAM + 5
        lda     #$04                    ; the sprites are sent
        tsb     $ca
        lda     #$01                    ; (as the code this replaces)
        rtl

.a16
; [ carry set: a screen with the tabs ]
TabsHere:
        lda     $43                     ; the screen: 2 Ability, 3 Job, 4 Equip,
        and     #$00ff                  ; 5 Status, 8 Magic
        cmp     #8
        beq     :+
        cmp     #2
        bcc     @no
        cmp     #6
        bcs     @no
:       lda     $2d11
        bne     @no
        sec
        rts
@no:    clc
        rts

; [ the tabs' sprites; the unused ones out of the picture ]
; (they wait at 0, 0: more than a line can show, and it drops the first ones)
TabsSprites:
        ldx     #$0200
:       lda     a:$0000,x
        ora     a:$0002,x
        bne     :+
        lda     #$f000
        sta     a:$0000,x
:       inx4
        cpx     #$0400
        bne     :--
        ldx     #TABS_Y << 8 | TABS_L
        ldy     #TABS_Y << 8 | TABS_R
        lda     $43
        and     #$00ff
        cmp     #8
        bne     :+
        ldx     #(TABS_Y - 2) << 8 | TABS_L ; Magic: "White" is right below
        ldy     #(TABS_Y - 2) << 8 | TABS_R
:       stx     a:TABS_OAM
        sty     a:TABS_OAM + 4
        lda     #$3e00 | TABS_TILE      ; palette 7, in front
        sta     a:TABS_OAM + 2
        inc2
        sta     a:TABS_OAM + 6
        rts

MenuTabsGfx:
        .incbin "menu_tabs.dat"         ; tools/gba_buttons.py (build/gba)

.a8
