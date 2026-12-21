; ==========================================================================
; The transition room (G3-9b; bank 0, after src/ghost.asm): oTransition, between levels.
; Entered from the level's end (lv_after: the exit's animation over, the next level's
; number in GLV); the next level starts when it returns. Its own screen, like the title's:
; no DLIs, 320A text in the font at $D000 (24 rows of 8 lines in the safe area; the
; original's y = 32 + 8 * row). The original's room (320 x 240): its y 32-224 is the 192
; lines shown. Not yet (build/team/g3/w4plan.md): the icons (3), the room's bricks, the
; walking player, the damsel's kiss (4).
;
; oTransition: alarm[1] at 30 steps drawLoot -2 -> -1 -> 0 (then 1 if hurried); alarm[0]
; from 10, every 3 steps (1 hurried), an icon: the loot first (each counter taken down
; by one: gold, emeralds, sapphires, rubies, nuggets, goldbar, goldbars, bigemeralds,
; bigsapphires, bigrubies, xdamsels, scarabs, idols), drawPosX from 100 + 4 an icon (past
; 272: 100, drawPosY + 2: 83, 85, 87, 83); then drawLoot 1 and the kills (bats, snakes,
; spiders, skeletons, cavemen, giantspiders, damselsKilled, shopkeepers) from 96, 91, + 8
; (past 232: 96, + 2: 91, 93, 95, 91); none left: drawLoot 2, alarm[0] stops. At drawLoot
; 2 moneyCount climbs to xmoney by 100 a step (at once hurried). Either button (attack,
; start): with drawLoot 2 and moneyCount at xmoney the next level, else it hurries.
; ==========================================================================
TNDLL      = $1800            ; the room's DLL, an empty list, the rows' lists (the game's
TNBLANK    = $1880            ;   list RAM: free between levels; sh_clear clears it after)
TNLS       = $1890            ; (6 lists of 7 bytes: a header, then the end)
TNTX       = $1900            ; the rows' glyph codes: 6 rows of 32 (31 shown)
TNROWS     = 6
TNDL       = $2160            ; drawLoot (signed: -2 .. 2)
TNA0       = $2161            ; alarm[0], alarm[1] (0: off)
TNA1       = $2162
TNPXL      = $2163            ; drawPosX
TNPXH      = $2164
TNPY       = $2165            ; drawPosY
TNIL       = $2166            ; isLoot, isKills
TNIK       = $2167
TNHU       = $2168            ; hurryup
TNM0       = $2169            ; moneyCount: six BCD digits, low byte first
TNM1       = $216A
TNM2       = $216B
TNPRV      = $216C            ; the buttons at the step before (bit 7)
TNGO       = $216D            ; the next level now
TNSTP      = $216E            ; the room's steps (the harness's tap: written at each end)
TNSPR      = $216F            ; the newest icon's kind (a counter's number + 1; 0 none)
TNIX       = $2170            ; ... its x (low; x - 96 fits a byte), y
TNIY       = $2171
TNT0       = $2172            ; (temporaries)
TNT1       = $2173
TNT2       = $2174

tn_run:
    JSR snd_quiet             ; stopAllMusic
    LDA #$60                  ; DMA off while the lists are made
    STA CTRL
    LDX #TNDLLN-1             ; the DLL and the rows' lists, from their images
tnr_d:
    LDA TNDLLI,X
    STA TNDLL,X
    DEX
    BPL tnr_d
    LDX #41                   ; (6 * 7 - 1)
tnr_l:
    LDA TNLSI,X
    STA TNLS,X
    DEX
    BPL tnr_l
    LDA #0
    STA TNBLANK
    STA TNBLANK+1
    LDX #191                  ; the rows blank (6 * 32 - 1)
