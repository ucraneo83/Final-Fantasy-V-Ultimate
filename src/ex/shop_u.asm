; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/shop_u.asm                                                     |
; |                                                                         |
; | description: the shop's party as Advance's                              |
; +-------------------------------------------------------------------------+

; In a weapon or armor shop whoever can equip the item steps forward, as in
; the original. As in Advance they also dance (the original's raised arms,
; there only after buying: $750f, 17 frames each pose) and show a mark:
; better, worse or the same as what they wear. Advance's rule (its rom,
; 0x080520E0): the attack of a weapon, or the defense of a piece of armor,
; against the one in its place; with one weapon in hand, that one; for those
; who can use two, the weaker of both hands (an empty hand is 0). Brave Blade
; and Chicken Knife in hand count with the battles fled.
; The marks are 8x8 sprites 24-27, after the party's; tiles 20-22 and palette
; 5, which the shop does not use.

.export ShopMarks_ext, ShopOff_ext
.import WeaponProp, ArmorProp

SH_ON           = $317b60               ; the marks are on
SH_T            = $317b62               ; their motion, 0-27
SH_LOAD         = $317b64               ; the nmi loads the tiles
SH_K            = $317b66               ; scratch: character
SH_ITEM         = $317b68               ; item
SH_ATKL         = $317b6a               ; the hands' attacks
SH_ATKR         = $317b6c
SH_Y            = $317b70               ; the marks' y (4 words; $f0: none)
SH_KIND         = $317b78               ; 4 words: 0 up, 2 down, 4 equal, 6 none

SH_PARTY        = $0240                 ; the party's sprites (2 each)
SH_OAM          = $0260                 ; the marks'
SH_TILE         = 20
SH_VRAM         = $2000 + SH_TILE * 16
SH_PAL          = $7e7300 + (128 + 5 * 16) * 2
SH_MOTION       = 28

.a8
.i16

