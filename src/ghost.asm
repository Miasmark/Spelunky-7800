; ==========================================================================
; The ghost (G3-8; bank 0, after src/skeleton.asm). oGame's step counts global.xtime (30 a
; step while the player lives: GXT counts the steps); from level 2, past 120000 (step
; 4001) "A CHILL RUNS UP YOUR SPINE..." (once; the music's fade: src/sound.asm), past 150000
; (5001) the ghost, once a level (GHE), 8 past the view's right edge (the player in the
; room's right half) or 32 before its left, at the view's middle (y + 120). Its step (the
; newest instance: after the enemies'): toward the player by a unit vector from the
; ratio of the distances (KTCB, KTSB: cos and sin of atan(r / 256), 8-bit fractions; the
; user's choice, 2026-12-21: a table and 8.8, a pixel's drift over a long chase
; accepted); x, y kept in 1/256ths. Its collision (after the blasts'): its sprite's box
; (24 x 24) meeting the player's, the player not invincible: the player hidden, life -99,
; invincible 9999 ($FF: never counted down dead), bounced, sndDie; a skull at (px, py - 2)
; (yVel -rand(1,3), xVel rand(0,3) - rand(0,3): the level stream, the twin's convention
; for a drawn sprite's numbers); the held item dropped (xVel 2: the ghost's facing is
; always right, yVel -4); the ghost idle, its disappear at 0.2, sndGhost; gone at its end.
; Its sprites (GHSP): 0 right, 1 left, 2 turning left, 3 turning right, 4 disappearing;
; image_index GHAH.GHAL (8.8).
; ==========================================================================
; (GXTL, GXTH, GHS, GHE: src/game.asm, the fixed bank's hooks read them)
GHXF       = $7EAF            ; its x, y (16.8)
GHXL       = $7EB0
GHXH       = $7EB1
GHYF       = $7EB2
GHYL       = $7EB3
GHYH       = $7EB4
GHSP       = $7EB5            ; its sprite (above)
GHAL       = $7EB6            ; its image_index (8.8)
GHAH       = $7EB7
GHCUR      = $7ED8            ; its frame in MARIA's RAM, bit 7 the slot (gh_draw)
GQ0        = $4F0C            ; (temporaries: the scarab's ..; never at once)
GQ1        = $4F0D
GQ2        = $4F0E
GQ3        = $4F0F
GQ4        = $4F10
GQK        = $4F11
GQS        = $4F12            ; (signs of dx, dy; the major axis)
GD0        = $4F13            ; (dx, dy: 24 bits; GD0 .. GD2 then GE0 .. GE2 in a row)
GD1        = $4F14
GD2        = $4F15
GE0        = $4F16
GE1        = $4F17
GE2        = $4F18

; ---- oGame's step (gameStepEvent: before the player's) ----
gh_game:
    JSR wf_pin                  ; (the web he is in: before his step)
    LDA CLSN                    ; the climbing sound (oPlayer1's alarm 2: the alarms before
    ASL A                       ;   the steps): climb2 first, then by turns
    BEQ ghg_nc
    DEC CLSN
    LDA CLSN
    ASL A
    BNE ghg_nc
    LDA CLSN
    EOR #$80
    STA CLSN
    ASL A
    LDA #SN_CLIMB1
    BCC ghg_cs
    LDA #SN_CLIMB2
ghg_cs:
    JSR sfx_req
ghg_nc:
    LDA DEAD                    ; xtime + 30 while the player lives
    BNE ghg_c
    INC GXTL
    BNE ghg_c
    INC GXTH
ghg_c:
    LDA GLV                     ; level 2 on, the player not leaving by the exit
    CMP #2
    BCC ghg_r
    LDA PEXIT
    BNE ghg_r
    LDA GXTH                    ; past 4000 steps: the chill (once: oLevel.musicFade)
    CMP #>4001
    BCC ghg_r
    BNE ghg_m
    LDA GXTL
    CMP #<4001
    BCC ghg_r
ghg_m:
    LDA GHE
    AND #2
    BNE ghg_g
    LDA GHE
    ORA #2
    STA GHE
    STA MUFD                    ; (the music's fade: from 2)
    LDX #M_CHILL
    LDA #81
    JSR dm_call
ghg_g:
    LDA GHE                     ; past 5000: the ghost (once a level)
    AND #1
    BNE ghg_r
    LDA GXTH
    CMP #>5001
    BCC ghg_r
    BNE ghg_mk
    LDA GXTL
    CMP #<5001
    BCC ghg_r
ghg_mk:
    LDA GHE
    ORA #1
    STA GHE
    JMP gh_make
ghg_r:
    RTS

gh_make:                        ; px > 336: x = vx + 328, else vx - 32; y = vy + 120
    LDA PXH
    BEQ ghm_l                   ; (px < 256)
    CMP #2
    BCS ghm_r
    LDA PXL
    CMP #<337                   ; (336 + 1: px > 336, px high byte 1)
    BCC ghm_l
ghm_r:
    LDA VXL
    CLC
    ADC #<328
    STA GHXL
    LDA VXH
    ADC #>328
    STA GHXH
    JMP ghm_y
ghm_l:
    LDA VXL
    SEC
    SBC #32
    STA GHXL
    LDA VXH
    SBC #0
    STA GHXH
ghm_y:
    LDA OVYL
    CLC
    ADC #120
    STA GHYL
    LDA OVYH
    ADC #0
    STA GHYH
    LDA #0
    STA GHXF
    STA GHYF
    STA GHSP                    ; (sGhostRight)
    STA GHAL
    STA GHAH
    LDA #$7F                    ; (no frame of it in MARIA's RAM yet)
    STA GHCUR
    LDA #1
    STA GHS
    LDA GHE                     ; (new: no step of its own in this step, the step phase's
    ORA #$80                    ;   order made before it; its frame and its collision do
    STA GHE                     ;   come in this step)
    LDA #SN_GHOST
    JMP sfx_req

; ---- its step (the enemies' after): attacking, toward the player ----
gh_step:
    LDA GHE                     ; (made this step: from the next)
    BPL ghs_old
    AND #$7F
    STA GHE
    RTS
ghs_old:
    LDA GHS
    CMP #1
    BEQ ghs_go
    RTS
ghs_go:
    LDA #0                      ; dx = px - (x + 8), dy = py - (y + 8), in 1/256ths (24
    STA GQS                     ;   bits: the ghost's fractions kept)
    SEC
    SBC GHXF
    STA GD0
    LDA PXL
    SBC GHXL
    STA GD1
    LDA PXH
    SBC GHXH
    STA GD2
    LDA GD1
    SEC
    SBC #8
    STA GD1
    BCS ghs_dx
    DEC GD2
ghs_dx:
    LDA #0
    SEC
    SBC GHYF
    STA GE0
    LDA PYL
    SBC GHYL
    STA GE1
    LDA PYH
    SBC GHYH
    STA GE2
    LDA GE1
    SEC
    SBC #8
    STA GE1
    BCS ghs_dy
    DEC GE2
ghs_dy:
    LDA GD2                     ; |dx| (sign: GQS bit 0)
    BPL ghs_ax
    LDA #1
    STA GQS
    LDA #0
    SEC
    SBC GD0
    STA GD0
    LDA #0
    SBC GD1
    STA GD1
    LDA #0
    SBC GD2
    STA GD2
ghs_ax:
    LDA GE2                     ; |dy| (sign: bit 1)
    BPL ghs_ay
    LDA GQS
    ORA #2
    STA GQS
    LDA #0
    SEC
    SBC GE0
    STA GE0
    LDA #0
    SBC GE1
    STA GE1
    LDA #0
    SBC GE2
    STA GE2
ghs_ay:
    LDA GD0                     ; the major axis (bit 2: y)
    CMP GE0
    LDA GD1
    SBC GE1
    LDA GD2
    SBC GE2
    BCS ghs_xm
    LDA GQS
    ORA #4
    STA GQS
    LDX #2                      ; (swap: the major in GD)
ghs_sw:
    LDA GD0,X
    PHA
    LDA GE0,X
    STA GD0,X
    PLA
    STA GE0,X
    DEX
    BPL ghs_sw
ghs_xm:
    LDA GD2                     ; both shifted until the major fits a byte
    ORA GD1
    BEQ ghs_xb
    LSR GD2
    ROR GD1
    ROR GD0
    LSR GE2
    ROR GE1
    ROR GE0
    JMP ghs_xm
ghs_xb:
    LDA GD0
    STA GQ0
    LDA GE0
    STA GQ2
ghs_8:
    LDA GQ0                     ; on the player (both 0): direction 0, x + 1
    BNE ghs_div
    LDA #255
    STA GQ4                     ; (the major's step: 255/256)
    LDA #0
    STA GQK
    BEQ ghs_mv
ghs_div:
    JSR gh_ratio                ; r = minor * 256 / major (GQ2 / GQ0): A
    TAY                         ; the major's step, the minor's: every eighth's, then 1 less
    LSR A                       ;   and 1 more for each bit set up to r's
    LSR A
    LSR A
    TAX
    LDA KTCM,X
    STA GQ0
    LDA KTSM,X
    STA GQ2
    LDA KTCB,X
    STA GQ4
    LDA KTSB,X
    STA GQK
    TYA
    AND #7
    TAY
ghs_kt:
    DEY
    BMI ghs_mv
    LSR GQ0
    BCC ghs_ks
    DEC GQ4
ghs_ks:
    LSR GQ2
    BCC ghs_kt
    INC GQK
    BNE ghs_kt
ghs_mv:
    LDA GQS                     ; the x step and the y step
    AND #4
    BNE ghs_ym
    LDA GQ4                     ; (x major)
    LDY GQK
    JMP ghs_ap
ghs_ym:
    LDY GQ4                     ; (y major: x the minor)
    LDA GQK
ghs_ap:
    STY GQ3                     ; (the y step)
    LDX GQS                     ; x += the x step (- with dx < 0)
    STX GQ2
    LSR GQ2
    JSR gh_addx
    LDA GQ3
    LSR GQ2                     ; y += the y step (- with dy < 0)
    JSR gh_addy
    LDA PXL                     ; facing: the player left of x + 8: turning left (from
    SEC                         ;   right), else turning right (from left)
    SBC GHXL
    STA GQ0
    LDA PXH
    SBC GHXH
    STA GQ1
    LDA GQ0
    SEC
    SBC #8
    LDA GQ1
    SBC #0
    BPL ghs_rt
    LDA GHSP
    BNE ghs_r
    LDA #2
    STA GHSP
    RTS
ghs_rt:
    LDA GHSP
    CMP #1
    BNE ghs_r
    LDA #3
    STA GHSP
ghs_r:
    RTS

gh_addx:                        ; GHX += A/256 (carry in: subtract)
    BCS gha_xs
    ADC GHXF
    STA GHXF
    BCC gha_r
    INC GHXL
    BNE gha_r
    INC GHXH
gha_r:
    RTS
gha_xs:
    STA GQ1
    LDA GHXF
    SEC
    SBC GQ1
    STA GHXF
    BCS gha_r
    LDA GHXL
    BNE gha_x1
    DEC GHXH
gha_x1:
    DEC GHXL
    RTS
gh_addy:                        ; GHY += A/256 (carry in: subtract)
    BCS gha_ys
    ADC GHYF
    STA GHYF
    BCC gha_r
    INC GHYL
    BNE gha_r
    INC GHYH
    RTS
gha_ys:
    STA GQ1
    LDA GHYF
    SEC
    SBC GQ1
    STA GHYF
    BCS gha_r
    LDA GHYL
    BNE gha_y1
    DEC GHYH
gha_y1:
    DEC GHYL
    RTS

gh_ratio:                       ; A = GQ2 * 256 / GQ0 (GQ2 <= GQ0; 255 at most)
    LDA GQ2
    CMP GQ0
    BCC ghr_go
    LDA #255
    RTS
ghr_go:
    LDA #0
    STA GQ1                     ; (the quotient)
    LDX #8
ghr_l:
    ASL GQ1
    ASL GQ2                     ; (the remainder * 2, 9 bits)
    BCS ghr_sub
    LDA GQ2
    CMP GQ0
    BCC ghr_n
ghr_sub:
    LDA GQ2
    SEC
    SBC GQ0
    STA GQ2
    INC GQ1
ghr_n:
    DEX
    BNE ghr_l
    LDA GQ1
    RTS

; ---- its collision with the player (after the blasts'): the player not invincible ----
gh_col:
    LDA GHS
    CMP #1
    BNE ghc_r
    LDA INVINC
    BNE ghc_r
    JSR ecl_pbox                ; the player's box (CPLL .. CPBH, inclusive)
    LDA CPRL                    ; x <= CPR
    CMP GHXL
    LDA CPRH
    SBC GHXH
    BMI ghc_r
    LDA GHXL                    ; CPL <= x + 23
    CLC
    ADC #23
    STA GQ0
    LDA GHXH
    ADC #0
    STA GQ1
    LDA GQ0
    CMP CPLL
    LDA GQ1
    SBC CPLH
    BMI ghc_r
    LDA CPBL                    ; y <= CPB
    CMP GHYL
    LDA CPBH
    SBC GHYH
    BMI ghc_r
    LDA GHYL                    ; CPT <= y + 23
    CLC
    ADC #23
    STA GQ0
    LDA GHYH
    ADC #0
    STA GQ1
    LDA GQ0
    CMP CPTL
    LDA GQ1
    SBC CPTH
    BPL gh_kill
ghc_r:
    RTS
gh_kill:
    LDA #3                      ; 3 bones at (px, py) (the particles)
    STA DZSN
    LDA #DZ_BONE
    STA DZSK
    LDA PXL                     ; the skull at (px, py - 2)
    STA DZSXL
    STA GQ0
    LDA PXH
    STA DZSXH
    STA GQ1
    LDA PYL
    STA DZSYL
    SEC
    SBC #2
    STA GQ2
    LDA PYH
    STA DZSYH
    SBC #0
    STA GQ3
    LDA #DZ_SPAWN
    JSR area2
    LDA #1
    STA GQ4                     ; (IMQK: the skull)
    LDA #SH_IMMAKE
    JSR th_call
    BCS ghk_p
    STX GQK
    LDA ESTAT,X                 ; (made in the collisions, after the steps: its own step
    AND #$7F                    ;   comes in the next, not "new this step")
    STA ESTAT,X
    LDA #3                      ; yVel = -rand(1,3)
    JSR lr_rand
    CLC
    ADC #1
    EOR #$FF
    CLC
    ADC #1
    LDX GQK
    STA EVYH,X
    LDA #0
    STA EVYL,X
    LDA #4                      ; xVel = rand(0,3) - rand(0,3)
    JSR lr_rand
    STA GQS
    LDA #4
    JSR lr_rand
    STA GQ0
    LDA GQS
    SEC
    SBC GQ0
    LDX GQK
    STA EVXH,X
    LDA #0
    STA EVXL,X
ghk_p:
    LDA #1                      ; the player: hidden, invincible (9999: $FF), bounced,
    STA PHIDE                   ;   life -99, sndDie
    STA BOUNCED
    LDA #$FF
    STA INVINC
    LDA #$9D                    ; (-99)
    STA PLIFE
    LDY #SX_EGHOST
    JSR st_inc
    LDA #SN_DIE
    JSR sfx_req
    LDX HOLD                    ; the held item: dropped, xVel 2, yVel -4
    BEQ ghk_g
    DEX
    LDA #0
    STA HOLD
    STA EVXL,X
    STA EVYL,X
    LDA #2
    STA EVXH,X
    LDA #$FC
    STA EVYH,X
    LDA #$FF
    STA ESTRT,X
ghk_g:
    LDA #2                      ; the ghost: idle, its disappear (image_speed 0.2)
    STA GHS
    LDA #4
    STA GHSP
    LDA #SN_GHOST
    JMP sfx_req

; ---- the animation phase: image_index + 0.5 (0.2 disappearing); past a sprite's end:
; the turns to the facing, the disappear to gone ----
gh_anim:
    LDA GHS
    BEQ gha2_r
    LDX GHSP
    LDA GHAL
    CLC
    ADC GHSPD,X
    STA GHAL
    LDA GHAH
    ADC #0
    STA GHAH
    CMP GHNF,X
    BCC gha2_r
    SBC GHNF,X                  ; (carry set: past the end, wrapped)
    STA GHAH
    CPX #2
    BEQ gha2_l                  ; (turning left: now left)
    CPX #3
    BEQ gha2_rt
    CPX #4
    BNE gha2_r
    LDA #0                      ; (disappeared: gone)
    STA GHS
    RTS
gha2_l:
    LDA #1
    STA GHSP
    RTS
gha2_rt:
    LDA #0
    STA GHSP
gha2_r:
    RTS
GHSPD:                          ; image_speed (1/256ths): 0.5, 0.5, 0.5, 0.5; 0.2
    .byte 128,128,128,128,51
GHNF:                           ; the sprites' frames
    .byte 4,4,7,7,14

; ---- drawn (en_draw's end): its frame's two parts at (x / 2, y), (x / 2, y + 16). Its art
; is streamed: a new frame's 72 bytes go into the slot the last didn't use (two of 6
; columns in MARIA's block $60, from GHC0), since MARIA still shows the last list while this
; one is built. GHCUR: the frame in the last used slot, bit 7 the slot ----
gh_draw:
    LDA GHS
    BNE ghd_go
    RTS
ghd_go:
    LDX GHSP
    LDA GHAH
    CPX #4
    BNE ghd_f
    LSR A                       ; (the disappear: every other frame drawn)
ghd_f:
    CLC
    ADC GHBASE,X
    TAY
    EOR GHCUR
    AND #$7F
    BNE ghd_new
    JMP ghd_have
ghd_new:
    LDA GHFL,Y
    STA PTR2
    LDA GHFH,Y
    STA PTR2+1
    STY GQ0
    LDX #0
    LDA GHCUR
    EOR #$80
    AND #$80
    BPL ghd_s0
    LDX #6
ghd_s0:
    ORA GQ0
    STA GHCUR
    LDY #0
ghd_c:                          ; a column: 24 lines, page $EF (MARIA's $6F) down
    LDA (PTR2),Y
    INY
    STA $EF00+GHC0,X
    LDA (PTR2),Y
    INY
    STA $EE00+GHC0,X
    LDA (PTR2),Y
    INY
    STA $ED00+GHC0,X
    LDA (PTR2),Y
    INY
    STA $EC00+GHC0,X
    LDA (PTR2),Y
    INY
    STA $EB00+GHC0,X
    LDA (PTR2),Y
    INY
    STA $EA00+GHC0,X
    LDA (PTR2),Y
    INY
    STA $E900+GHC0,X
    LDA (PTR2),Y
    INY
    STA $E800+GHC0,X
    LDA (PTR2),Y
    INY
    STA $E700+GHC0,X
    LDA (PTR2),Y
    INY
    STA $E600+GHC0,X
    LDA (PTR2),Y
    INY
    STA $E500+GHC0,X
    LDA (PTR2),Y
    INY
    STA $E400+GHC0,X
    LDA (PTR2),Y
    INY
    STA $E300+GHC0,X
    LDA (PTR2),Y
    INY
    STA $E200+GHC0,X
    LDA (PTR2),Y
    INY
    STA $E100+GHC0,X
    LDA (PTR2),Y
    INY
    STA $E000+GHC0,X
    LDA (PTR2),Y
    INY
    STA $EF00+GHC0+3,X
    LDA (PTR2),Y
    INY
    STA $EE00+GHC0+3,X
    LDA (PTR2),Y
    INY
    STA $ED00+GHC0+3,X
    LDA (PTR2),Y
    INY
    STA $EC00+GHC0+3,X
    LDA (PTR2),Y
    INY
    STA $EB00+GHC0+3,X
    LDA (PTR2),Y
    INY
    STA $EA00+GHC0+3,X
    LDA (PTR2),Y
    INY
    STA $E900+GHC0+3,X
    LDA (PTR2),Y
    INY
    STA $E800+GHC0+3,X
    INX
    CPY #72
    BEQ ghd_have
    JMP ghd_c
ghd_have:
    JSR ghd_x
    LDA GHYL
    STA SYL
    LDA GHYH
    STA SYH
    LDA #GHC0
    JSR ghd_p
    JSR ghd_x
    LDA GHYL
    CLC
    ADC #16
    STA SYL
    LDA GHYH
    ADC #0
    STA SYH
    LDA #GHC0+3
ghd_p:                          ; (a part: its column in slot 0)
    LDX GHCUR
    BPL ghd_p0
    CLC
    ADC #6
ghd_p0:
    STA SGLO
    LDA #GHPW
    STA SPW
    LDA #GHPG
    STA SPG
    JMP spr_emit
ghd_x:
    LDA GHXH
    CMP #$80
    ROR A
    STA SXH
    LDA GHXL
    ROR A
    STA SXL
    RTS
GHBASE:                         ; the sprites' first frames in the art (area.GHOST_KEYS)
    .byte 0,4,8,15,22
