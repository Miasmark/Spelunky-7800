; --- MU: POKEY music (a7800-toolkit pokeymusic.py) -------------------
; 2 song(s), 4 voice(s) on channel(s) 1,2,3,4, 70 pattern(s) of 699 bytes in all
; State: MU_P/MU_T ($9D-$9F) in zero page, 50 bytes from $2100.
MU_P = $9D
MU_T = $9F
MU_PL = $2100
MU_PH = $2104
MU_OL = $2108
MU_OH = $210C
MU_OI = $2110
MU_WT = $2114
MU_FQ = $2118
MU_IN = $211C
MU_EI = $2120
MU_VL = $2124
MU_GT = $2128
MU_ACCL = $212C
MU_ACCH = $212D
MU_TPL = $212E
MU_TPH = $212F
MU_ON = $2130
MU_MUTE = $2131
MU_AUDF = $2132
MU_AUDC = $2133
MU_NV = 4

; MU_START: A = the song. Starts it from the top on the next MU_TICK.
MU_START:
    TAX
    LDA MU_TEMPO_L,X
    STA MU_TPL
    LDA MU_TEMPO_H,X
    STA MU_TPH
    LDA #$FF                  ; so the first frame falls on a row
    STA MU_ACCL
    STA MU_ACCH
    LDY MU_SBASE,X
    LDX #0
ms_voice:
    LDA MU_SORD_L,Y
    STA MU_OL,X
    LDA MU_SORD_H,Y
    STA MU_OH,X
    LDA MU_SINST,Y
    STA MU_IN,X
    LDA #$FF                  ; before the first pattern
    STA MU_OI,X
    LDA #<MU_END              ; an empty pattern: the first row moves on
    STA MU_PL,X
    LDA #>MU_END
    STA MU_PH,X
    LDA #1
    STA MU_WT,X
    LDA #0
    STA MU_GT,X
    STA MU_VL,X
    STA MU_FQ,X
    INY
    INX
    CPX #4
    BNE ms_voice
    LDA #1
    STA MU_ON
    RTS

; MU_STOP: stops, and silences the channels it is not lending out.
MU_STOP:
    LDA #0
    STA MU_ON
    LDX #3
mt_voice:
    LDA MU_MUTE
    AND MU_BIT,X
    BNE mt_next
    LDY MU_CHAN,X
    LDA #0
    STA MU_AUDC,Y
mt_next:
    DEX
    BPL mt_voice
    RTS

; MU_TICK: once a frame.
MU_TICK:
    LDA MU_ON
    BNE mk_on
    RTS
mk_on:
    CLC                       ; the tempo: a 16-bit fraction of a row a frame
    LDA MU_ACCL
    ADC MU_TPL
    STA MU_ACCL
    LDA MU_ACCH
    ADC MU_TPH
    STA MU_ACCH
    BCC mk_frame
    LDX #3                 ; a row: each voice counts down its event
mk_row:
    DEC MU_WT,X
    BNE mk_rnext
    JSR MU_EVENT
mk_rnext:
    DEX
    BPL mk_row
mk_frame:
    LDX #3                 ; every frame: the envelopes, then the registers
mk_voice:
    LDA MU_GT,X
    BEQ mk_quiet
    LDY MU_EI,X
    LDA MU_ENV,Y
    CMP #$FF                  ; the envelope's end: hold the last volume
    BEQ mk_out
    STA MU_VL,X
    INC MU_EI,X
    JMP mk_out
mk_quiet:
    LDA #0
    STA MU_VL,X
mk_out:
    LDA MU_MUTE               ; lent to a sound effect: leave the channel alone
    AND MU_BIT,X
    BNE mk_vnext
    LDY MU_IN,X
    LDA MU_DIST,Y
    ORA MU_VL,X
    LDY MU_CHAN,X
    STA MU_AUDC,Y
    LDA MU_FQ,X
    STA MU_AUDF,Y
mk_vnext:
    DEX
    BPL mk_voice
    RTS

; MU_EVENT: X = the voice. Its next event, from its pattern (and order list).
MU_EVENT:
    LDA MU_PL,X
    STA MU_P
    LDA MU_PH,X
    STA MU_P+1
    LDY #0
