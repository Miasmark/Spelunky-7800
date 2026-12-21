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
    JSR en_store
    PLA
    STA EK
    RTS

; ---- its step (oBoulder's step) ----
bl_step:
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
    LDA #$CD                    ; (0.8: 52429)
    LDY #$CC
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
    LDA #$CD                    ; (0.3: 19661)
    LDY #$4C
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
    LDA #$71
    LDY #$FD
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
    LDA #$33
    LDY #$33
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
    LDA EYCL
    STA QY1L
    LDA EYCH
    STA QY1H
    LDA EYCL
    CLC
    ADC #32
    STA QY2L
    LDA EYCH
    ADC #0
    STA QY2H
    LDA #$FF
    STA BSKIP
    JSR box_solid
    BEQ blb_0
    LDA #1
    RTS
blb_0:
    LDA #0
    RTS

; ---- SCV (signed 8.16) * (Y:A) / 65536, Y:A unsigned: SCV ----
bl_mul:
    STA SCT0
    STY SCT1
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
    LDY #16
blmu_l:
    ASL SCQ0                    ; acc * 2, then + SCV if the multiplier's top bit
    ROL SCQ1
    ROL SCQ2
    ROL SCQ3
    ROL SCQ4
    ASL SCT0
    ROL SCT1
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
blmu_n:
    DEY
    BNE blmu_l
    LDA SCQ2
    STA SCVL
    LDA SCQ3
    STA SCVM
    LDA SCQ4
    STA SCVH
    LDA BLT
    BPL blmu_r
    JSR scr_neg
blmu_r:
    RTS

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
