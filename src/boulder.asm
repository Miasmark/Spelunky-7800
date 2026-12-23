; ==========================================================================
; The boulder (G3; oBoulder, an oMovingSolid), in the common bank (bank 0, after
; bank0.asm; bank 4 keeps its collision with solids, bl_col and bl_one, beside ex_gsol).
; Slot type 58, its slot x, y the boulder's less 16 (origin 16, 16). Its speeds signed
; 8.16 as the scarab's: xVel EVXH.EVXL.ECYL, yVel EVYH.EVYL.ECYH (scr_steps: n =
; round(65536 / F); copies of bank 4's helpers here). ESPR bounced; EFACE its look (0
; sBoulder, 1 sBoulderRotateR, 2 sBoulderRotateL); EANL/EANH its image_index (8.8, the
; frames 0-3). BLS its slot + 1.
; ==========================================================================
ECYL       = $4FC0            ; (bank 4's names: the slots' extra bytes)
ECYH       = $4FE0
SCVL       = $4F14            ; (the scarab's: the speed worked, a quotient, a remainder)
SCVM       = $4F15
SCVH       = $4F16
SCQ0       = $4F17
SCQ1       = $4F18
SCQ2       = $4F19
SCQ3       = $4F1A
SCQ4       = $4F1B
SCR0       = $4F1C
SCR1       = $4F1D
SCR2       = $4F1E
SCT0       = $4F10
SCT1       = $4F11
BLT        = $4F1F            ; (a temporary: the scarab's SCK; never at once)
BIQXL      = $4F0C            ; (bl_blast's rock: src/items.asm's IMQXL .. IMQK)
BIQXH      = $4F0D
BIQYL      = $4F0E
BIQYH      = $4F0F
BIQK       = $4F10
BLWX       = $4F12            ; (the scarab's SCT2 and SCA: a box's widening, x and y;
BLWY       = $4F13            ;   a pixel count)
BLN        = $4F0C            ;   (the scarab's SCDX)
BLM2       = $4F0D            ; (bl_mul's multiplier's high byte: the scarab's SCDY)
BL_RIGHT   = 1
BL_LEFT    = 2

; ---- the tiki's alarm 0 (oGiantTikiHead): sGTHHole, an oBoulder at its x, y, sndThump --
bl_make:
    LDA #1
    STA TIKIH
    LDA #SN_THUMP
    JSR sfx_req
    LDA EK                      ; (kept: the alarm phase's)
    PHA
    JSR en_new
    BCS blk_r
    LDA #ET_BOULDER
    STA ETYP,X
    STX EK
    TXA
    CLC
    ADC #1
    STA BLS
    LDA #1
    STA EACT,X
    LDA #0
    STA ECNT,X                  ; (not an item: ex_guns skips it)
    STA ECYL,X
    STA ECYH,X
    LDA #$FF
    STA ESTRT,X
    JSR bl_tiki                 ; the tiki's x, y less 16
    LDX EK
    LDA MT0
    STA EXL,X
    LDA MT1
    STA EXH,X
    LDA MT2
    STA EYL,X
    LDA MT3
    STA EYH,X
blk_r:
    PLA
    STA EK
    RTS

bl_tiki:                        ; MT0/MT1, MT2/MT3: the tiki's x - 16, y - 16 (its GOFF
    LDA TIKIE                   ;   entry TIKIE: 16 cx + dx, 16 cy + dy)
bl_ent:                         ; (the same for GOFF entry A: the Kali head's)
    STA MT0
    LDA #0
    STA MT1
    ASL MT0                     ; 6 e: 2 e + 4 e
    ROL MT1
    LDA MT0
    STA MT2
    LDA MT1
    STA MT3
    ASL MT0
    ROL MT1
    LDA MT0
    CLC
    ADC MT2
    STA MT0
    LDA MT1
    ADC MT3
    STA MT1
    LDA MT0
    CLC
    ADC #<GOFF
    STA PTR
    LDA MT1
    ADC #>GOFF
    STA PTR+1
    LDY #2
    LDA (PTR),Y
    JSR blt_m16
    STA MT0
    STY MT1
    LDY #4
    LDA (PTR),Y
    JSR blt_add
    STA MT0
    STY MT1
    LDY #3
    LDA (PTR),Y
    JSR blt_m16
    STA MT2
    STY MT3
    LDY #5
    LDA (PTR),Y
    JSR blt_add2
    STA MT2
    STY MT3
    RTS
blt_m16:                        ; A * 16 - 16: A low, Y high
    SEC
    SBC #1
    LDY #0
    STY BLT
    ASL A
    ROL BLT
    ASL A
    ROL BLT
    ASL A
    ROL BLT
    ASL A
    ROL BLT
    LDY BLT
    RTS
blt_add:                        ; MT0/MT1 + A (signed): A low, Y high
    LDX #0
    CMP #$80
    BCC bla_p
    DEX
bla_p:
    CLC
    ADC MT0
    PHA
    TXA
    ADC MT1
    TAY
    PLA
    RTS
blt_add2:                       ; (MT2/MT3 + A, signed: A low, Y high)
    LDX #0
    CMP #$80
    BCC bla2_p
    DEX
bla2_p:
    CLC
    ADC MT2
    PHA
    TXA
    ADC MT3
    TAY
    PLA
    RTS

; ---- oExplosion's collision with oBoulder: 3 times rubble (4 numbers) and on rand(1,3)
; == 1 a rock at other.x + rand(0,15) - rand(0,15), y alike; 6 small rubble (24 numbers);
; the boulder gone (BLS 0). The rubble isn't made: its numbers only ----
bl_blast:
    LDA #3
bbl_l:
    PHA
    LDA #4
    JSR bbl_burn
    LDA #3                      ; rand(1,3) == 1
    JSR lr_rand
    CMP #0
    BNE bbl_n
    JSR bbl_rock
bbl_n:
    PLA
    SEC
    SBC #1
    BNE bbl_l
    LDA #24
    JSR bbl_burn
    LDX BLS
    DEX
    LDA #ET_NONE
    STA ETYP,X
    LDA #0
    STA EACT,X
    STA BLS
    RTS
bbl_burn:                       ; A numbers rand(0,15) (Y lost)
    PHA
    LDA #16
    JSR lr_rand
    PLA
    SEC
    SBC #1
    BNE bbl_burn
    RTS
bbl_rock:                       ; a rock (kind 0) at x + r - r, y + r - r
    LDX BLS
    DEX
    LDA EXL,X
    CLC
    ADC #16
    STA BIQXL
    LDA EXH,X
    ADC #0
    STA BIQXH
    LDA EYL,X
    CLC
    ADC #16
    STA BIQYL
    LDA EYH,X
    ADC #0
    STA BIQYH
    LDA #16
    JSR lr_rand
    CLC
    ADC BIQXL
    STA BIQXL
    BCC bbr_1
    INC BIQXH
bbr_1:
    LDA #16
    JSR lr_rand
    STA BLT
    LDA BIQXL
    SEC
    SBC BLT
    STA BIQXL
    BCS bbr_2
    DEC BIQXH
bbr_2:
    LDA #16
    JSR lr_rand
    CLC
    ADC BIQYL
    STA BIQYL
    BCC bbr_3
    INC BIQYH
bbr_3:
    LDA #16
    JSR lr_rand
    STA BLT
    LDA BIQYL
    SEC
    SBC BLT
    STA BIQYL
    BCS bbr_4
    DEC BIQYH
bbr_4:
    LDA #0
    STA BIQK
    LDA #SH_IMMAKE
    JMP th_call

; ---- gameStepEvent's moving solids (before the player's step): this step's pixels from
; xVel, yVel and the time this step will have (TIMEL + 1: pl_step counts it), kept for
; its moveTo; the boulder moved by them, no solid tested (the player near: G3-4) ----
bl_ms:
    LDA EK
    PHA
    LDX BLS
    DEX
    STX EK
    INC TIMEL
    BNE blms_t
    INC TIMEH
blms_t:
    JSR en_load
    JSR scr_ldx                 ; (approximatelyZero: -0.1 < v < 0.1, then 0)
    JSR blm_az
    JSR scr_stx
    JSR scr_ldy
    JSR blm_az
    JSR scr_sty
    JSR scr_ldx
    JSR scr_steps
    LDA MVN
    STA BLMX
    JSR scr_ldy
    JSR scr_steps
    LDA MVN
    STA BLMY
    LDA TIMEL
    BNE blms_u
    DEC TIMEH
blms_u:
    DEC TIMEL
    JSR blm_near                ; the player near: a pixel at a time (his tests meet the
    BCC blms_pl                 ;   boulder where it is: its slot kept up to date)
    JSR blm_px
    JMP blms_s0
blms_pl:
    JSR blm_plain
blms_s0:
    LDA BLMX                    ; (moved: what rests on things looks again)
    ORA BLMY
    BEQ blms_s1
    JSR rest_clear
blms_s1:
    JSR en_store
    PLA
    STA EK
    RTS
blm_plain:
    LDX EK                      ; x += xVelInteger
    LDA EVXH,X
    BMI blms_xl
    LDA EXCL
    CLC
    ADC BLMX
    STA EXCL
    BCC blms_y
    INC EXCH
    BNE blms_y
blms_xl:
    LDA EXCL
    SEC
    SBC BLMX
    STA EXCL
    BCS blms_y
    DEC EXCH
blms_y:
    LDA EVYH,X                  ; y += yVelInteger
    BMI blms_yu
    LDA EYCL
    CLC
    ADC BLMY
    STA EYCL
    BCC blms_s
    INC EYCH
    BNE blms_s
blms_yu:
    LDA EYCL
    SEC
    SBC BLMY
    STA EYCL
    BCS blms_s
    DEC EYCH
blms_s:
    RTS
blm_az:                         ; SCV: |SCV| < 0.1 (magnitude under $00.199A): 0
    LDA SCVH
    BEQ baz_p
    CMP #$FF
    BNE baz_r
    LDA SCVL                    ; (negative: SCVM.SCVL >= $E667)
    CMP #$67
    LDA SCVM
    SBC #$E6
    BCC baz_r
    BCS baz_z
baz_p:
    LDA SCVL
    CMP #$9A
    LDA SCVM
    SBC #$19
    BCS baz_r
baz_z:
    LDA #0
    STA SCVL
    STA SCVM
    STA SCVH
baz_r:
    RTS

; ---- carry set: its box widened by its pixels and 3 meets the player's (lb .. rb, tb ..
; bb: x - 5 .. x + 5, y - TBOFF .. y + 8) ----
blm_near:
    LDA PXL
    SEC
    SBC #5
    STA QX1L
    LDA PXH
    SBC #0
    STA QX1H
    LDA PXL
    CLC
    ADC #5
    STA QX2L
    LDA PXH
    ADC #0
    STA QX2H
    LDA PYL
    SEC
    SBC TBOFF
    STA QY1L
    LDA PYH
    SBC #0
    STA QY1H
    LDA PYL
    CLC
    ADC #8
    STA QY2L
    LDA PYH
    ADC #0
    STA QY2H
    LDA BLMX
    CLC
    ADC #3
    STA BLWX
    LDA BLMY
    CLC
    ADC #3
    STA BLWY
    JMP bl_wmeets

; ---- carry set: the query box (QX1 .. QX2, QY1 .. QY2) meets its working box (EXC, EYC ..
; + 31) widened by BLWX, BLWY ----
bl_wmeets:
    LDA EXCL                    ; QX2 >= EXC - BLWX
    SEC
    SBC BLWX
    STA BT0
    LDA EXCH
    SBC #0
    STA BT1
    LDA QX2L
    SEC
    SBC BT0
    LDA QX2H
    SBC BT1
    BMI blw_no
    LDA EXCL                    ; QX1 <= EXC + 31 + BLWX
    CLC
    ADC #31
    STA BT0
    LDA EXCH
    ADC #0
    STA BT1
    LDA BT0
    CLC
    ADC BLWX
    STA BT0
    LDA BT1
    ADC #0
    STA BT1
    LDA BT0
    SEC
    SBC QX1L
    LDA BT1
    SBC QX1H
    BPL blw_y
blw_no:                         ; (here: the branches before and after reach it)
    CLC
    RTS
blw_y:
    LDA EYCL                    ; QY2 >= EYC - BLWY
    SEC
    SBC BLWY
    STA BT0
    LDA EYCH
    SBC #0
    STA BT1
    LDA QY2L
    SEC
    SBC BT0
    LDA QY2H
    SBC BT1
    BMI blw_no
    LDA EYCL                    ; QY1 <= EYC + 31 + BLWY
    CLC
    ADC #31
    STA BT0
    LDA EYCH
    ADC #0
    STA BT1
    LDA BT0
    CLC
    ADC BLWY
    STA BT0
    LDA BT1
    ADC #0
    STA BT1
    LDA BT0
    SEC
    SBC QY1L
    LDA BT1
    SBC QY1H
    BMI blw_no
    SEC
    RTS

; ---- the character tests against its box (unwidened): carry set if met ----
blm_cr:                         ; isCollisionCharacterRight(1): column x - 6, rows tb .. bb - 1
    LDA #$FA
    JMP blm_col
blm_cl:                         ; isCollisionCharacterLeft(1): column rb (x + 5)
    LDA #5
blm_col:
    STA MT0
    LDX #0
    CMP #$80
    BCC blmc_p
    DEX
blmc_p:
    CLC
    ADC PXL
    STA QX1L
    STA QX2L
    TXA
    ADC PXH
    STA QX1H
    STA QX2H
    LDA PYL
    SEC
    SBC TBOFF
    STA QY1L
    LDA PYH
    SBC #0
    STA QY1H
    LDA PYL
    CLC
    ADC #7
    STA QY2L
    LDA PYH
    ADC #0
    STA QY2H
    JMP blm_q0
blm_ct1:                        ; isCollisionCharacterTop(1): row bb (y + 8), columns lb .. rb - 1
    LDA #8
    JMP blm_row
blm_ct2:                        ; isCollisionCharacterTop(2): row bb + 1
    LDA #9
    JMP blm_row
blm_cb:                         ; isCollisionCharacterBottom(1): row tb - 1
    LDA #0
    SEC
    SBC TBOFF
    SEC
    SBC #1
blm_row:
    LDX #0
    CMP #$80
    BCC blmr_p
    DEX
blmr_p:
    CLC
    ADC PYL
    STA QY1L
    STA QY2L
    TXA
    ADC PYH
    STA QY1H
    STA QY2H
    LDA PXL
    SEC
    SBC #5
    STA QX1L
    LDA PXH
    SBC #0
    STA QX1H
    LDA PXL
    CLC
    ADC #4
    STA QX2L
    LDA PXH
    ADC #0
    STA QX2H
blm_q0:
    LDA #0
    STA BLWX
    STA BLWY
    JMP bl_wmeets

; ---- a pixel at a time (the player near) ----
blm_px:
    LDA BLMX                    ; x
    STA BLN
    BNE blmp_x0
    JMP blmp_y
blmp_x0:
    LDX EK
    LDA EVXH,X
    BMI blmp_l
blmp_r:
    JSR blm_cr                  ; his left side on it: pushed, unless a solid at his right
    BCC blmp_r1
    LDA TBOFF
    STA VTOP
    JSR col_right_v
    BNE blmp_y                  ; (stuck: it stops here)
    INC PXL
    BNE blmp_r1
    INC PXH
blmp_r1:
    INC EXCL
    BNE blmp_r2
    INC EXCH
blmp_r2:
    JSR en_store
    DEC BLN
    BNE blmp_r
    BEQ blmp_y
blmp_l:
    JSR blm_cl
    BCC blmp_l1
    LDA TBOFF
    STA VTOP
    JSR col_left_v
    BNE blmp_y
    LDA PXL
    BNE blmp_l0
    DEC PXH
blmp_l0:
    DEC PXL
blmp_l1:
    LDA EXCL
    BNE blmp_l2
    DEC EXCH
blmp_l2:
    DEC EXCL
    JSR en_store
    DEC BLN
    BNE blmp_l
blmp_y:
    LDA BLMY                    ; y
    STA BLN
    BEQ blmp_r0
    LDX EK
    LDA EVYH,X
    BMI blmp_u
blmp_d:
    JSR blm_ct2                 ; on its top: down a pixel unless on something else
    BCC blmp_d0
    LDA BLS                     ; (the boulder out of his test: the original moves it
    PHA                         ;   5 down for it)
    LDA #0
    STA BLS
    JSR col_bot
    TAY
    PLA
    STA BLS
    TYA
    BNE blmp_dn
    JSR blm_pyd
    JMP blmp_dn
blmp_d0:
    JSR blm_cb                  ; under it: pushed down, or it stops (he stands on something)
    BCC blmp_dn
    JSR col_bot
    BNE blmp_r0
    JSR blm_pyd
blmp_dn:
    INC EYCL
    BNE blmp_d1
    INC EYCH
blmp_d1:
    JSR en_store
    DEC BLN
    BNE blmp_d
blmp_r0:
    RTS
blmp_u:
    JSR blm_ct1                 ; on its top: lifted, or it stops (something above him)
    BCC blmp_u0
    JSR col_top
    BNE blmp_r0
    LDA PYL
    BNE blmp_u1
    DEC PYH
blmp_u1:
    DEC PYL
blmp_u0:
    JSR blm_cb                  ; under it, jumping: yVel -2, jumpTime the most
    BCC blmp_un
    LDA JTIME
    CMP #10
    BCS blmp_un
    LDA #0
    STA YVL
    LDA #$FE
    STA YVH
    LDA #$FF
    STA PSTRT
    LDA #10
    STA JTIME
blmp_un:
    LDA EYCL
    BNE blmp_u2
    DEC EYCH
blmp_u2:
    DEC EYCL
    JSR en_store
    DEC BLN
    BNE blmp_u
    RTS
blm_pyd:
    INC PYL
    BNE blmy_r
    INC PYH
blmy_r:
    RTS

; ---- its step (oBoulder's step) ----
bl_step:
    LDA BLS                     ; (its own tests leave it out: BLS 0 while they run)
    PHA
    LDA #0
    STA BLS
    JSR bl_step2
    PLA
    STA BLS
    RTS
bl_step2:
    LDA BLMX                    ; moveTo(xVel, yVel): this step's pixels, against solids
    STA MVN
    BEQ bls_y
    LDX EK
    LDA EVXH,X
    BMI bls_l
bls_r:
    LDA EBT
    CLC
    ADC #5
    STA ET0
    LDA EBR
    JSR eline_v
    BNE bls_y
    INC EXCL
    BNE bls_r1
    INC EXCH
bls_r1:
    DEC MVN
    BNE bls_r
    BEQ bls_y
bls_l:
    LDA EBT
    CLC
    ADC #5
    STA ET0
    LDA EBL
    SEC
    SBC #1
    JSR eline_v
    BNE bls_y
    LDA EXCL
    BNE bls_l1
    DEC EXCH
bls_l1:
    DEC EXCL
    DEC MVN
    BNE bls_l
bls_y:
    LDA BLMY
    STA MVN
    BEQ bls_g
    LDX EK
    LDA EVYH,X
    BMI bls_u
bls_d:
    JSR ecol_bot
    BNE bls_g
    INC EYCL
    BNE bls_d1
    INC EYCH
bls_d1:
    DEC MVN
    BNE bls_d
    BEQ bls_g
bls_u:
    JSR ecol_top
    BNE bls_g
    LDA EYCL
    BNE bls_u1
    DEC EYCH
bls_u1:
    DEC EYCL
    DEC MVN
    BNE bls_u
bls_g:
    LDX EK                      ; yVel < 8: + 0.6 ($9999: the doubles' pixels from rest)
    LDA EVYH,X
    BMI bls_ga
    CMP #8
    BCS bls_e
bls_ga:
    LDA ECYH,X
    CLC
    ADC #$99
    STA ECYH,X
    LDA EVYL,X
    ADC #$99
    STA EVYL,X
    LDA EVYH,X
    ADC #0
    STA EVYH,X
bls_e:
    LDA EVXH,X                  ; the room's edges: x - 17 <= 16 moving left (slot x <= 17)
    BPL bls_er                  ;   x + 1, xVel reversed; x + 17 >= 656 moving right
    LDA EXCH                    ;   (slot x >= 623): x - 1, reversed
    BNE bls_t
    LDA EXCL
    CMP #18
    BCS bls_t
    INC EXCL
    BNE bls_rev
bls_er:
    LDA EVXH,X
    ORA EVXL,X
    ORA ECYL,X
    BEQ bls_t
    LDA EXCL
    CMP #<623
    LDA EXCH
    SBC #>623
    BCC bls_t
    LDA EXCL
    BNE bls_er1
    DEC EXCH
bls_er1:
    DEC EXCL
bls_rev:
    JSR scr_ldx
    JSR scr_neg
    JSR scr_stx
bls_t:
    JSR ecol_top                ; a ceiling, rising: yVel * -0.8
    BEQ bls_b
    LDX EK
    LDA EVYH,X
    BPL bls_b
    JSR scr_ldy
    LDX #1                      ; (0.8)
    JSR bl_mul
    JSR scr_neg
    JSR scr_sty
bls_b:
    JSR ecol_bot                ; on the ground
    BNE bls_bg
    JMP bls_side
bls_bg:
    LDX EK                      ; yVel > 3: * -0.3; else 0
    LDA EVYH,X
    BMI bls_b0
    CMP #3
    BCC bls_b0
    BNE bls_b3
    LDA EVYL,X
    ORA ECYH,X
    BEQ bls_b0
bls_b3:
    JSR scr_ldy
    LDX #2                      ; (0.3)
    JSR bl_mul
    JSR scr_neg
    JSR scr_sty
    JMP bls_fr
bls_b0:
    LDA #0
    STA EVYH,X
    STA EVYL,X
    STA ECYH,X
bls_fr:
    LDX EK                      ; xVel * 0.99 (64881)
    LDA EVXH,X
    ORA EVXL,X
    ORA ECYL,X
    BEQ bls_fz
    JSR scr_ldx
    LDX #0                      ; (0.99)
    JSR bl_mul
    JSR scr_stx
    LDX EK
bls_fz:
    LDA ESPR,X                  ; not bounced and xVel 0: 4.5 toward the player, bounced
    BNE bls_h
    LDA EVXH,X
    ORA EVXL,X
    ORA ECYL,X
    BNE bls_h
    LDA #1
    STA ESPR,X
    LDA #0
    STA ECYL,X
    LDA #$80
    STA EVXL,X
    LDA #4
    STA EVXH,X
    LDA PXL                     ; (oPlayer1.x < x: -4.5; x the slot + 16)
    SEC
    SBC #16
    STA MT0
    LDA PXH
    SBC #0
    STA MT1
    LDA MT0
    CMP EXCL
    LDA MT1
    SBC EXCH
    BCS bls_h
    JSR scr_ldx
    JSR scr_neg
    JSR scr_stx
bls_h:
    LDX EK                      ; |xVel| < 0.5: 0
    JSR scr_ldx
    LDA SCVH
    BPL bls_hp
    JSR scr_neg
bls_hp:
    LDA SCVH
    BNE bls_side
    LDA SCVM
    BMI bls_side
    LDX EK
    LDA #0
    STA EVXH,X
    STA EVXL,X
    STA ECYL,X
bls_side:
    LDA #16                     ; not on a solid at (x, y + 16): a solid in its left box
    LDY #32                     ;   (x - 16 .. x - 8) and not its right (x + 8 .. x + 16):
    JSR ept_solid               ;   x + 1; the other way: x - 1
    BNE bls_look
    LDA #0
    JSR bls_box
    STA BLT
    LDA #24
    JSR bls_box
    CMP BLT
    BEQ bls_look
    LDA BLT
    BEQ bls_sl
    INC EXCL
    BNE bls_look
    INC EXCH
    BNE bls_look
bls_sl:
    LDA EXCL
    BNE bls_sl1
    DEC EXCH
bls_sl1:
    DEC EXCL
bls_look:
    LDX EK                      ; its look: RotateL moving left, RotateR right, else
    LDA #0                      ;   sBoulder; image_index + |xVel| / 5 (the end step's)
    LDY EVXH,X
    BMI bls_lkl
    TYA
    ORA EVXL,X
    ORA ECYL,X
    BEQ bls_lk
    LDA #BL_RIGHT
    BNE bls_lk
bls_lkl:
    LDA #BL_LEFT
bls_lk:
    STA EFACE,X
    JSR scr_ldx                 ; |xVel| * 0.2 (13107) added to image_index (8.8)
    LDA SCVH
    BPL bls_ip
    JSR scr_neg
bls_ip:
    LDX #3                      ; (0.2)
    JSR bl_mul
    LDX EK
    LDA EANL,X
    CLC
    ADC SCVM
    STA EANL,X
    LDA EANH,X
    ADC SCVH
    AND #3
    STA EANH,X
    RTS
bls_box:                        ; A: the box's left from x - 16 (0 or 24); its 8 x 32 box
    CLC                         ;   (x - 16 + A .. + 8, y - 16 .. y + 16) against the
    ADC EXCL                    ;   solids: A 1 if met
    STA QX1L
    LDA EXCH
    ADC #0
    STA QX1H
    LDA QX1L
    CLC
    ADC #8
    STA QX2L
    LDA QX1H
    ADC #0
    STA QX2H
    LDA EYCL                    ; (two halves, y - 16 .. y and y .. y + 16: box_map
    STA QY1L                    ;   looks at 2 x 2 cells at most)
    LDA EYCH
    STA QY1H
    LDA EYCL
    CLC
    ADC #16
    STA QY2L
    LDA EYCH
    ADC #0
    STA QY2H
    LDA #$FF
    STA BSKIP
    JSR box_solid
    BNE blb_1
    LDA QY2L
    STA QY1L
    LDA QY2H
    STA QY1H
    LDA EYCL
    CLC
    ADC #32
    STA QY2L
    LDA EYCH
    ADC #0
    STA QY2H
    JSR box_solid
    BEQ blb_0
blb_1:
    LDA #1
    RTS
blb_0:
    LDA #0
    RTS

; ---- SCV (signed 8.16) * (Y:A) / 65536, Y:A unsigned: SCV ----
bl_mul:                         ; SCV (signed 8.16) * a 24-bit fraction (BLK0-2, X: 0 for 0.99,
    LDA BLK0,X                  ;   1 0.8, 2 0.3, 3 0.2): the product's top 24 bits
    STA SCT0
    LDA BLK1,X
    STA SCT1
    LDA BLK2,X
    STA BLM2
    LDA SCVH
    STA BLT                     ; (its sign)
    BPL blmu_p
    JSR scr_neg
blmu_p:
    LDA #0
    STA SCQ0
    STA SCQ1
    STA SCQ2
    STA SCQ3
    STA SCQ4
    STA SCR0
    LDY #24
blmu_l:
    ASL SCQ0                    ; acc * 2, then + SCV if the multiplier's top bit
    ROL SCQ1
    ROL SCQ2
    ROL SCQ3
    ROL SCQ4
    ROL SCR0
    ASL SCT0
    ROL SCT1
    ROL BLM2
    BCC blmu_n
    LDA SCQ0
    CLC
    ADC SCVL
    STA SCQ0
    LDA SCQ1
    ADC SCVM
    STA SCQ1
    LDA SCQ2
    ADC SCVH
    STA SCQ2
    BCC blmu_n
    INC SCQ3
    BNE blmu_n
    INC SCQ4
    BNE blmu_n
    INC SCR0
blmu_n:
    DEY
    BNE blmu_l
    LDA SCQ2                    ; (rounded: + 2^23, so the steps don't drift low)
    CLC
    ADC #$80
    LDA SCQ3
    ADC #0
    STA SCQ3
    LDA SCQ4
    ADC #0
    STA SCQ4
    LDA SCR0
    ADC #0
    STA SCR0
    LDA SCQ3
    STA SCVL
    LDA SCQ4
    STA SCVM
    LDA SCR0
    STA SCVH
    LDA BLT
    BPL blmu_r
    JSR scr_neg
blmu_r:
    RTS
BLK0:                           ; 0.99, 0.8, 0.3, 0.2 as 24-bit fractions: low, middle, high
    .byte $A4,$CD,$CD,$33
BLK1:
    .byte $70,$CC,$CC,$33
BLK2:
    .byte $FD,$CC,$4C,$33

; ---- drawn (en_draw: slot EK): its frame's two parts ----
bl_draw:
    LDX EK
    LDA EANH,X                  ; RotateR's frame; RotateL's backwards; still: frame 0
    AND #3
    LDY EFACE,X
    BEQ bld_0
    CPY #BL_LEFT
    BNE bld_f
    EOR #3
    JMP bld_f
bld_0:
    LDA #0
bld_f:
    TAY
    LDA EXL,X
    STA MT0
    LDA EXH,X
    STA MT1
    LDA EYL,X
    STA MT2
    LDA EYH,X
    STA MT3
    JMP bl_two
bl_hole:                        ; the tiki head's hole (sGTHHole) over its cells
    JSR bl_tiki
    LDY #4
bl_two:                         ; frame Y's two parts at MT0/MT1, MT2/MT3 (x, y)
    STY BLT
    LDA MT1
    LSR A
    STA SXH
    LDA MT0
    ROR A
    STA SXL
    LDA MT2
    STA SYL
    LDA MT3
    STA SYH
    LDA BLG0,Y
    CPY #4                      ; (a boulder's frame: from the level's art's column)
    BCS blt_0
    ADC LVART
blt_0:
    STA SGLO
    LDA BLPW,Y
    STA SPW
    LDA BLP0,Y
    STA SPG
    JSR spr_emit
    LDA MT1
    LSR A
    STA SXH
    LDA MT0
    ROR A
    STA SXL
    LDA MT2
    CLC
    ADC #16
    STA SYL
    LDA MT3
    ADC #0
    STA SYH
    LDY BLT
    LDA BLG1,Y
    CPY #4
    BCS blt_1
    ADC LVART
blt_1:
    STA SGLO
    LDA BLPW,Y
    STA SPW
    LDA BLP1,Y
    STA SPG
    JMP spr_emit

; ---- (copies of bank 4's scarab helpers) ----
scr_ldx:
    LDX EK
    LDA EVXH,X
    STA SCVH
    LDA EVXL,X
    STA SCVM
    LDA ECYL,X
    STA SCVL
    RTS
scr_stx:
    LDX EK
    LDA SCVH
    STA EVXH,X
    LDA SCVM
    STA EVXL,X
    LDA SCVL
    STA ECYL,X
    RTS
scr_ldy:
    LDX EK
    LDA EVYH,X
    STA SCVH
    LDA EVYL,X
    STA SCVM
    LDA ECYH,X
    STA SCVL
    RTS
scr_sty:
    LDX EK
    LDA SCVH
    STA EVYH,X
    LDA SCVM
    STA EVYL,X
    LDA SCVL
    STA ECYH,X
    RTS

scr_neg:                        ; the speed worked: - itself
    LDA #0
    SEC
    SBC SCVL
    STA SCVL
    LDA #0
    SBC SCVM
    STA SCVM
    LDA #0
    SBC SCVH
    STA SCVH
    RTS
scr_steps:
    LDA SCVL
    STA MT0
    LDA SCVM
    STA MT1
    LDA SCVH
    STA MT2
    BPL scs_p
    LDA #0
    SEC
    SBC MT0
    STA MT0
    LDA #0
    SBC MT1
    STA MT1
    LDA #0
    SBC MT2
    STA MT2
scs_p:
    LDA MT2
    STA MVN
    LDA MT0
    ORA MT1
    BNE scs_f
    RTS
scs_f:
    LDA #0                      ; 2^17 / F: a 24-bit dividend, the quotient in its place
    STA SCQ0
    STA SCQ1
    STA SCR0
    STA SCR1
    LDA #2
    STA SCQ2
    LDY #24
scs_l:
    ASL SCQ0
    ROL SCQ1
    ROL SCQ2
    ROL SCR0
    ROL SCR1
    BCS scs_s                   ; (17 bits: over F)
    LDA SCR0
    CMP MT0
    LDA SCR1
    SBC MT1
    BCC scs_n
scs_s:
    LDA SCR0
    SEC
    SBC MT0
    STA SCR0
    LDA SCR1
    SBC MT1
    STA SCR1
    INC SCQ0
scs_n:
    DEY
    BNE scs_l
    LDA SCQ0                    ; n = (q + 1) / 2, at most $FFFF
    CLC
    ADC #1
    STA SCQ0
    LDA SCQ1
    ADC #0
    STA SCQ1
    LDA SCQ2
    ADC #0
    LSR A
    ROR SCQ1
    ROR SCQ0
    CMP #0
    BEQ scs_16
    LDA #$FF
    STA SCQ0
    STA SCQ1
scs_16:
    LDA SCQ1
    BNE scs_big
    LDA SCQ0                    ; n < 256: player.asm's time mod n
    JMP so_mod
scs_big:                        ; time mod n (16 bits)
    LDA TIMEL
    STA SCR0
    LDA TIMEH
    STA SCR1
    LDA #0
    STA MT2
    STA MT3
    LDY #16
scs_ml:
    ASL SCR0
    ROL SCR1
    ROL MT2
    ROL MT3
    BCS scs_ms                  ; (17 bits: over n)
    LDA MT2
    CMP SCQ0
    LDA MT3
    SBC SCQ1
    BCC scs_mn
scs_ms:
    LDA MT2
    SEC
    SBC SCQ0
    STA MT2
    LDA MT3
    SBC SCQ1
    STA MT3
scs_mn:
    DEY
    BNE scs_ml
    LDA MT2
    ORA MT3
    BNE scs_r
    INC MVN
scs_r:
    RTS
