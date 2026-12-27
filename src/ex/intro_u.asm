; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: ex/intro_u.asm                                                    |
; |                                                                         |
; | description: Advance's own opening, before the title at power-on        |
; +-------------------------------------------------------------------------+

; "Square Enix presents" over the world map, the crystals, seven scenes on the
; game's maps, the meteor. tools/gba_intro.py works everything out and writes
; a list of commands for each part (described there); here they are carried
; out: a frame's commands while the frame before it is shown, what they send
; to the ppu in the next vertical blank. The nmi keeps the clock: a part whose
; graphics take a few frames to send (black anyway) starts late and catches up,
; and the song stays in step. Any button ends it.
; With the .msu file there the PSX opening plays instead (ex/title_u.asm).

.segment "intro_code"

IU              = $7e2000               ; (nothing is in use yet at power-on; all
                                        ; of it 0 again at the end)
IU_OAM          = IU                    ; 544: the sprites
IU_HI           = IU+$0220              ; 128: bit 0 x bit 8, bit 1 size
IU_BASE         = IU+$0300              ; 512: the part's colours
IU_OUT          = IU+$0500              ; 512: .. as they are shown
IU_R            = IU+$0700              ; 64: brightness table for red,
IU_G            = IU+$0740              ; 64: green,
IU_B            = IU+$0780              ; 64: blue
IU_QUEUE        = IU+$0800              ; 8 each: graphics to send
IU_QMAX         = 40
IU_SCROLL       = IU+$0a00              ; 12: scroll registers
IU_SIZE         = $0a10

; direct page
IU_DP           = $1000
IU_TICKS        = $00                   ; frames by the nmi
IU_SEEN         = $02
IU_CLOCK        = $04                   ; frames worked out
IU_PTR          = $06                   ; 3: the list
IU_WAIT         = $09                   ; 1: frames left before the next command
IU_PART         = $0a
IU_KEYS         = $0c
IU_QN           = $0e                   ; the queue's length * 8
IU_OAMON        = $10                   ; 1: sprites to send
IU_PALON        = $11                   ; 1: colours to send
IU_SCRON        = $12                   ; 1: scroll to send
IU_LIGHT        = $13                   ; brightness
IU_BLANK        = $14                   ; 1: the screen is off
IU_M7ON         = $15                   ; 1: mode 7's scale to send
IU_M7A          = $16
IU_M7H          = $18
IU_M7V          = $1a
IU_T            = $1c                   ; 16: at work
IU_DONE         = $2e
IU_NMI          = $30                   ; 4: the caller's nmi

; [ the film; everything as it was, the screen off ]
.a8
.i16
.export Intro_ext
Intro_ext:
        php
        phb
        phd
        rep     #$30
        .a16
        lda     #IU_DP
        tcd
        ldx     #$003e
:       stz     $00,x
        dex2
        bpl     :-
        lda     $1f00                   ; the clock's nmi
        sta     IU_NMI
        lda     $1f02
        sta     IU_NMI+2
        lda     #$5c | <IntroNmi << 8
        sta     f:$001f00
        lda     #>IntroNmi | ^IntroNmi << 8
        sta     f:$001f02
        shorta
        lda     #$7e
        pha
        plb
        jsr     IntroClear
        lda     #$80
        sta     f:hINIDISP
        inc     IU_BLANK
        lda     #0
        sta     f:hMDMAEN
        sta     f:hHDMAEN
        sta     f:hMOSAIC
        sta     f:hSETINI
        ldx     #$2123                  ; no windows
:       sta     f:$000000,x
        inx
        cpx     #$212c
        bne     :-
        sta     f:hTMW
        sta     f:hTSW
        lda     #$ff                    ; (a button held since before counts once
        sta     IU_KEYS                 ; it was let go)
        sta     IU_KEYS+1
        lda     #IU_SONG                ; its instruments take a second and a half to
        sta     f:$001d01               ; load: before the clock starts, unheard
        lda     #$01
        sta     f:$001d00
        lda     #$08
        sta     f:$001d02
        lda     #$00
        sta     f:$001d03
        jsl     ExecSound_ext
        jsr     IntroPart
        lda     f:hRDNMI
        lda     #$81
        sta     f:hNMITIMEN