tnr_t:
    STA TNTX,X
    DEX
    CPX #$FF
    BNE tnr_t
    STA BACKGRND              ; black; palette 0 white, palette 1 yellow (320A: every
    LDA #MSGWH                ;   colour of a palette alike)
    STA $21
    STA $22
    STA $23
    LDA #MSGYE
    STA $25
    STA $26
    STA $27
    LDA #$D0
    STA CHBASE
    LDA #>TNDLL
    STA DPPH
    LDA #<TNDLL
    STA DPPL
    LDA #$FE                  ; oTransition's create
    STA TNDL
    LDA #10
    STA TNA0
    LDA #30
    STA TNA1
    LDA #100
    STA TNPXL
    LDA #0
    STA TNPXH
    STA TNIL
    STA TNIK
    STA TNHU
    STA TNM0
    STA TNM1
    STA TNM2
    STA TNGO
    STA TNSTP
    STA TNSPR
    LDA #83
    STA TNPY
    LDA INPT0                 ; (a button held from the level: not pressed)
    ORA INPT1
    AND #$80
    STA TNPRV
    JSR tn_draw
tnr_v1:                       ; DMA on at a vertical blank
    BIT MSTAT
    BMI tnr_v1
tnr_v2:
    BIT MSTAT
    BPL tnr_v2
    LDA #$43                  ; DMA on, one-byte characters, 320A
    STA CTRL
tnr_s:                        ; a step every two frames
    JSR tn_frame
    JSR tn_frame
    JSR tn_step
    LDA TNGO
    BEQ tnr_s
    LDA #$60                  ; DMA off: the next level's load
    STA CTRL
    RTS

tn_frame:
    BIT MSTAT
    BMI tn_frame
tnf_v:
    BIT MSTAT
    BPL tnf_v
    RTS

; ---- a step: the alarms (0, then 1), the step event, the draw ----
tn_step:
    INC TIMEL                 ; (oGame.time: the harness's clock, its script's keys)
    BNE tns_t
    INC TIMEH
tns_t:
    LDA TNA0
    BEQ tns_a1
    DEC TNA0
    BNE tns_a1
    JSR tn_al0
tns_a1:
    LDA TNA1
    BEQ tns_b
    DEC TNA1
    BNE tns_b
    JSR tn_al1
tns_b:
    LDA INPT0                 ; either button pressed (two-button mode: bit 7 set held)
    ORA INPT1
    AND #$80
    STA TNT0
    LDA TNPRV
    EOR #$80
    AND TNT0
    LDX TNT0
    STX TNPRV
    TAX
    BEQ tns_m
    LDA TNDL                  ; drawLoot 2, the money counted: the next level
    CMP #2
    BNE tns_hu
    JSR tn_mceq
    BNE tns_hu
    LDA #1
    STA TNGO
    BNE tns_m
tns_hu:
    LDA #1                    ; else hurry
    STA TNHU
tns_m:
    LDA TNDL                  ; drawLoot 2: moneyCount toward xmoney
    CMP #2
    BNE tns_d
    JSR tn_mceq
    BEQ tns_d
    LDA TNHU
    BNE tns_all
    SED                       ; xmoney - moneyCount over 100: 100 more
    SEC
    LDA XMON0
    SBC TNM0
    STA TNT0
    LDA XMON1
    SBC TNM1
    STA TNT1
    LDA XMON2
    SBC TNM2
    CLD
    BNE tns_100
    LDA TNT1
    CMP #2
    BCS tns_100
    CMP #1
    BNE tns_all
    LDA TNT0
    BEQ tns_all
tns_100:
    SED
    CLC
    LDA TNM1
    ADC #1
    STA TNM1
    LDA TNM2
    ADC #0
    STA TNM2
    CLD
    JMP tns_d
tns_all:
    LDA XMON0                 ; else all of it
    STA TNM0
    LDA XMON1
    STA TNM1
    LDA XMON2
    STA TNM2
tns_d:
    JSR tn_draw
    LDX TNSTP                 ; (one write: a write tap sees INC's first, unchanged)
    INX
    STX TNSTP
    RTS

; ---- moneyCount = xmoney: Z set ----
tn_mceq:
    LDA TNM0
    CMP XMON0
    BNE tnq_r
    LDA TNM1
    CMP XMON1
    BNE tnq_r
    LDA TNM2
    CMP XMON2
tnq_r:
    RTS

; ---- alarm[1]: drawLoot + 1; still below 0: again in 30 (1 hurried) ----
tn_al1:
    INC TNDL
    LDA TNDL
    BPL tna1_r
    LDA #30
    LDX TNHU
    BEQ tna1_s
    LDA #1
tna1_s:
    STA TNA1
tna1_r:
    RTS

; ---- alarm[0]: the next icon (above) ----
tn_al0:
    LDA TNDL
    BNE tna0_k
    LDA TNPXH                 ; drawLoot 0: x past 272: 100, y + 2 (past 87: 83)
    BEQ tna0_m
    LDA TNPXL
    CMP #<273
    BCC tna0_m
    LDA #100
    STA TNPXL
    LDA #0
    STA TNPXH
    LDA TNPY
    CLC
    ADC #2
    CMP #88
    BCC tna0_y
    LDA #83
    BNE tna0_y
tna0_k:
    LDA TNPXH                 ; else x past 232: 96, y + 2 (past 95: 91)
    BNE tna0_k2
    LDA TNPXL
    CMP #233
    BCC tna0_m
tna0_k2:
    LDA #96
    STA TNPXL
    LDA #0
    STA TNPXH
    LDA TNPY
    CLC
    ADC #2
    CMP #96
    BCC tna0_y
    LDA #91
tna0_y:
    STA TNPY
tna0_m:
    LDA #0                    ; the icon (oSprite) at drawPos, no sprite yet
    STA TNSPR
    LDA TNPXL
    STA TNIX
    LDA TNPY
    STA TNIY
    LDA TNDL                  ; drawLoot below 0: nothing more
    BMI tna0_a
    LDX #0                    ; the loot, in its order
tna0_l:
    LDY TNLOOT,X
    BMI tna0_nl
    LDA CNT,Y
    BNE tna0_lt
    INX
    BNE tna0_l
tna0_lt:
    SEC
    SBC #1
    STA CNT,Y
    INY
    STY TNSPR
    LDA #1
    STA TNIL
    BNE tna0_a
tna0_nl:
    LDA TNDL                  ; no loot left: drawLoot 0 -> 1, at 96, 91
    BNE tna0_kl
    LDA #96
    STA TNPXL
    STA TNIX
    LDA #91
    STA TNPY
    STA TNIY
    LDA #1
    STA TNDL
tna0_kl:
    LDX #0                    ; the kills, in their order
tna0_kk:
    LDY TNKILL,X
    BMI tna0_nk
    LDA CNT,Y
    BNE tna0_kt
    INX
    BNE tna0_kk
tna0_kt:
    SEC
    SBC #1
    STA CNT,Y
    INY
    STY TNSPR
    LDA #1
    STA TNIK
    BNE tna0_a
tna0_nk:
    LDA #2                    ; none left: drawLoot 2, the icon gone
    STA TNDL
    LDA #0
    STA TNSPR
tna0_a:
    LDA TNDL                  ; drawPosX: + 4 (drawLoot 0), + 8 (1, 2)
    BMI tna0_re
    LDX #4
    CMP #0
    BEQ tna0_x
    LDX #8
tna0_x:
    TXA
    CLC
    ADC TNPXL
    STA TNPXL
    BCC tna0_re
    INC TNPXH
tna0_re:
    LDA TNDL                  ; again in 3 (1 hurried), till drawLoot 2
    CMP #2
    BEQ tna0_r
    LDA #3
    LDX TNHU
    BEQ tna0_s
    LDA #1
tna0_s:
    STA TNA0
tna0_r:
    RTS

; ---- the draw: the rows' text (oTransition's draw event) ----
tn_draw:
    LDA #0                    ; the rows blank
    LDX #191
tnd_c:
    STA TNTX,X
    DEX
    CPX #$FF
    BNE tnd_c
    LDY #0                    ; row 0 (y 48, yellow): LEVEL n COMPLETED!
    LDA #<TNS_LEVEL
    LDX #>TNS_LEVEL
    JSR tn_puts
    LDX GLV
    DEX
    TXA
    JSR tn_dec8
    LDA #<TNS_COMP
    LDX #>TNS_COMP
    JSR tn_puts
    LDY #32                   ; row 1 (y 64): TIME  = m:ss / m2:ss2 (drawLoot over -2)
    LDA #<TNS_TIME
    LDX #>TNS_TIME
    JSR tn_puts
    LDA TNDL
    CMP #$FE
    BEQ tnd_l
    LDA LTM
    LDX LSTEPL
    STX TNT0
    LDX LSTEPH
    JSR tn_mss
    LDA #<TNS_SLASH           ; (" / $": the dollar dropped)
    LDX #>TNS_SLASH
    JSR tn_puts
    DEY
    LDA GTM
    LDX GTL
    STX TNT0
    LDX GTH
    JSR tn_mss
tnd_l:
    LDY #64                   ; row 2 (y 80): LOOT  = (NONE: drawLoot 1 or 2, no loot)
    LDA #<TNS_LOOT
    LDX #>TNS_LOOT
    JSR tn_puts
    LDA TNDL
    BMI tnd_k
    BEQ tnd_k
    LDA TNIL
    BNE tnd_k
    LDA #<TNS_NONE
    LDX #>TNS_NONE
    JSR tn_puts
tnd_k:
    LDY #96                   ; row 3 (y 96): KILLS = (NONE: drawLoot 2, no kills)
    LDA #<TNS_KILLS
    LDX #>TNS_KILLS
    JSR tn_puts
    LDA TNDL
    CMP #2
    BNE tnd_m
    LDA TNIK
    BNE tnd_m
    LDA #<TNS_NONE
    LDX #>TNS_NONE
    JSR tn_puts
tnd_m:
    LDY #128                  ; row 4 (y 112): MONEY = $moneyCount / $money (drawLoot 2)
    LDA #<TNS_MONEY
    LDX #>TNS_MONEY
    JSR tn_puts
    LDA TNDL
    CMP #2
    BNE tnd_r
    LDA #4                    ; $
    JSR tn_pc
    LDA TNM2
    LDX TNM1
    STX TNT1
    LDX TNM0
    JSR tn_bcd
    LDA #<TNS_SLASH
    LDX #>TNS_SLASH
    JSR tn_puts
    LDA MONEY2
    LDX MONEY1
    STX TNT1
    LDX MONEY0
    JSR tn_bcd
tnd_r:
    RTS

; ---- the string at X:A (glyph codes, $FF ends) at the row's place Y; Y moves on ----
tn_puts:
    STA PTR3
    STX PTR3+1
    STY TNT2
    LDY #0
tnp_l:
    LDA (PTR3),Y
    CMP #$FF
    BEQ tnp_e
    INY
    STY TNT1
    LDY TNT2
    STA TNTX,Y
    INY
    STY TNT2
    LDY TNT1
    JMP tnp_l
tnp_e:
    LDY TNT2
    RTS

; ---- one glyph at Y, Y + 1 ----
tn_pc:
    STA TNTX,Y
    INY
    RTS

; ---- A in decimal, no leading zeros (string()) ----
tn_dec8:
    LDX #0                    ; hundreds
tnd8_h:
    CMP #100
    BCC tnd8_t
    SBC #100
    INX
    BNE tnd8_h
tnd8_t:
    STA TNT1
    TXA
    BEQ tnd8_t0
    CLC
    ADC #16
    JSR tn_pc
    LDX #$80                  ; (a hundreds digit shown: the tens always)
    BNE tnd8_t1
tnd8_t0:
    LDX #0
tnd8_t1:
    STX TNT2
    LDA TNT1
    LDX #0                    ; tens
tnd8_tl:
    CMP #10
    BCC tnd8_o
    SBC #10
    INX
    BNE tnd8_tl
tnd8_o:
    STA TNT1
    TXA
    ORA TNT2
    BEQ tnd8_on
    TXA
    CLC
    ADC #16
    JSR tn_pc
tnd8_on:
    LDA TNT1                  ; ones
    CLC
    ADC #16
    JMP tn_pc

; ---- m:ss: A the minutes, X:TNT0 the steps past them (below 2000); the seconds
; floor(30 * steps / 1000) = floor(3 * steps / 100), two digits ----
tn_mss:
    STX TNT1                  ; (steps high)
    PHA
    LDA TNT0                  ; 3 * steps (to 5997)
    ASL A
    STA TNT2
    LDA TNT1
    ROL A
    TAX
    LDA TNT2
    CLC
    ADC TNT0
    STA TNT0
    TXA
    ADC TNT1
    STA TNT1
    LDX #0                    ; / 100
tnms_l:
    LDA TNT0
    SEC
    SBC #100
    STA TNT2
    LDA TNT1
    SBC #0
    BCC tnms_d
    STA TNT1
    LDA TNT2
    STA TNT0
    INX
    BNE tnms_l
tnms_d:
    STX TNT0                  ; (the seconds)
    PLA
    JSR tn_dec8
    LDA #26                   ; :
    JSR tn_pc
    LDA TNT0
    LDX #0
tnms_t:
    CMP #10
    BCC tnms_o
    SBC #10
    INX
    BNE tnms_t
tnms_o:
    STA TNT1
    TXA
    CLC
    ADC #16
    JSR tn_pc
    LDA TNT1
    CLC
    ADC #16
    JMP tn_pc

; ---- six BCD digits (A high, TNT1, X low) at Y, no leading zeros ("0" for none) ----
tn_bcd:
    STX TNT0                  ; (TNT0 low, TNT1, TNT2 high)
    STA TNT2
    LDA #0
    STA PTR3                  ; (a digit shown)
    LDX #2
tnb_l:
    LDA TNT0,X
    PHA
    LSR A
    LSR A
    LSR A
    LSR A
    JSR tnb_dg
    PLA
    AND #$0F
    CPX #0
    BNE tnb_n
    INC PTR3                  ; (the last digit always)
tnb_n:
    JSR tnb_dg
    DEX
    BPL tnb_l
    RTS
tnb_dg:
    CMP #0
    BNE tnb_s
    LDA PTR3
    BEQ tnb_r
    LDA #0
tnb_s:
    INC PTR3
    CLC
    ADC #16
    STA TNTX,Y
    INY
tnb_r:
    RTS

; ---- the tables ----
TNLOOT:                       ; the loot's counters, in oTransition's order
    .byte 0,4,6,8,1,2,3,5,7,9,KC_XDAMSELS,KC_SCARABS,KC_IDOLS,$FF
TNKILL:                       ; the kills'
    .byte KC_BATS,KC_SNAKES,KC_SPIDERS,KC_SKELETONS,KC_CAVEMEN,KC_GIANTSPIDERS
    .byte KC_DAMSELSKILLED,KC_SHOPKEEPERS,$FF
TNS_LEVEL:
    .byte $2C,$25,$36,$25,$2C,$00,$FF
TNS_COMP:
    .byte $00,$23,$2F,$2D,$30,$2C,$25,$34,$25,$24,$01,$FF
TNS_TIME:
    .byte $34,$29,$2D,$25,$00,$00,$1D,$00,$FF
TNS_LOOT:
    .byte $2C,$2F,$2F,$34,$00,$00,$1D,$00,$FF
TNS_KILLS:
    .byte $2B,$29,$2C,$2C,$33,$00,$1D,$00,$FF
TNS_MONEY:
    .byte $2D,$2F,$2E,$25,$39,$00,$1D,$00,$FF
TNS_NONE:
    .byte $2E,$2F,$2E,$25,$FF
TNS_SLASH:
    .byte $00,$0F,$00,$04,$FF
TNS_HERO:
    .byte $2D,$39,$00,$28,$25,$32,$2F,$01,$FF
TNDLLI:                       ; the DLL: 25 blank lines, 24 rows of 8, 26 blank
    .byte $0F,$18,$80
    .byte $08,$18,$80
    .byte $07,$18,$80
    .byte $07,$18,$80
    .byte $07,$18,$90
    .byte $07,$18,$80
    .byte $07,$18,$97
    .byte $07,$18,$80
    .byte $07,$18,$9E
    .byte $07,$18,$80
    .byte $07,$18,$A5
    .byte $07,$18,$80
    .byte $07,$18,$AC
    .byte $07,$18,$80
    .byte $07,$18,$80
    .byte $07,$18,$80
    .byte $07,$18,$80
    .byte $07,$18,$80
    .byte $07,$18,$80
    .byte $07,$18,$80
    .byte $07,$18,$80
    .byte $07,$18,$80
    .byte $07,$18,$80
    .byte $07,$18,$80
    .byte $07,$18,$80
    .byte $07,$18,$B3
    .byte $0F,$18,$80
    .byte $09,$18,$80
TNDLLN     = 84
TNLSI:                        ; the rows' lists: 31 glyphs from TNTX + 32 k (320A)
    .byte $00,$60,$19,$21,16,0,0
    .byte $20,$60,$19,$01,16,0,0
    .byte $40,$60,$19,$01,16,0,0
    .byte $60,$60,$19,$01,16,0,0
    .byte $80,$60,$19,$01,16,0,0
    .byte $A0,$60,$19,$01,64,0,0
