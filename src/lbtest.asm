;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; The level builder's test cart: the fixed bank. As the generator's test cart
; (src/gentest.asm), then the builder (bank 6, src/levelbuild.asm) on the
; generator's output; tools/lbcmp.py reads both chips' bank RAM through MAME's Lua.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
INPTCTRL   = $01
CTRL       = $3C
OFFSET     = $38
BANKSEL    = $8000
GEN        = $8000

    .org $C000
reset:
    SEI
    CLD
    LDX #$FF
    TXS
    LDA #$17
    STA INPTCTRL
    LDA #$60                  ; DMA off
    STA CTRL
    LDA #0
    STA OFFSET
    STA GDONE
    LDA #5                    ; the generator's bank
    STA BANKSEL
    LDA #GSEED0
    STA XS0
    LDA #GSEED1
    STA XS1
    LDA #GSEED2
    STA XS2
    LDA #GSEED3
    STA XS3
    LDA #GLEV
    STA GLEVEL
    LDA #GNOD                 ; noDarkLevel (true at a game's start: scrClearGlobals)
    STA GNODARK
    JSR GEN
    LDA #6                    ; the builder's bank
    STA BANKSEL
    JSR GEN
done:
    JMP done
nmi:
    RTI
irq:                          ; BRK: a part not ported yet was reached
    LDA #$EE
    STA GDONE
    JMP done

code_end:
    .res $FFF8-code_end,$FF
    .byte $FF,$C7
    .word nmi,reset,irq