@loop:  ldx     IU_SEEN                 ; a vertical blank begins
        cpx     IU_TICKS
        beq     @loop
        ldx     IU_TICKS
        stx     IU_SEEN
        jsr     IntroSend
        jsr     IntroKeys
        bne     @out
@next:  jsr     IntroFrame              ; the next one (and those missed)
        lda     IU_DONE
        bne     @end
        ldx     IU_CLOCK
        cpx     IU_TICKS
        beq     @next
        bcc     @next
        dex                             ; (not before the next vertical blank, if
        stx     IU_SEEN                 ; one went by meanwhile)
        jsr     IntroHigh
        bra     @loop
@out:   lda     IU_LIGHT                ; a button: it goes dark
        and     #$0f
        beq     @end
        ldx     IU_TICKS
:       cpx     IU_TICKS
        beq     :-
        dec     IU_LIGHT
        lda     IU_LIGHT
        ora     f:IU_ZERO
        sta     f:hINIDISP
        bra     @out
@end:   lda     #$80
        sta     f:hINIDISP
        lda     #0
        sta     f:hNMITIMEN
        sta     f:hHDMAEN
        sta     f:hMDMAEN
        sta     f:hTM
        sta     f:hTS
        sta     f:hCGSWSEL
        sta     f:hCGADSUB
        lda     #$e0
        sta     f:hCOLDATA
        lda     #$f0                    ; the song stops
        sta     f:$001d00
        jsl     ExecSound_ext
        jsr     IntroClear
        longa
        lda     IU_NMI
        sta     f:$001f00
        lda     IU_NMI+2
        sta     f:$001f02
        ldx     #$003e
:       stz     $00,x
        dex2
        bpl     :-
        pld
        plb
        plp
        rtl
IU_ZERO:
        .byte   0

IntroNmi:
        rep     #$20
        .a16
        pha
        lda     f:IU_DP + IU_TICKS
        inc
        sta     f:IU_DP + IU_TICKS
        lda     f:hRDNMI
        pla
        rti

; [ the work ram: 0 ]
IntroClear:
        longa
        ldx     #IU_SIZE - 2
:       stz     .loword(IU),x
        dex2
        bpl     :-
        shorta
        rts

