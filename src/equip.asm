; The equipment at work (G5), in bank 0's half after the ghost's: called through the fixed
; bank's b0_call only while the player has the item (EQF's bits). The cape:
; characterStepEvent's lines 187, 290, 320, 496 and 872, oPlayer1's 290, oCape. The
; parachute's by its own bytes (PARAO, PARAU). The jetpack:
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
    LDA CAPEO                   ; (oPlayer1's line 290: the cape open, no fall counted;
    ORA PARAO                   ;   line 525: the parachute)
    BEQ eqa_jet
    LDA #0
    STA FALLT
eqa_jet:
    LDA EQF
    AND #$40
    BEQ eqa_r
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
    STA CAPEO
eqj_jet:
    LDA KEYS
    AND #K_J
    BEQ eqj_n
    LDA KJUMPED
    BEQ eqj_n
    JSR in_air
    BCC eqj_n
    LDA KPRS                    ; (a press in a web: the web's jump, line 294)
    AND #K_J
    BEQ eqj_fuel
    LDA #0
    TAY
    JSR pt_set
    LDA #64
    STA CMASK
    JSR cell_at
    ORA PINW
    BNE eqj_n
    LDA EQF                     ; line 320: the cape, open or shut
    AND #$20
    BEQ eqj_fuel
    LDA CAPEO
    EOR #1
    STA CAPEO
    CLC
    RTS
eqj_fuel:
    LDA EQF                     ; line 325: the jetpack
    AND #$40
    BEQ eqj_n
    LDA JPFUEL
    BEQ eqj_n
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
; whipping; not in the blink's hidden frames. The cape the same, in the blink too ----
eq_draw:
    LDA EQF
    AND #$20
    BNE eqd_cape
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
eqd_look:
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
; the cape (oCape's step): on a ladder and at the exit, not whipping, its back over the
; player, 4 down; else behind, 4 pixels to the back: open (2 frames), moving (5) or still
eqd_cape:
    INC CAPEF                   ; (image_speed 1; any other value: 0)
    LDA CAPEF
    CMP #10
    BCC eqc_f
    LDA #0
    STA CAPEF
eqc_f:
    LDA PEXIT
    BNE eqc_wh
    LDA PST
    CMP #ST_CLIMB
    BNE eqc_side
eqc_wh:
    LDA WHIP
    BNE eqc_side
    JSR spr_emit
    LDA SYL
    CLC
    ADC #4
    STA SYL
    BCC eqc_b
    INC SYH
eqc_b:
    LDX #16                     ; sCapeBack
    JMP eqc_set
eqc_side:
    LDA SXL
    PHA
    LDA SXH
    PHA
    LDA SYL
    PHA
    LDA SYH
    PHA
    LDX PFACE
    LDA SXL
    CLC
    ADC EQDXL,X
    STA SXL
    LDA SXH
    ADC EQDXH,X
    STA SXH
    LDA CAPEO
    BEQ eqc_nop
    TXA                         ; open: 2, 3 left, 4, 5 right
    ASL A
    STA T0
    LDA CAPEF
    AND #1
    CLC
    ADC T0
    ADC #2
    TAX
    LDY #10
    BNE eqc_up
eqc_nop:
    LDA XVL
    ORA XVH
    BEQ eqc_em                  ; still: 0 left, 1 right, at the player's y
    LDA CAPEF
    CMP #5
    BCC eqc_m5
    SBC #5
eqc_m5:
    CLC
    ADC EQCMV,X                 ; moving: 6-10 left, 11-15 right
    TAX
    LDY #2
eqc_up:                         ; Y lines up
    STY T0
    LDA SYL
    SEC
    SBC T0
    STA SYL
    BCS eqc_em
    DEC SYH
eqc_em:
    JSR eqc_set
    PLA
    STA SYH
    PLA
    STA SYL
    PLA
    STA SXH
    PLA
    STA SXL
    JMP eqd_look
eqc_set:
    LDA CPGLO,X
    STA SGLO
    LDA CPPW,X
    STA SPW
    LDA CPPG,X
    STA SPG
    JMP spr_emit

; ---- the parachute (oPlayer1's lines 525-571 and 2013, oParachute, oParaUsed) ----
eq_para:                        ; falling past 14 steps, not stunned, no solid at y + 32
    LDA STUNNED
    BNE eqp_r
    LDY #32
    JSR pt_solid
    BNE eqp_r
    LDA #6
    STA PARAO
    LDA #0
    STA PARAU
    STA FALLT
    LDA EQF2
    AND #$FE
    STA EQF2
    LDA #16
eqp_at:                         ; PUX, PUY = the player's x - 8, y - A
    STA T0
    LDA PXL
    SEC
    SBC #8
    STA PUXL
    LDA PXH
    SBC #0
    STA PUXH
    LDA PYL
    SEC
    SBC T0
    STA PUYL
    LDA PYH
    SBC #0
    STA PUYH
eqp_r:
    RTS
eq_pdrop:                       ; the used one at x - 8, y - 24
    LDA #24
eqp_drop:
    JSR eqp_at
    LDA #0
    STA PARAO
    STA PUFR
    STA PUV
    LDA #2
    STA PARAU
    RTS
eq_panim:
    LDX PARAO                   ; open: opening (5 frames), then open
    BEQ eqn_u
    BMI eqn_hit
    CPX #5
    BEQ eqn_u
    INX
    CPX #7
    BNE eqn_f
    LDX #1
eqn_f:
    STX PARAO
eqn_u:
    LDX PARAU
    BEQ eqp_r
    DEX
    BEQ eqn_fall
    STX PARAU
    RTS
eqn_hit:                        ; an item hit it: the used one at its x, y
    LDA #16
    JSR eqp_drop
    DEC PARAU
    RTS
eqn_fall:                       ; oParaUsed's step: nothing solid at x + 8, y + 16: y +=
    LDA #16                     ;   yVel, yVel += 0.2 (fifths)
    JSR eq_pts
    BNE eqn_in
    LDA PUFR
    CLC
    ADC PUV
eqn_d:
    CMP #5
    BCC eqn_d1
    SBC #5
    INC PUYL
    BNE eqn_d
    INC PUYH
    BNE eqn_d
eqn_d1:
    STA PUFR
    INC PUV
    BPL eqn_in
    DEC PUV
eqn_in:                         ; solid at y + 15: a pixel up
    LDA #15
    JSR eq_pts
    BEQ eqp_r
    LDA PUYL
    BNE eqn_up
    DEC PUYH
eqn_up:
    DEC PUYL
    RTS
eq_pts:                         ; Z clear: a solid at PUX + 8, PUY + A
    CLC
    ADC PUYL
    STA MT0
    STA PTYL
    LDA PUYH
    ADC #0
    STA MT1
    STA PTYH
    JSR cell_of
    STA CROW
    LDA PUXL
    CLC
    ADC #8
    STA MT0
    STA PTXL
    LDA PUXH
    ADC #0
    STA MT1
    STA PTXH
    JSR cell_of
    STA CCOL
    JMP pts_abs
eq_pdraw:
    LDA PARAU
    BEQ eqw_o
    LDX #4                      ; used
    BNE eqw_pu
eqw_o:
    LDX PARAO
    DEX
    BEQ eqw_pu                  ; (its first step: where it was made)
    CPX #4
    BCC eqw_f
    LDX #3
eqw_f:
    LDA #16
    JSR eqp_at
eqw_pu:
    LDA PUXH
    LSR A
    STA SXH
    LDA PUXL
    ROR A
    STA SXL
    LDA PUYL
    STA SYL
    LDA PUYH
    STA SYH
    LDA PRGLO,X
    STA SGLO
    LDA PRPW,X
    STA SPW
    LDA PRPG,X
    STA SPG
    JMP spr_emit

; ---- lines 688-811: the attack's sprite showing, its image (before this step's
; advance: ANIM - 1, ANIM having had 1 added) past 4 makes the whip in front (none yet),
; under 2 the back swing (none yet: 3 steps). Holding a machete: its slash (3 steps:
; WFRONT's high nibble; then the next one) and its own back swing; a mattock: its hit (6
; steps, the last digs: mt_end) and a new back swing each step under 2 (line 772 looks for
; the machete's); anything else held: neither. Not whipping: neither ----
wh_step:
    LDA WFRONT                  ; the slash's steps left
    CMP #$10
    BCC whs_go
    SBC #$10
    CMP #$10
    BCS whs_s
    LDA #0
whs_s:
    STA WFRONT
whs_go:
    LDA PSPR
    CMP #SP_ATTACK
    BNE whs_kill
    LDA ANIMH                   ; image > 4: ANIM > 5.0
    CMP #5
    BCC whs_pre
    BNE whs_front
    LDA ANIML
    BEQ whs_pre
whs_front:
    LDA WFRONT
    BNE whs_pre
    JSR whs_held
    BCS whs_kill
    TYA                         ; facing left: sWhipLeft (kind 1), right: sWhipRight (0);
    BEQ whs_fw                  ;   sSlashLeft (5), sSlashRight (4), 3 steps; sMattockHitL
    LDA #$34                    ;   (9), R (8), 6 steps
    CPY #8
    BNE whs_fw
    LDA #SN_WHIP
    JSR sfx_req
    LDA #$68
whs_fw:
    LDX PFACE
    BNE whs_fr
    CLC
    ADC #1
whs_fr:
    CLC
    ADC #1
    STA WFRONT
whs_pre:
    LDA ANIMH                   ; image < 2: ANIM < 3.0
    CMP #3
    BCS whs_kill
    JSR whs_held
    BCS whs_kill
    LDA WPRE
    BEQ whs_new
    CPY #8
    BCC whs_kill
whs_new:
    ORA #4
    STA WPRE
    TYA                         ; facing left: sWhipPreL (3, x + 16), right: sWhipPreR (2,
    LDX PFACE                   ;   x - 16); the machete's 7 and 6, the mattock's 11, 10
    BNE whs_pr
    CLC
    ADC #1
whs_pr:
    CLC
    ADC #2
    STA WPK
whs_kill:
    LDA WHIP
    BNE whs_r
    STA WFRONT
    STA WPRE
whs_r:
    RTS
whs_held:                       ; Y: 0 nothing held, 4 a machete, 8 a mattock (carry clear); set:
    LDY #0                      ;   something else
    LDX HOLD
    BEQ whh_y
    LDA ETYP-1,X
    LDY #4
    CMP #ET_MACHETE
    BEQ whh_y
    LDY #8
    CMP #ET_MATTOCK
    BNE whh_n
whh_y:
    CLC
    RTS
whh_n:
    SEC
    RTS

; ---- drawn over the player, the blocks and the enemies: the slash's frame 1, then 2 (two parts), then gone (its
; Animation End comes before the draw); the whip; the back swing ----
wh_draw:
    LDA WFRONT
    BEQ whd_pre
    CMP #$10
    BCS whd_sl
    TAX
    DEX
    JSR whd_emit
    JMP whd_pre
whd_sl:
    CMP #$20
    BCC whd_pre
    AND #8
    BEQ whd_sl2
    LDA WFRONT                  ; the mattock's hit (6 steps left, then 5 ..): frame 0, 1, 1,
    LSR A                       ;   2, 2, then gone: pictures 12-14 right, 15-17 left
    LSR A
    LSR A
    LSR A
    EOR #7
    LSR A
    CLC
    ADC #12
    TAX
    LDA WFRONT
    LSR A
    BCS whd_mr                  ; ($x9: right, $xA: left)
    INX
    INX
    INX
whd_mr:
    JSR whd_emit
    JMP whd_pre
whd_sl2:
    LDA WFRONT
    LDX #6                      ; right: pictures 6-8; left: 9-11
    LSR A
    BCS whd_f                   ; ($x5: right, $x6: left)
    LDX #9
whd_f:
    CMP #$18                    ; ($3x: frame 1)
    BCS whd_1
    INX
    JSR whd_emit
    INX
whd_1:
    JSR whd_emit
whd_pre:
    LDA WPRE
    BEQ whs_r
    LDX WPK                     ; (2, 3; the machete's 6, 7: pictures 4, 5; the mattock's 10,
    CPX #6                      ;   11: 18, 19)
    BCC whd_emit
    DEX
    DEX
    CPX #8
    BCC whd_emit
    TXA
    ADC #9                      ; (10, carry set)
    TAX
whd_emit:                       ; picture X (kept) at the player's x + WDX (halved), y + WDY
    LDY #0
    LDA WDX,X
    BPL whe_x
    DEY
whe_x:
    CLC
    ADC PXL
    STA SXL
    TYA
    ADC PXH
    CMP #$80
    ROR A
    STA SXH
    ROR SXL
    LDY #0
    LDA WDY,X
    BPL whe_y
    DEY
whe_y:
    CLC
    ADC PYL
    STA SYL
    TYA
    ADC PYH
    STA SYH
    LDA WGLO,X
    STA SGLO
    LDA WPW,X
    STA SPW
    LDA WPG,X
    STA SPG
    TXA
    PHA
    JSR spr_emit
    PLA
    TAX
    RTS

; ---- cantJump (characterStepEvent 42-48): this step's jump key up ----
mt_nojump:
    DEC CANTJ
    LDA KRAW
    AND #$FF-K_J
    STA KRAW
    LDA KPRS
    AND #$FF-K_J
    STA KPRS
    LDA KREL
    AND #$FF-K_J
    STA KREL
    RTS

; ---- the mattock's hit over (oMattockHit's Animation End): the solid it meets goes (bank
; 4's mt_dig: carry set if one did); then 1 in 20 the mattock breaks (its slot gone, its
; head there, yVel -2), else sndCrunch ----
mt_end:
    LDA #90
    JSR area2
    BCS mte_hit
    RTS
mte_hit:
    LDA #1                      ; (with oTreasure: state 1)
    STA TRCHK
    JSR br_look                 ; the terrain changed: the caches (as after a blast)
    INC ENVG
    LDA #$FF
    STA NBCX
    LDX #15
    LDA #0
mte_b:
    STA BREST,X
    DEX
    BPL mte_b
    LDA #20
    JSR lr_rand
    TAX
    BEQ mte_brk
    LDA #SN_CRUNCH
    JMP sfx_req
mte_brk:
    LDX HOLD
    BEQ mte_nh
    DEX
    LDA #SH_IMGONE
    JSR th_call
mte_nh:
    LDX #0                      ; its head at the hit: the player's x + 16 or - 16, y
    LDA WFRONT
    LSR A
    LDA #16
    BCS mte_r
    DEX
    LDA #$F0
mte_r:
    CLC
    ADC PXL
    STA KQXL
    TXA
    ADC PXH
    STA KQXH
    LDA PYL
    STA KQYL
    LDA PYH
    STA KQYH
    LDA #IK_MTHEAD
    STA KQK
    LDA #SH_IMMAKE
    JSR th_call
    BCS mte_s
    LDA #$FE
    STA EVYH,X
    LDA #0                      ; (its own step from the next)
    STA ESTAT,X
mte_s:
    LDA #SN_MATTOCKBREAK
    JMP sfx_req
EQCMV:
    .byte 6,11
EQDXL:
    .byte 2,$FE
EQDXH:
    .byte 0,$FF