ev_read:
    LDA (MU_P),Y
    INY
    CMP #$FF
    BEQ ev_next
    CMP #$80
    BCS ev_rest
    CMP #$40
    BCS ev_tie
    ADC #1                    ; a note (carry clear): its rows, its AUDF
    STA MU_WT,X
    LDA (MU_P),Y
    INY
    STA MU_FQ,X
    STY MU_T
    LDY MU_IN,X
    LDA MU_ENVS,Y             ; the envelope from its start
    STA MU_EI,X
    LDA #1
    STA MU_GT,X
    LDY MU_T
    JMP ev_done
ev_tie:
    AND #$3F                  ; the note goes on
    STA MU_WT,X
    INC MU_WT,X
    JMP ev_done
ev_rest:
    AND #$3F
    STA MU_WT,X
    INC MU_WT,X
    LDA #0
    STA MU_GT,X
ev_done:
    TYA                       ; past the event
    CLC
    ADC MU_P
    STA MU_PL,X
    LDA MU_P+1
    ADC #0
    STA MU_PH,X
    RTS
ev_next:
    LDA MU_OL,X               ; the next pattern in the voice's order list
    STA MU_P
    LDA MU_OH,X
    STA MU_P+1
    INC MU_OI,X
    LDY MU_OI,X
    LDA (MU_P),Y
    CMP #$FF
    BNE ev_pattern
    INY                       ; the end: back to the loop point
    LDA (MU_P),Y
    STA MU_OI,X
    TAY
    LDA (MU_P),Y
ev_pattern:
    TAY
    LDA MU_PAT_L,Y
    STA MU_P
    STA MU_PL,X
    LDA MU_PAT_H,Y
    STA MU_P+1
    STA MU_PH,X
    LDY #0
    JMP ev_read

MU_TEMPO_L:
    .byte $8E,$D2
MU_TEMPO_H:
    .byte $23,$27
MU_SBASE:
    .byte $00,$04
MU_SORD_L:
    .byte <MU_O0_0,<MU_O0_1,<MU_O0_2,<MU_O0_3
    .byte <MU_O1_0,<MU_O1_1,<MU_O1_2,<MU_O1_3
MU_SORD_H:
    .byte >MU_O0_0,>MU_O0_1,>MU_O0_2,>MU_O0_3
    .byte >MU_O1_0,>MU_O1_1,>MU_O1_2,>MU_O1_3
MU_SINST:
    .byte $01,$03,$00,$00,$01,$05,$04,$02
MU_CHAN:
    .byte $00,$02,$04,$06
MU_BIT:
    .byte $01,$02,$04,$08
MU_DIST:
    .byte $C0,$A0,$A0,$A0,$A0,$A0
MU_ENVS:
    .byte $00,$05,$0D,$16,$1C,$26
MU_ENV:
    .byte $0A,$09,$08,$07,$FF,$0A,$09,$08,$07,$06,$06,$05,$FF,$02,$03,$04
    .byte $05,$05,$06,$06,$06,$FF,$07,$06,$05,$05,$04,$FF,$06,$06,$05,$05
    .byte $05,$04,$04,$04,$03,$FF,$07,$08,$08,$07,$07,$06,$06,$06,$05,$05
    .byte $05,$05,$FF
MU_PAT_L:
    .byte <MU_PT0,<MU_PT1,<MU_PT2,<MU_PT3,<MU_PT4,<MU_PT5,<MU_PT6,<MU_PT7
    .byte <MU_PT8,<MU_PT9,<MU_PT10,<MU_PT11,<MU_PT12,<MU_PT13,<MU_PT14,<MU_PT15
    .byte <MU_PT16,<MU_PT17,<MU_PT18,<MU_PT19,<MU_PT20,<MU_PT21,<MU_PT22,<MU_PT23
    .byte <MU_PT24,<MU_PT25,<MU_PT26,<MU_PT27,<MU_PT28,<MU_PT29,<MU_PT30,<MU_PT31
    .byte <MU_PT32,<MU_PT33,<MU_PT34,<MU_PT35,<MU_PT36,<MU_PT37,<MU_PT38,<MU_PT39
    .byte <MU_PT40,<MU_PT41,<MU_PT42,<MU_PT43,<MU_PT44,<MU_PT45,<MU_PT46,<MU_PT47
    .byte <MU_PT48,<MU_PT49,<MU_PT50,<MU_PT51,<MU_PT52,<MU_PT53,<MU_PT54,<MU_PT55
    .byte <MU_PT56,<MU_PT57,<MU_PT58,<MU_PT59,<MU_PT60,<MU_PT61,<MU_PT62,<MU_PT63
    .byte <MU_PT64,<MU_PT65,<MU_PT66,<MU_PT67,<MU_PT68,<MU_PT69
