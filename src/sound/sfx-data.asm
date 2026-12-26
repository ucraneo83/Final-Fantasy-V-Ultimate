
; +-------------------------------------------------------------------------+
; |                                                                         |
; |                             FINAL FANTASY V                             |
; |                                                                         |
; +-------------------------------------------------------------------------+
; | file: sound/sfx-data.asm                                                |
; |                                                                         |
; | description: sound effects data                                         |
; +-------------------------------------------------------------------------+

; c4/1e3f
SfxBRR:
.if ULTIMATE
; the sounds' waves, then the scripts of two sounds of Advance's: the songs'
; instruments go after this block, wherever it ends (InitSound)
        .word   $010e + SfxU_end - SfxU
        .incbin "sfx_brr.dat", 2
        .include "sfx_u.inc"
.else
        .incbin "sfx_brr.dat"
.endif

; ---------------------------------------------------------------------------

; c4/1f4f
SfxLoopStart:
        spc_block
        .word $4800,$4800
        .word $4824,$4824
        .word $4848,$4848
        .word $486c,$4887
        .word $48ab,$48c6
        .word $48d8,$48d8
        .word $48ea,$48ea
        .word $48fc,$48fc
        end_spc_block

; c4/1f71
SfxADSR:
        spc_block
        make_adsr 15,7,7,0
        make_adsr 15,7,7,0
        make_adsr 15,7,7,0
        make_adsr 15,7,7,0
        make_adsr 15,7,7,0
        make_adsr 15,7,7,0
        make_adsr 15,7,7,0
        make_adsr 15,7,7,0
        end_spc_block

; c4/1f83
SfxFreqMult:
        spc_block
        .byte $e0,$a0
        .byte $e0,$a0
        .byte $e0,$a0
        .byte $e0,$a0
        .byte $00,$00
        .byte $e0,$a0
        .byte $e0,$a0
        .byte $e0,$a0
        end_spc_block

; ---------------------------------------------------------------------------

; c4/1f95
SfxScript:
.if ULTIMATE
        .incbin "sfx_script.dat", 0, 2 + 4 * $b4
        .word   SfxU_ptr + SfxU_golem1 - SfxU, SfxU_ptr + SfxU_golem2 - SfxU
        .incbin "sfx_script.dat", 2 + 4 * $b5, 4 * ($bc - $b5)
        .word   SfxU_ptr + SfxU_ifrit1 - SfxU, SfxU_ptr + SfxU_ifrit2 - SfxU
        .incbin "sfx_script.dat", 2 + 4 * $bd
.else
        .incbin "sfx_script.dat"
.endif

; ---------------------------------------------------------------------------
