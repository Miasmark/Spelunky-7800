;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; The level generator's test cart: the fixed bank. Reset puts the seed and the
; level where the generator (bank 5, src/gen.asm) takes them, runs it with DMA
; off, and waits; tools/gencmp.py reads the CPU's bank RAM through MAME's Lua.
; The generator's equates come first (tools/gencmp.py), then GSEEDn, GLEV.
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
    LDA #GSEQ1                ; EQF2 (SPL_EQUIP: madeUdjatEye's bit 4)
    STA GEQF2
    LDA #GSCRM                ; the crime (SPL_CRIME: a wanted poster in a shop)
    STA GCRIME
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
