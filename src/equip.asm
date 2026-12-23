; The equipment at work (G5), in bank 0's half after the ghost's: called through the fixed
; bank's b0_call only while the player has the item (EQF's bits). The jetpack:
; characterStepEvent's lines 284-292 and 325-341, oPlayer1's line 488 and alarm 10,
; characterDrawEvent.

; ---- the alarm phase (bank 1's en_alarms, before every other's: the player's is the
; first): alarm 10, a spark and the sound; its seven numbers are the level stream's, in the
; original's order (the last two its xVel, which it never uses). Then, as line 488 before
; the engine, the fuel: 50 on the ground ----
eq_alarm:
    LDA JPALM
    BEQ eqa_fuel
    DEC JPALM
    BNE eqa_fuel
    JSR eqa_two                 ; x + rand(0,3) - rand(0,3)
    LDY #0
    CMP #0
    BPL eqa_x
    DEY
eqa_x:
    CLC
    ADC PXL
    STA DZSXL
    TYA
    ADC PXH
    STA DZSXH
    JSR eqa_two                 ; y + rand(0,3) - rand(0,3)
    LDY #0
    CMP #0
    BPL eqa_y
    DEY
eqa_y:
    CLC
    ADC PYL
    STA DZSYL
    TYA
    ADC PYH
    STA DZSYH
    LDA #3                      ; yVel = rand(1,3)
    JSR lr_rand
    PHA
    JSR eqa_two
    LDA #DZ_SPARK
    STA DZSK
    LDA #1
    STA DZSN
    LDA #DZ_SPAWN
    JSR area2
    LDA DZNX                    ; (the one just made: before the next in turn)
    SEC
    SBC #1
    AND #7
    TAX
    PLA
    CLC
    ADC #1
    STA DZVYH,X
    LDA #SN_JETPACK
    JSR sfx_req
eqa_fuel:
    JSR on_ground
    BCC eqa_r
    LDA #50
    STA JPFUEL
eqa_r:
    RTS
eqa_two:                        ; A = rand(0,3) - rand(0,3)
    LDA #4
    JSR lr_rand
    PHA
    LDA #4
    JSR lr_rand
    STA DZSN
    PLA
    SEC
    SBC DZSN
    RTS

; ---- the step (the fixed bank's ps_jump): kJumped; then the jetpack's thrust while the
; jump is held in the air after a release. Carry set: done (no ground jump) ----
eq_jump:
    LDA KREL                    ; line 284: the jump released in the air
    AND #K_J
    BEQ eqj_g
    JSR in_air
    BCC eqj_g
    LDA #1
    STA KJUMPED
    BNE eqj_jet
eqj_g:
    JSR on_ground
    BCC eqj_jet
    LDA #0
    STA KJUMPED
eqj_jet:
    LDA EQF                     ; line 325
    AND #$40
    BEQ eqj_n
    LDA KEYS
    AND #K_J
    BEQ eqj_n
    LDA KJUMPED
    BEQ eqj_n
    LDA JPFUEL
    BEQ eqj_n
    JSR in_air
    BCC eqj_n
    LDA KPRS                    ; (a press in a web: the web's jump, line 294)
    AND #K_J
    BEQ eqj_go
    LDA #0
    TAY
    JSR pt_set
    LDA #64
    STA CMASK
    JSR cell_at
    BNE eqj_n
eqj_go:
    DEC JPFUEL
    LDA YAH                     ; yAcc += initialJumpAcc (-2); yVel = -1
    SEC
    SBC #2
    STA YAH
    LDA #$FF
    STA YVH
    LDA JPALM                   ; alarm 10: a spark every third step
    BNE eqj_al
    LDA #3
    STA JPALM
eqj_al:
    LDA #ST_JUMP
    STA PST
    LDA #0
    STA YVL
    STA JBREL
    STA JTIME
    STA RISEV
    STA GRAVF                   ; (grav 0: back to 1 after the hanging, as there)
    SEC
    RTS
eqj_n:
    CLC
    RTS

; ---- the draw (build_spr): the player, set up in SXL-SYH, SGLO, SPW, SPG, with the
; jetpack behind (4 pixels to the back, 1 up), or over on a ladder and at the exit unless
; whipping; not in the blink's hidden frames ----
eq_draw:
    LDA BLTOG
    BNE eqd_pl
    LDA PEXIT
    BNE eqd_wh
    LDA PST
    CMP #ST_CLIMB
    BNE eqd_side
eqd_wh:
    LDA WHIP
    BNE eqd_side
    JSR spr_emit
    LDX #2                      ; sJetpackBack
    JMP eqd_set
eqd_pl:
    JMP spr_emit
eqd_side:
    LDX PFACE                   ; 0 left: x + 4; 1 right: x - 4 (halved)
    LDA SXL
    CLC
    ADC EQDXL,X
    STA SXL
    LDA SXH
    ADC EQDXH,X
    STA SXH
    LDA SYL
    BNE eqd_d
    DEC SYH
eqd_d:
    DEC SYL
    JSR eqd_set
    LDX PFACE                   ; the player's place and look again
    LDA SXL
    SEC
    SBC EQDXL,X
    STA SXL
    LDA SXH
    SBC EQDXH,X
    STA SXH
    INC SYL
    BNE eqd_u
    INC SYH
eqd_u:
    LDX PFR
    LDA PFGLO,X
    STA SGLO
    LDA PFPW,X
    STA SPW
    LDA PFPG,X
    STA SPG
    JMP spr_emit
eqd_set:
    LDA JPGLO,X
    STA SGLO
    LDA JPPW,X
    STA SPW
    LDA JPPG,X
    STA SPG
    JMP spr_emit
EQDXL:
    .byte 2,$FE
EQDXH:
    .byte 0,$FF
