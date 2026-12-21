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

.a8