; [ the next part's list ]
.a8
IntroPart:
        lda     #0
        xba
        lda     IU_PART
        inc     IU_PART
        longa
        sta     IU_T
        asl
        adc     IU_T
        tax
        lda     f:IU_Parts,x
        sta     IU_PTR
        shorta
        lda     f:IU_Parts+2,x
        sta     IU_PTR+2
        stz     IU_WAIT
        rts

; [ a byte, a word from the list ]
.macro iu_byte
        lda     [IU_PTR]
        longa
        inc     IU_PTR
        shorta
.endmac
IntroWord:                              ; -> x (a kept)
        pha
        longa
        lda     [IU_PTR]
        tax
        inc     IU_PTR
        inc     IU_PTR
        shorta
        pla
        rts

; [ one frame's commands ]
IntroFrame:
        ldx     IU_CLOCK
        inx
        stx     IU_CLOCK
        lda     IU_WAIT
        beq     @cmd
        dec     IU_WAIT
        beq     @cmd
        rts
@cmd:   iu_byte
        cmp     #0
        bne     :+
        jsr     IntroPart               ; the next part, in the same frame
        lda     IU_PTR+2
        bne     @cmd
        inc     IU_DONE
        rts
:       bmi     :+
        sta     IU_WAIT                 ; that many frames go by
        rts
:       and     #$1f
        asl
        xba
        lda     #0
        xba
        tax
        jsr     (.loword(@tbl),x)
        bra     @cmd
@tbl:   .addr   IntroSpr, IntroDma, IntroScroll, IntroFade, IntroColour, IntroReg
        .addr   IntroLight, IntroSong, IntroSfx, IntroTurn, IntroPal, IntroMode7
        .addr   IntroStars, IntroHdma, IntroHide, IntroGroups, IntroZero
        .addr   IntroSilence

; $80 first, n, (x, y, tile, attributes, hi)
IntroSpr:
        jsr     @index                  ; x: * 4, y: number
        iu_byte
        sta     IU_T+2                  ; how many
@one:   iu_byte
        sta     .loword(IU_OAM),x
        iu_byte
        sta     .loword(IU_OAM)+1,x
        iu_byte
        sta     .loword(IU_OAM)+2,x
        iu_byte
        sta     .loword(IU_OAM)+3,x
        iu_byte
        sta     .loword(IU_HI),y
        inx4
        iny
        dec     IU_T+2
        bne     @one
        lda     #1
        sta     IU_OAMON
        rts
@index: iu_byte
IntroIndex:
        xba
        lda     #0
        xba
        tay
        longa
        asl2
        tax
        shorta
        rts

; $8e first, n
IntroHide:
        iu_byte
        jsr     IntroIndex
        iu_byte
        sta     IU_T+2
        beq     IntroHide3
IntroHide2:
:       lda     #$f0
        sta     .loword(IU_OAM)+1,x
        lda     #0
        sta     .loword(IU_HI),y
        inx4
        iny
        dec     IU_T+2
        bne     :-
IntroHide3:
        lda     #1
        sta     IU_OAMON
        rts

; $8f n, (group, x, y): their sprites from the first on, 16 x 16 each
IntroGroups:
        iu_byte
        sta     IU_T+3                  ; groups left
        lda     IU_PTR+2
        sta     IU_T+6
        ldy     #0                      ; the sprite's place in the list
        lda     IU_T+3
        jeq     @rest
@group: jsr     IntroWord
        stx     IU_T+4                  ; the group (in the list's bank)
        jsr     IntroWord
        stx     IU_T+8                  ; x
        jsr     IntroWord
        stx     IU_T+10                 ; y
        lda     [IU_T+4]
        sta     IU_T+7                  ; sprites
        ldx     IU_T+4
        inx
        stx     IU_T+4
        longa
@one:   lda     [IU_T+4]                ; dx, dy
        and     #$00ff
        cmp     #$0080
        bcc     :+
        ora     #$ff00
:       clc
        adc     IU_T+8
        sta     IU_T+12
        clc
        adc     #15
        cmp     #271                    ; -15 .. 255
        bcs     @skip
        lda     [IU_T+4]
        xba
        and     #$00ff
        cmp     #$0080
        bcc     :+
        ora     #$ff00
:       clc
        adc     IU_T+10
        sta     IU_T+14
        clc
        adc     #16
        cmp     #240                    ; -16 .. 223
        bcs     @skip
        tya
        asl2
        tax
        shorta
        lda     IU_T+12
        sta     .loword(IU_OAM),x
        lda     IU_T+14
        sta     .loword(IU_OAM)+1,x
        phy
        ldy     #2
        lda     [IU_T+4],y
        sta     .loword(IU_OAM)+2,x
        iny
        lda     [IU_T+4],y
        sta     .loword(IU_OAM)+3,x
        ply
        lda     IU_T+13
        and     #1
        ora     #2
        sta     .loword(IU_HI),y
        iny
        longa
@skip:  .a16
        lda     IU_T+4
        clc
        adc     #4
        sta     IU_T+4
        shorta
        dec     IU_T+7
        longa
        bne     @one
        shorta
        dec     IU_T+3
        beq     @rest
        jmp     @group
@rest:  cpy     #128                    ; the others: off
        beq     @done
        longa
        tya
        asl2
        tax
        shorta
        sty     IU_T
        lda     #128
        sec
        sbc     IU_T
        sta     IU_T+2
        jmp     IntroHide2
@done:  lda     #1
        sta     IU_OAMON
        rts

; $81 source, vram, bytes
IntroDma:
        lda     IU_BLANK
        beq     @queue
        jsr     IntroWord
        longa
        txa
        sta     f:$004302
        shorta
        iu_byte
        sta     f:$004304
        jsr     IntroWord
        longa
        txa
        sta     f:hVMADDL
        shorta
        jsr     IntroWord
        longa
        txa
        sta     f:$004305
        lda     #$1801
        sta     f:$004300
        shorta
        lda     #$80
        sta     f:hVMAINC
        lda     #$01
        sta     f:hMDMAEN
        rts
@queue: ldy     IU_QN
        jsr     IntroWord
        longa
        txa
        sta     .loword(IU_QUEUE),y
        shorta
        iu_byte
        sta     .loword(IU_QUEUE)+2,y
        jsr     IntroWord
        longa
        txa
        sta     .loword(IU_QUEUE)+4,y
        shorta
        jsr     IntroWord
        longa
        txa
        sta     .loword(IU_QUEUE)+6,y
        tya
        clc
        adc     #8
        sta     IU_QN
        shorta
        rts

; $90 vram, bytes (the screen is off)
IntroZero:
        jsr     IntroWord
        longa
        txa
        sta     f:hVMADDL
        shorta
        jsr     IntroWord
        longa
        txa
        sta     f:$004305
        lda     #.loword(IU_ZERO)
        sta     f:$004302
        lda     #$1809
        sta     f:$004300
        shorta
        lda     #^IU_ZERO
        sta     f:$004304
        lda     #$80
        sta     f:hVMAINC
        lda     #$01
        sta     f:hMDMAEN
        rts

; $82 register, value
IntroScroll:
        iu_byte
        asl
        xba
        lda     #0
        xba
        tay
        jsr     IntroWord
        longa
        txa
        sta     .loword(IU_SCROLL),y
        shorta
        lda     #1
        sta     IU_SCRON
        rts

; $83 table: the part's colours through it
IntroFade:
        iu_byte
        longa
        and     #$00ff
        asl5
        clc
        adc     #.loword(IU_Tables)
        sta     IU_T
        ldy     #0
        shorta
        lda     #^IU_Tables
        sta     IU_T+2
:       lda     [IU_T],y                ; the table for each of the three
        longa
        and     #$00ff
        pha
        phy
        tya
        asl
        tay
        lda     3,s
        sta     .loword(IU_R),y
        asl5
        sta     .loword(IU_G),y
        asl5
        sta     .loword(IU_B),y
        ply
        pla
        shorta
        iny
        cpy     #32
        bne     :-
        longa
        ldy     #510
@one:   lda     .loword(IU_BASE),y
        beq     @set
        sta     IU_T
        and     #$001f
        asl
        tax
        lda     .loword(IU_R),x
        sta     IU_T+2
        lda     IU_T
        lsr4
        and     #$003e
        tax
        lda     .loword(IU_G),x
        tsb     IU_T+2
        lda     IU_T+1
        lsr
        and     #$003e
        tax
        lda     .loword(IU_B),x
        ora     IU_T+2
@set:   sta     .loword(IU_OUT),y
        dey2
        bpl     @one
        shorta
        lda     #1
        sta     IU_PALON
        rts

; $84 first, n, colours: as they are
IntroColour:
        iu_byte
        jsr     IntroIndex
        iu_byte
        sta     IU_T+2
        longa
        tya
        asl
        tay
        shorta
:       jsr     IntroWord
        longa
        txa
        sta     .loword(IU_OUT),y
        shorta
        iny2
        dec     IU_T+2
        bne     :-
        lda     #1
        sta     IU_PALON
        rts

; $85 register, value
IntroReg:
        iu_byte
        xba
        lda     #$21
        xba
        tax
        iu_byte
        sta     f:$000000,x
        rts

; $86 brightness
IntroLight:
        iu_byte
        sta     IU_LIGHT
        asl
        lda     #0
        rol
        beq     :+                      ; off: at once
        sta     IU_BLANK
        lda     IU_LIGHT
        sta     f:hINIDISP
        rts
:       rts

; $87 song
IntroSong:
        iu_byte
        sta     f:$001d01
        lda     #$ff                    ; (from its beginning, playing or not)
        sta     f:$001d05
        lda     #$01
        sta     f:$001d00
        lda     #$08
        sta     f:$001d02
        lda     #$0f
        sta     f:$001d03
        jsl     ExecSound_ext
        rts

; $91 t: the song grows silent (t: how long * 16 + 8)
IntroSilence:
        iu_byte
        sta     f:$001d02
        lda     #IU_SONG
        sta     f:$001d01
        lda     #$01
        sta     f:$001d00
        lda     #$00
        sta     f:$001d03
        jsl     ExecSound_ext
        rts

; $88 sound
IntroSfx:
        iu_byte
        sta     f:$001d01
        lda     #$02
        sta     f:$001d00
        lda     #$0f
        sta     f:$001d02
        lda     #$88
        sta     f:$001d03
        jsl     ExecSound_ext
        rts

; $89 first, n: the last of these colours comes first (and is shown when the
;     fade command comes)
IntroTurn:
        iu_byte
        jsr     IntroIndex
        iu_byte
        dec
        sta     IU_T+2
        stz     IU_T+3
        longa
        tya
        clc
        adc     IU_T+2
        asl
        tay
        lda     .loword(IU_BASE),y
        pha
        ldx     IU_T+2
:       lda     .loword(IU_BASE)-2,y
        sta     .loword(IU_BASE),y
        dey2
        dex
        bne     :-
        pla
        sta     .loword(IU_BASE),y
        shorta
        rts

; $8a source, first, n (0: 256)
IntroPal:
        jsr     IntroWord
        stx     IU_T+4
        iu_byte
        sta     IU_T+6
        iu_byte
        jsr     IntroIndex
        iu_byte
        sta     IU_T+2
        longa
        tya
        asl
        tax
        ldy     #0
:       lda     [IU_T+4],y
        sta     .loword(IU_BASE),x
        inx2
        iny2
        shorta
        dec     IU_T+2
        longa
        bne     :-
        shorta
        rts

; $8b scale, h, v
IntroMode7:
        jsr     IntroWord
        stx     IU_M7A
        jsr     IntroWord
        stx     IU_M7H
        jsr     IntroWord
        stx     IU_M7V
        lda     #1
        sta     IU_M7ON
        rts

; $8c x: the stars (sprites from 8 on, priority 0, 16 x 16)
IntroStars:
        jsr     IntroWord
        longa
        txa
        clc
        adc     #.loword(-8)            ; (the SNES sees 8 pixels more at the left)
        sta     IU_T
        ldy     #8
        sty     IU_T+2                  ; the sprite's number
        ldx     #0
@one:   lda     f:IU_StarTable,x
        sec
        sbc     IU_T
        clc
        adc     #15
        and     #$01ff
        cmp     #271
        bcs     @no
        sbc     #14                     ; (carry clear: 15)
        sta     IU_T+4
        ldy     IU_T+2
        cpy     #128
        bcs     @no
        shorta
        lda     IU_T+5
        and     #1
        ora     #2
        sta     .loword(IU_HI),y
        longa
        inc     IU_T+2
        tya
        asl2
        tay
        lda     f:IU_StarTable+3,x
        sta     .loword(IU_OAM)+2,y
        shorta
        lda     IU_T+4
        sta     .loword(IU_OAM),y
        lda     f:IU_StarTable+2,x
        sta     .loword(IU_OAM)+1,y
        longa
@no:    txa
        clc
        adc     #5
        tax
        cpx     #IU_STARS * 5
        bne     @one
        ldy     IU_T+2                  ; the others: off
        tya
        asl2
        tax
        shorta
        lda     #128
        sec
        sbc     IU_T+2
        sta     IU_T+2
        beq     :+
        jmp     IntroHide2
:       lda     #1
        sta     IU_OAMON
        rts

; $8d list (0: none): channels 1..
IntroHdma:
        jsr     IntroWord
        stx     IU_T+4
        iu_byte
        sta     IU_T+6
        lda     #0
        sta     f:hHDMAEN
        lda     IU_T+6
        beq     @done
        ldx     #$4310
        ldy     #0
        stz     IU_T+2
@one:   lda     [IU_T+4],y
        cmp     #$ff
        beq     @go
        sta     f:$000000,x
        iny
        lda     [IU_T+4],y
        sta     f:$000001,x
        iny
        longa
        lda     [IU_T+4],y
        sta     f:$000002,x
        shorta
        iny2
        lda     [IU_T+4],y
        sta     f:$000004,x
        iny
        longa
        txa
        clc
        adc     #$0010
        tax
        shorta
        lda     IU_T+2
        sec
        rol
        sta     IU_T+2
        bra     @one
@go:    lda     IU_T+2                  ; (channel 0: the pictures)
        asl
        sta     f:hHDMAEN
@done:  rts

; [ in the vertical blank ]
IntroSend:
        lda     IU_OAMON
        beq     @pal
        stz     IU_OAMON
        lda     #0
        sta     f:hOAMADDL
        sta     f:hOAMADDH
        longa
        lda     #$0400
        sta     f:$004300
        lda     #.loword(IU_OAM)
        sta     f:$004302
        lda     #544
        sta     f:$004305
        shorta
        lda     #^IU_OAM
        sta     f:$004304
        lda     #$01
        sta     f:hMDMAEN
@pal:   lda     IU_PALON
        beq     @queue
        stz     IU_PALON
        lda     #0
        sta     f:hCGADD
        longa
        lda     #$2200
        sta     f:$004300
        lda     #.loword(IU_OUT)
        sta     f:$004302
        lda     #512
        sta     f:$004305
        shorta
        lda     #^IU_OUT
        sta     f:$004304
        lda     #$01
        sta     f:hMDMAEN
@queue: ldy     #0
        cpy     IU_QN
        beq     @scroll
        lda     #$80
        sta     f:hVMAINC
        longa
@one:   lda     .loword(IU_QUEUE),y
        sta     f:$004302
        lda     .loword(IU_QUEUE)+4,y
        bmi     @high
        sta     f:hVMADDL
        lda     #$1801
@kind:  sta     f:$004300
        lda     .loword(IU_QUEUE)+6,y
        sta     f:$004305
        shorta
        lda     .loword(IU_QUEUE)+2,y
        sta     f:$004304
        lda     #$01
        sta     f:hMDMAEN
        longa
        tya
        clc
        adc     #8
        tay
        cpy     IU_QN
        bne     @one
        stz     IU_QN
        shorta
        bra     @scroll
        .a16
@high:  and     #$7fff                  ; one byte of each word
        sta     f:hVMADDL
        lda     #$1900
        bra     @kind
        .a8
@scroll:
        lda     IU_SCRON
        beq     @m7
        stz     IU_SCRON
        ldx     #0
        ldy     #0
:       lda     .loword(IU_SCROLL),y
        sta     f:$00210d,x
        iny
        lda     .loword(IU_SCROLL),y
        sta     f:$00210d,x
        iny
        inx
        cpx     #6
        bne     :-
@m7:    lda     IU_M7ON
        beq     @light
        stz     IU_M7ON
        lda     IU_M7A
        sta     f:hM7A
        lda     IU_M7A+1
        sta     f:hM7A
        lda     IU_M7A
        sta     f:hM7D
        lda     IU_M7A+1
        sta     f:hM7D
        lda     IU_M7H
        sta     f:hBG1HOFS
        lda     IU_M7H+1
        sta     f:hBG1HOFS
        lda     IU_M7V
        sta     f:hBG1VOFS
        lda     IU_M7V+1
        sta     f:hBG1VOFS
@light: lda     IU_LIGHT
        sta     f:hINIDISP
        bmi     :+
        stz     IU_BLANK
:       rts

; [ the sprites' high bits, four in a byte ]
IntroHigh:
        lda     IU_OAMON
        beq     @done
        ldx     #0
        txy
@one:   lda     .loword(IU_HI)+3,x
        asl2
        ora     .loword(IU_HI)+2,x
        asl2
        ora     .loword(IU_HI)+1,x
        asl2
        ora     .loword(IU_HI),x
        sta     .loword(IU_OAM)+512,y
        inx4
        iny
        cpy     #32
        bne     @one
@done:  rts

; [ z clear: a button went down ]
IntroKeys:
        lda     f:hHVBJOY
        and     #$01
        bne     IntroKeys
        longa
        lda     f:hSTDCNTRL1L
        tax
        eor     IU_KEYS
        stx     IU_KEYS
        and     IU_KEYS
        and     #$f0f0                  ; (not the pad)
        shorta
        beq     :+
        lda     #1
        rts
:       lda     #0
        rts

.include "intro_u.inc"                  ; tools/gba_intro.py (build/gba)
