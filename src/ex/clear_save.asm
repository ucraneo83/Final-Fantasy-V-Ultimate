; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/clear_save.asm                                                 |
; |                                                                         |
; | description: the cleared game's save (Advance), P6                      |
; +-------------------------------------------------------------------------+

; On the SNES "The End" stays on screen forever. In Advance a button press
; leaves it and asks "Save cleared game data?"; the file then shows a star.
; Here: the save data ($0500-$0bff) is kept in SRAM when the last battle
; begins (event battle 58, event 1924: Exdeath); after "The End" a button
; fades out and the menu's save screen opens (the main menu's command 0
; with the save screen in place of the main menu, CLR_MODE); the file saved
; holds that data (so it loads just before the last battle) and the
; extended block as it is at the end (the endgame achievements, the
; bestiary's last kills) with SAVE_EX_FLAG_CLEARED. Leaving the save screen
; (B) goes back to the title screen.

.import ExecMenu_ext, _c2a030, Reset
.export ClearSnap_ext, ClearBoot_ext, TheEndCheck_ext, ClearSaveShow_ext

CLR_SNAP        = $317400               ; $0500-$0bff at the last battle
CLR_SNAP_SIZE   = $0700                 ; (after the 4 slot copies)
CLR_SNAP_MAGIC  = $317b00               ; SAVE_EX_MAGIC_VALUE: CLR_SNAP valid
CLR_MODE        = $317b02               ; menu: CLR_MODE_SAVE, CLR_MODE_LEAVE
CLR_END_STATE   = $317b04               ; "The End": $ff waiting, 15-0 fading
CLR_END_JOY     = $317b05               ; buttons down last frame
CLR_MODE_SAVE   = $c1e1                 ; the next screen: the save screen
CLR_MODE_LEAVE  = $c1e2                 ; the main menu next: leave the menu
CLR_BATTLE      = 58
CLR_START_X     = 30                    ; map 509 (event 1924 at 30,18:
CLR_START_Y     = 22                    ; two steps up start the battle)
CLR_TMP         = $317b06
CLR_STAR        = $84                   ; * (the 8x8 font)                    ; event battle: Exdeath (the last)

SAVE_EX_FLAGS   = SAVE_EX_LIVE + $02
SAVE_EX_FLAG_CLEARED = $01

.a8
.i16

; [ field: event battle a (EventCmd_bd); the last one keeps the save data ]

ClearSnap_ext:
        php
        shorta
        cmp     #CLR_BATTLE
        bne     @done
        jsr     AchFinalBattle          ; (achieve.asm)
        longai
        pha
        phx
        phy
        phb
        ldx     #$0500
        ldy     #.loword(CLR_SNAP)
        lda     #CLR_SNAP_SIZE - 1
        mvn     #$7e, #^CLR_SNAP
        plb
        lda     #CLR_START_X | CLR_START_Y << 8 ; the file starts on the last
        sta     f:CLR_SNAP + $0ad8 - $0500 ; floor, below the trigger of the
                                        ; last battle (the event moved the
                                        ; party onto a tile that is a map exit
                                        ; to the field loop: a loaded file
                                        ; went out to the world map)
        lda     #SAVE_EX_MAGIC_VALUE
        sta     f:CLR_SNAP_MAGIC
        shorta
        lda     #$ff                    ; "The End": a button, once released
        sta     f:CLR_END_STATE
        sta     f:CLR_END_JOY
        longa
        ply
        plx
        pla
@done:  plp
        rtl

; [ power on (Start): no cleared-game menu mode ]

ClearBoot_ext:
        php
        longa
        lda     #0
        sta     f:CLR_MODE
        sta     f:$317b10               ; EX_RET (extra.asm): not in Extra
        plp
        rtl

; ---------------------------------------------------------------------------

; [ "The End": every frame (btlgfx _c1f475); a button fades out and goes on
;   to the save screen, never coming back ]

TheEndCheck_ext:
        php
        shorta
        lda     f:CLR_SNAP_MAGIC        ; no data kept (should not happen):
        cmp     #<SAVE_EX_MAGIC_VALUE   ; "The End" stays, as the SNES
        bne     @wait
        lda     f:CLR_END_STATE
        bpl     @fade
        lda     #$81                    ; nmi and auto joypad read
        sta     f:hNMITIMEN
        lda     f:hSTDCNTRL1L
        ora     f:hSTDCNTRL1H
        pha
        lda     f:CLR_END_JOY
        bne     :+                      ; something was down last frame
        lda     1,s
        beq     :+
        lda     #15                     ; a new press: fade out
        sta     f:CLR_END_STATE
:       pla
        sta     f:CLR_END_JOY
@wait:  plp
        rtl
@fade:  sta     f:hINIDISP
        dec
        sta     f:CLR_END_STATE
        bmi     ClearSave
        plp
        rtl

; [ the save screen with the kept data, then the title screen ]

ClearSave:
        sei
        longai
        lda     #0
        tcd
        shorta
        lda     #$80
        sta     f:hINIDISP
        lda     #0
        sta     f:hHDMAEN
        sta     f:hMDMAEN
        sta     f:hNMITIMEN
        longa
        ldx     #.loword(CLR_SNAP)      ; the data of the last battle's start
        ldy     #$0500
        lda     #CLR_SNAP_SIZE - 1
        mvn     #^CLR_SNAP, #$7e
        lda     #0
        sta     f:CLR_SNAP_MAGIC        ; once
        lda     #CLR_MODE_SAVE
        sta     f:CLR_MODE
        shorta
        lda     f:SAVE_EX_FLAGS
        ora     #SAVE_EX_FLAG_CLEARED
        sta     f:SAVE_EX_FLAGS
        lda     #0                      ; menu command 0 (main menu), saving
        sta     f:$7e0134               ; allowed: the save screen in its place
        lda     #$80
        sta     f:$7e0135
        pea     $0000
        plb
        plb
        jsl     ExecMenu_ext
        longa
        lda     #0
        sta     f:CLR_MODE
        shorta
        lda     #$f0                    ; as a game over: the spc keeps running
        sta     f:$7e1d00               ; (EventCmd_bd), no reset
        sei
        jml     Reset                   ; the title screen

; ---------------------------------------------------------------------------

; [ menu: a screen (a8) is shown (_c2a06b); the cleared game's save shows the
;   save screen in place of the main menu, and leaves where the main menu
;   would come back ]

ClearSaveShow_ext:
        pha
        longa
        lda     #0                      ; Config's name/help may be drawn
        sta     f:CFG_EX                ; again (config_u.asm; the screen is off)
        lda     f:CLR_MODE
        cmp     #CLR_MODE_SAVE
        beq     @first
        cmp     #CLR_MODE_LEAVE
        shorta
        bne     @keep
        lda     1,s
        cmp     #$01                    ; the main menu: leave
        bne     @keep
        pla
        pla                             ; this call's return address
        pla
        pla
        jml     _c2a030                 ; out of the menu (rtl)
.a16
@first: lda     #CLR_MODE_LEAVE
        sta     f:CLR_MODE
        shorta
        pla
        lda     #$0b                    ; the save screen
        rtl
@keep:  pla
        rtl

; ---------------------------------------------------------------------------

; [ load/save screen: slot $f6 (menu dp) cleared the game: a star after the
;   name (Advance: after "File"), right after the name (layer 1 buffer
;   $7e4000, row 8 + 6 x slot) ]
.a16
ClearStar:
        phx
        lda     $f6
        and     #3
        xba
        asl2                            ; slot x $400: its block copy
        tax
        lda     f:SAVE_EX_COPY,x
        cmp     #SAVE_EX_MAGIC_VALUE
        bne     @done
        lda     f:SAVE_EX_COPY + 2,x    ; SAVE_EX_FLAGS
        and     #SAVE_EX_FLAG_CLEARED
        beq     @done
        lda     $f6
        and     #3
        sta     f:CLR_TMP
        asl
        clc
        adc     f:CLR_TMP
        asl                             ; 6 x slot
        clc
        adc     #8                      ; the name row
        asl6                            ; x $40
        sta     f:CLR_TMP
        ldx     #0                      ; the name shown (dp $f0-$f5): the
:       lda     $f0,x                   ; star in its first blank, drawn with
        and     #$00ff                  ; it as one run ("Bartz*"; a star in
        cmp     #$00ff                  ; the buffer's blank cells after the
        beq     @inname                 ; name was blanked as old text)
        inx
        cpx     #6
        bne     :-
        lda     f:CLR_TMP               ; six letters: after the name field
        tax
        lda     #$1000 | CLR_STAR
        sta     f:$7e4000 + 8 * 2,x
        bra     @done
@inname:
        shorta
        lda     #CLR_STAR
        sta     $f0,x
        longa
@done:  plx
        rts