; [ who can equip the item under the cursor is known (_c2ef16's end) ]
; $f1: a bit each; data bank $7e, the menu's direct page
ShopMarks_ext:
        lda     $f1
        sta     a:$2886
        sta     a:$750f                 ; they dance, from the standing pose
        stz     a:$751e
        lda     #$10
        sta     a:$751d
        php
        longai
        phx
        phy
        lda     $55                     ; the cursor: the item
        dec
        and     #$0007
        tax
        lda     a:$2826,x
        and     #$00ff
        sta     f:SH_ITEM
        lda     #0
@char:  sta     f:SH_K
        tax
        lda     $f1
:       lsr
        dex
        bpl     :-
        lda     #6
        bcc     :+                      ; cannot equip it: no mark
        jsr     ShopCompare
:       pha
        lda     f:SH_K
        asl
        tax                             ; x: character x 2
        asl
        asl
        tay                             ; y: x 8 (its sprites)
        lda     1,s
        sta     f:SH_KIND,x
        plx
        lda     a:SH_PARTY,y
        xba
        and     #$00ff
        clc
        adc     f:ShopMarkY,x           ; by the head, the feet, the middle
        cpx     #6
        bne     :+
        lda     #$00f0
:       pha
        tya
        lsr
        lsr
        tax
        pla
        sta     f:SH_Y,x
        lda     f:SH_KIND,x
        lsr
        clc
        adc     #$2a00 | SH_TILE        ; palette 5, over the windows
        pha
        lda     a:SH_PARTY,y            ; at its right
        clc
        adc     #17
        pha
        txa
        asl
        tay
        pla
        shorta
        sta     a:SH_OAM,y
        longa
        pla
        sta     a:SH_OAM + 2,y
        lda     f:SH_K
        inc
        cmp     #4
        bne     @char
        lda     #0
        sta     f:SH_T
        jsr     ShopPut
        shorta
        stz     a:$0406                 ; the four 8x8
        longa
        lda     f:SH_ON
        bne     @done
        inc
        sta     f:SH_ON
        sta     f:SH_LOAD
        ldx     #30                     ; their colours, and the palette sent
:       lda     f:ShopMarkGfx + 96,x
        sta     f:SH_PAL,x
        dex2
        bpl     :-
        shorta
        lda     #$02
        tsb     $ca
        longa
@done:  ply
        plx
        plp
        rtl

; [ the list is left (_c2aabb, before it clears the sprites) ]
ShopOff_ext:
        php
        longa
        pha
        lda     #0
        sta     f:SH_ON
        shorta
        sta     f:$7e750f
        sta     f:$7e751e
        longa
        pla
        plp
        rtl

.a16
.i16

; [ the menu's frame routine (CfgFrame_ext): the marks move ]
ShopFrame:
        lda     f:SH_ON
        beq     @done
        lda     f:SH_T
        tax
        inc
        cmp     #SH_MOTION
        bcc     :+
        lda     #0
:       sta     f:SH_T
        phx
        tax
        lda     f:ShopMotion,x
        plx
        eor     f:ShopMotion,x
        and     #$00ff
        beq     @done                   ; the same place
        phb
        pea     $7e7e
        plb
        plb
        jsr     ShopPut
        plb
        lda     #$0402                  ; the sprites sent (as _c2fad4)
        sta     f:hDMA0::CTRL
        lda     #$0200
        sta     f:hDMA0::ADDR
        lda     #$0220
        sta     f:hDMA0::SIZE
        lda     #0
        sta     f:hOAMADDL
        shorta
        sta     f:hDMA0::ADDR_B
        lda     #$01
        tsb     $ca
        longa
@done:  rts

; [ the marks' y: up and down move ]
ShopPut:
        ldx     #6
@loop:  txa
        asl
        tay
        lda     f:SH_KIND,x
        cmp     #4
        bcs     @still
        cmp     #2
        lda     f:SH_T
        phx
        tax
        lda     f:ShopMotion,x
        plx
        and     #$00ff
        bcc     :+                      ; up: from below
        eor     #$ffff                  ; down: from above
        inc
:       clc
        adc     f:SH_Y,x
        bra     @put
@still: lda     f:SH_Y,x
@put:   shorta
        sta     a:SH_OAM + 1,y
        longa
        dex2
        bpl     @loop
        rts

; [ a: how SH_ITEM compares with what character SH_K wears: 0 better, 2
;   worse, 4 the same, 6 no comparison ]
ShopCompare:
        lda     f:SH_K
        asl4
        sta     f:SH_ATKR
        asl
        asl
        clc
        adc     f:SH_ATKR
        tax                             ; x: the character's data ($0500)
        lda     f:SH_ITEM
        cmp     #$00e0
        bcc     :+
        lda     #6
        rts
:       cmp     #$0080
        bcs     @armor
        lda     a:$0514,x               ; the hands
        jsr     ShopAttack
        sta     f:SH_ATKL
        lda     a:$0513,x
        jsr     ShopAttack
        sta     f:SH_ATKR
        lda     a:$0521,x
        lsr
        bcs     @two
        lda     a:$0513,x
        and     #$00ff
        cmp     #2
        bcc     @left
        lda     a:$0514,x
        and     #$00ff
        cmp     #2
        bcc     @right
        lda     #0
        bra     @cur
@two:   lda     f:SH_ATKR                  ; two weapons: the weaker
        cmp     f:SH_ATKL
        bcc     @cur
@left:  lda     f:SH_ATKL
        bra     @cur
@right: lda     f:SH_ATKR
@cur:   pha
        lda     f:SH_ITEM
        jsr     ShopX12
        lda     f:WeaponProp + 7,x
        bra     @test

@armor: sbc     #$0080
        phx
        jsr     ShopX12
        lda     f:ArmorProp,x
        plx
        lsr
        bcs     @ring
        lsr
        bcs     @body
        lsr
        bcs     @head
        lda     a:$0511,x               ; a shield: in either hand
        and     #$007f
        bne     @worn
        lda     a:$0512,x
        bra     @worn
@ring:  lda     a:$0510,x
        bra     @worn
@body:  lda     a:$050f,x
        bra     @worn
@head:  lda     a:$050e,x
@worn:  and     #$007f                  ; ($80 and 0: nothing, defense 0)
        jsr     ShopX12
        lda     f:ArmorProp + 7,x
        and     #$00ff
        pha
        lda     f:SH_ITEM
        and     #$007f
        jsr     ShopX12
        lda     f:ArmorProp + 7,x
@test:  and     #$00ff
        cmp     1,s
        beq     @same
        bcs     @up
        pla
        lda     #2
        rts
@same:  pla
        lda     #4
        rts
@up:    pla
        lda     #0
        rts

; [ x: a x 12 ]
ShopX12:
        asl
        asl
        pha
        asl
        clc
        adc     1,s
        tax
        pla
        rts

; [ a: the attack of the weapon a (low byte) in hand; x kept ]
ShopAttack:
        phx
        and     #$00ff
        pha
        jsr     ShopX12
        lda     f:WeaponProp + 7,x
        and     #$00ff
        tax
        pla
        cmp     #$0061                  ; Brave Blade: less the battles fled
        bne     :+
        lda     f:$7e09b5
        and     #$00ff
        pha
        txa
        sec
        sbc     1,s
        plx
        bcs     @done
        lda     #0
        bra     @done
:       cmp     #$0063                  ; Chicken Knife: half of them
        bne     :+
        lda     f:$7e09b5
        and     #$00ff
        lsr
        bra     @done
:       txa
@done:  plx
        rts

.a8

; [ the nmi (GradNmi_ext): the marks' tiles ]
ShopTiles:
        lda     #$00
        sta     f:SH_LOAD
        lda     #^ShopMarkGfx
        sta     f:hDMA1::ADDR_B
        longa
        lda     #SH_VRAM
        sta     f:hVMADDL
        lda     #$1801
        sta     f:hDMA1::CTRL
        lda     #.loword(ShopMarkGfx)
        sta     f:hDMA1::ADDR
        lda     #96
        sta     f:hDMA1::SIZE
        shorta
        lda     #$02
        sta     f:hMDMAEN
        rts

ShopMarkY:
        .word   0, 16, 8, 0
ShopMotion:                             ; Advance's, a frame each
        .byte   3,3,3,3, 2,2,2, 1,1,1, 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
ShopMarkGfx:
        .incbin "shop_marks.dat"        ; tools/gba_shop.py (build/gba)