MU_PAT_H:
    .byte >MU_PT0,>MU_PT1,>MU_PT2,>MU_PT3,>MU_PT4,>MU_PT5,>MU_PT6,>MU_PT7
    .byte >MU_PT8,>MU_PT9,>MU_PT10,>MU_PT11,>MU_PT12,>MU_PT13,>MU_PT14,>MU_PT15
    .byte >MU_PT16,>MU_PT17,>MU_PT18,>MU_PT19,>MU_PT20,>MU_PT21,>MU_PT22,>MU_PT23
    .byte >MU_PT24,>MU_PT25,>MU_PT26,>MU_PT27,>MU_PT28,>MU_PT29,>MU_PT30,>MU_PT31
    .byte >MU_PT32,>MU_PT33,>MU_PT34,>MU_PT35,>MU_PT36,>MU_PT37,>MU_PT38,>MU_PT39
    .byte >MU_PT40,>MU_PT41,>MU_PT42,>MU_PT43,>MU_PT44,>MU_PT45,>MU_PT46,>MU_PT47
    .byte >MU_PT48,>MU_PT49,>MU_PT50,>MU_PT51,>MU_PT52,>MU_PT53,>MU_PT54,>MU_PT55
    .byte >MU_PT56,>MU_PT57,>MU_PT58,>MU_PT59,>MU_PT60,>MU_PT61,>MU_PT62,>MU_PT63
    .byte >MU_PT64,>MU_PT65,>MU_PT66,>MU_PT67,>MU_PT68,>MU_PT69
MU_END:
    .byte $FF
MU_O0_0:                 ; cave, channel 1
    .byte $01,$02,$03,$04,$01,$05,$06,$07,$08,$09,$0A,$0B,$08,$09,$0A,$0B,$0C,$0D,$0E,$0F,$10,$11,$12,$13,$01,$02,$03,$04,$01,$05,$06,$07,$08,$09,$0A,$0B,$08,$09,$0A,$0B,$0C,$0D,$0E,$0F,$10,$11,$12,$13,$FF,$00
MU_O0_1:                 ; cave, channel 2
    .byte $14,$15,$16,$17,$14,$15,$16,$17,$18,$18,$18,$18,$18,$18,$18,$18,$19,$1A,$1B,$1C,$1D,$1E,$1F,$20,$14,$15,$16,$17,$14,$15,$16,$17,$18,$18,$18,$18,$18,$18,$18,$18,$19,$1A,$1B,$1C,$1D,$1E,$1F,$20,$FF,$00
MU_O0_2:                 ; cave, channel 3
    .byte $21,$22,$23,$24,$21,$22,$23,$25,$26,$27,$28,$29,$26,$27,$28,$29,$2A,$2B,$2C,$2D,$2A,$2B,$2C,$2D,$21,$22,$23,$24,$21,$22,$23,$25,$26,$27,$28,$29,$26,$27,$28,$29,$2A,$2B,$2C,$2D,$2A,$2B,$2C,$2D,$FF,$00
MU_O0_3:                 ; cave, channel 4
    .byte $00,$FF,$00
MU_O1_0:                 ; title, channel 1
    .byte $18,$18,$18,$2E,$2F,$30,$31,$32,$33,$34,$35,$36,$2F,$30,$31,$32,$33,$34,$35,$36,$33,$34,$35,$36,$FF,$00
MU_O1_1:                 ; title, channel 2
    .byte $37,$38,$37,$38,$37,$38,$37,$38,$38,$37,$39,$3A,$37,$38,$37,$38,$38,$37,$39,$3A,$38,$37,$39,$3A,$FF,$00
MU_O1_2:                 ; title, channel 3
    .byte $3B,$3C,$3B,$3C,$3B,$3C,$3B,$3C,$3C,$3D,$3E,$3F,$3B,$3C,$3B,$3C,$3C,$3D,$3E,$3F,$3C,$3D,$40,$3F,$FF,$00
MU_O1_3:                 ; title, channel 4
    .byte $41,$42,$41,$42,$41,$42,$41,$42,$42,$43,$44,$45,$41,$42,$41,$42,$42,$43,$44,$45,$42,$43,$44,$45,$FF,$00
MU_PT0:
    .byte $BF,$FF
MU_PT1:
    .byte $81,$01,$2A,$01,$23,$01,$2A,$02,$1C,$02,$1F,$01,$23,$FF
MU_PT2:
    .byte $00,$25,$00,$23,$00,$1F,$02,$17,$01,$1F,$01,$23,$01,$25,$01,$2A
    .byte $01,$2F,$FF
MU_PT3:
    .byte $81,$01,$32,$01,$2A,$01,$32,$01,$1F,$01,$23,$01,$25,$01,$2A,$FF
MU_PT4:
    .byte $81,$01,$35,$01,$2A,$01,$23,$01,$2F,$01,$40,$01,$1F,$01,$25,$FF
MU_PT5:
    .byte $00,$25,$00,$23,$00,$1F,$02,$17,$01,$1F,$01,$12,$01,$15,$01,$17
    .byte $01,$12,$FF
MU_PT6:
    .byte $02,$15,$02,$19,$02,$1F,$02,$2A,$01,$1F,$01,$19,$FF
MU_PT7:
    .byte $01,$15,$01,$17,$01,$1A,$01,$23,$01,$25,$01,$2A,$01,$2F,$01,$25
    .byte $FF
MU_PT8:
    .byte $81,$01,$AC,$83,$00,$AC,$01,$99,$01,$90,$82,$FF
MU_PT9:
    .byte $81,$01,$C1,$83,$00,$C1,$00,$C1,$00,$AC,$01,$99,$82,$FF
MU_PT10:
    .byte $81,$01,$CC,$83,$00,$CC,$00,$CC,$00,$C1,$00,$AC,$03,$E6,$FF
MU_PT11:
    .byte $81,$01,$E6,$83,$00,$E6,$00,$E6,$81,$03,$E6,$FF
MU_PT12:
    .byte $0B,$40,$03,$4C,$FF
MU_PT13:
    .byte $0B,$55,$03,$55,$FF
MU_PT14:
    .byte $0B,$5B,$01,$40,$01,$32,$FF
MU_PT15:
    .byte $03,$32,$03,$39,$03,$2A,$03,$32,$FF
MU_PT16:
    .byte $0A,$25,$80,$00,$25,$00,$32,$00,$4C,$00,$25,$FF
MU_PT17:
    .byte $05,$2A,$01,$39,$07,$21,$FF
MU_PT18:
    .byte $02,$25,$02,$32,$02,$40,$03,$4C,$82,$FF
MU_PT19:
    .byte $02,$55,$02,$4C,$02,$44,$86,$FF
MU_PT20:
    .byte $01,$48,$81,$01,$48,$81,$01,$48,$81,$01,$48,$81,$FF
MU_PT21:
    .byte $01,$4C,$81,$01,$4C,$81,$01,$60,$81,$01,$60,$81,$FF
MU_PT22:
    .byte $01,$66,$81,$01,$55,$81,$01,$40,$81,$01,$32,$81,$FF
MU_PT23:
    .byte $01,$6C,$81,$01,$55,$81,$01,$60,$81,$01,$4C,$81,$FF
MU_PT24:
    .byte $8F,$FF
MU_PT25:
    .byte $0B,$32,$03,$32,$FF
MU_PT26:
    .byte $0B,$39,$03,$39,$FF
MU_PT27:
    .byte $07,$40,$07,$32,$FF
MU_PT28:
    .byte $07,$2A,$07,$21,$FF
MU_PT29:
    .byte $0B,$1F,$83,$FF
MU_PT30:
    .byte $03,$21,$03,$1F,$07,$1C,$FF
MU_PT31:
    .byte $07,$1F,$07,$25,$FF
MU_PT32:
    .byte $02,$2A,$84,$02,$21,$84,$FF
MU_PT33:
    .byte $01,$2D,$83,$01,$2D,$83,$03,$2D,$FF
MU_PT34:
    .byte $01,$33,$83,$01,$33,$83,$03,$33,$FF
MU_PT35:
    .byte $01,$37,$83,$01,$37,$83,$03,$37,$FF
MU_PT36:
    .byte $01,$39,$83,$01,$39,$83,$03,$33,$FF
MU_PT37:
    .byte $01,$39,$83,$01,$33,$83,$03,$33,$FF
MU_PT38:
    .byte $02,$5B,$82,$02,$5B,$82,$00,$5B,$00,$51,$00,$4C,$00,$5B,$FF
MU_PT39:
    .byte $02,$66,$82,$02,$66,$82,$00,$43,$00,$51,$00,$4C,$00,$55,$FF
MU_PT40:
    .byte $02,$6C,$80,$01,$43,$01,$6C,$87,$FF
MU_PT41:
    .byte $01,$73,$83,$00,$73,$01,$66,$82,$03,$3C,$FF
MU_PT42:
    .byte $01,$51,$83,$01,$51,$83,$03,$51,$FF
MU_PT43:
    .byte $01,$5B,$83,$01,$5B,$83,$03,$3C,$FF
MU_PT44:
    .byte $01,$61,$83,$01,$61,$83,$03,$3C,$FF
MU_PT45:
    .byte $01,$66,$83,$00,$66,$01,$5B,$82,$03,$37,$FF
MU_PT46:
    .byte $8B,$00,$48,$00,$39,$00,$2F,$00,$2A,$FF
MU_PT47:
    .byte $05,$25,$05,$2A,$03,$1F,$FF
MU_PT48:
    .byte $05,$2F,$05,$32,$03,$25,$FF
MU_PT49:
    .byte $05,$39,$05,$32,$03,$2F,$FF
MU_PT50:
    .byte $05,$2A,$05,$1F,$03,$25,$FF
MU_PT51:
    .byte $05,$2F,$05,$2A,$03,$25,$FF
MU_PT52:
    .byte $05,$2A,$05,$2F,$03,$32,$FF
MU_PT53:
    .byte $07,$39,$07,$39,$FF
MU_PT54:
    .byte $0F,$39,$FF
MU_PT55:
    .byte $01,$32,$01,$2F,$01,$32,$01,$2F,$01,$32,$01,$2F,$01,$32,$01,$2F
    .byte $FF
MU_PT56:
    .byte $01,$40,$01,$39,$01,$40,$01,$39,$01,$40,$01,$39,$01,$40,$01,$39
    .byte $FF
MU_PT57:
    .byte $01,$32,$01,$2D,$01,$32,$01,$2D,$01,$32,$01,$2D,$01,$32,$01,$2D
    .byte $FF
MU_PT58:
    .byte $01,$2A,$01,$2D,$01,$2A,$01,$2D,$01,$2A,$01,$2D,$01,$2A,$01,$2D
    .byte $FF
MU_PT59:
    .byte $81,$01,$66,$01,$60,$01,$4C,$01,$39,$01,$32,$01,$2F,$01,$25,$FF
MU_PT60:
    .byte $81,$01,$80,$01,$72,$01,$60,$01,$48,$01,$40,$01,$39,$01,$2F,$FF
MU_PT61:
    .byte $81,$01,$72,$01,$66,$01,$55,$01,$40,$01,$39,$03,$32,$FF
MU_PT62:
    .byte $41,$01,$66,$01,$5B,$01,$4C,$01,$39,$01,$32,$01,$2D,$01,$25,$FF
MU_PT63:
    .byte $01,$1C,$01,$25,$01,$2D,$01,$32,$01,$39,$01,$4C,$01,$5B,$01,$66
    .byte $FF
MU_PT64:
    .byte $81,$01,$66,$01,$5B,$01,$4C,$01,$39,$01,$32,$01,$2D,$01,$25,$FF
MU_PT65:
    .byte $0F,$60,$FF
MU_PT66:
    .byte $0F,$72,$FF
MU_PT67:
    .byte $0F,$66,$FF
MU_PT68:
    .byte $0F,$5B,$FF
MU_PT69:
    .byte $4F,$FF
