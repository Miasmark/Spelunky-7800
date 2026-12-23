; ==========================================================================
; The fake bones and the skeleton's rise (G3-7; bank 0, after src/kali.asm). oFakeBones
; is a level thing (GOFF code GO_FAKEBONES, a still sprite): in view, the player within
; 8 of its y + 8 and 64 of its x + 8, its sprite sSkeletonCreateL (6 frames, speed 1);
; at the animation's end (the end of the 6th step from there) an oSkeleton at its x, y
; (an enemy made by a drawn sprite: its stream the level stream's state then, as a jar's
; spider), the bones gone. One rising at a time (FBE). Not built: the bones' fall (yVel +
; 0.2 while no solid at (x + 8, y + 16); y - 1 in one at (x + 8, y + 15)): they lie on
; the floor they were made on until a blast or the boulder takes it.
; The skeleton's own step: bank 1's skel_step.
; ==========================================================================
FBXL       = $4F0C            ; (temporaries: the scarab's ..; never at once) the bones'
FBXH       = $4F0D            ;   x, y, the found count
FBYL       = $4F0E
FBYH       = $4F0F
FBQ        = $4F10
SKST_IDLE  = 0                ; (bank 1's skel_step: IDLE counts ECNT down from 20)

; ---- the step (after the player's): each fake bones in view, the player near: the rise
sk_step:
    LDA #0
    STA FBQ
    LDA #<GOFF
    STA MT2
    LDA #>GOFF
    STA MT3
    LDX #0
sks_l:
    CPX GNOFF
    BCC sks_one
    LDA FBQ                     ; none in the level: not looked for again (FBF 1)
    BNE sks_some
    LDA #1
    STA FBF
    RTS
sks_some:
    LDA #2
    STA FBF
    RTS
sks_one:
    LDY #0
    LDA (MT2),Y
    CMP #GO_FAKEBONES
    BNE sks_n
    INC FBQ
    LDA FBE                     ; (one rising at a time)
    BNE sks_n
    TXA
    PHA
    JSR sk_xy
    JSR sk_near
    BCC sks_np
    PLA                         ; the rise: its entry + 1, the count from 0, the rise's
    PHA                         ;   frame 0 on its still sprite
    TAX
    INX
    STX FBE
    LDA #0
    STA FBC
    JSR sk_look
sks_np:
    PLA
    TAX
sks_n:
    LDA MT2
    CLC
    ADC #6
    STA MT2
    BCC sks_n2
    INC MT3
sks_n2:
    INX
    JMP sks_l

sk_xy:                          ; the entry at MT2/MT3: its x, y (16 c + d, d signed)
    LDY #2
    LDA (MT2),Y
    STA FBXL
    LDA #0
    STA FBXH
    JSR sk_m16x
    LDY #4
    LDA (MT2),Y
    JSR sk_addx
    LDY #3
    LDA (MT2),Y
    STA FBYL
    LDA #0
    STA FBYH
    ASL FBYL
    ROL FBYH
    ASL FBYL
    ROL FBYH
    ASL FBYL
    ROL FBYH
    ASL FBYL
    ROL FBYH
    LDY #5
    LDA (MT2),Y
    LDX #0
    CMP #$80
    BCC skx_y
    DEX
skx_y:
    CLC
    ADC FBYL
    STA FBYL
    TXA
    ADC FBYH
    STA FBYH
    RTS
sk_m16x:
    ASL FBXL
    ROL FBXH
    ASL FBXL
    ROL FBXH
    ASL FBXL
    ROL FBXH
    ASL FBXL
    ROL FBXH
    RTS
sk_addx:                        ; FBX + A (signed)
    LDX #0
    CMP #$80
    BCC ska_p
    DEX
ska_p:
    CLC
    ADC FBXL
    STA FBXL
    TXA
    ADC FBXH
    STA FBXH
    RTS

sk_near:                        ; carry set: in view (x > vx - 16, x < vx + 320, y > vy -
    LDA FBXL                    ;   16, y < vy + 240) and the player within 8 of y + 8
    SEC                         ;   and 64 of x + 8
    SBC VXL                     ; x - vx + 16 in 1 .. 335
    STA MT0
    LDA FBXH
    SBC VXH
    TAY
    LDA MT0
    CLC
    ADC #16
    STA MT0
    TYA
    ADC #0
    BMI skn_no
    BNE skn_xh
    LDA MT0
    BEQ skn_no
    JMP skn_y
skn_xh:
    CMP #1
    BNE skn_no
    LDA MT0
    CMP #<336
    BCS skn_no
skn_y:
    LDA FBYL                    ; y - vy + 16 in 1 .. 255
    SEC
    SBC OVYL
    STA MT0
    LDA FBYH
    SBC OVYH
    TAY
    LDA MT0
    CLC
    ADC #16
    STA MT0
    TYA
    ADC #0
    BNE skn_no
    LDA MT0
    BEQ skn_no
    LDA FBYL                    ; |py - (y + 8)| < 8: py - y - 8 + 7 in 0 .. 14
    CLC
    ADC #1                      ; (y + 8 - 7 = y + 1)
    STA MT0
    LDA FBYH
    ADC #0
    STA MT1
    LDA PYL
    SEC
    SBC MT0
    TAY
    LDA PYH
    SBC MT1
    BNE skn_no
    CPY #15
    BCS skn_no
    LDA FBXL                    ; |px - (x + 8)| < 64: px - x - 8 + 63 in 0 .. 126
    SEC
    SBC #55                     ; (x + 8 - 63 = x - 55)
    STA MT0
    LDA FBXH
    SBC #0
    STA MT1
    LDA PXL
    SEC
    SBC MT0
    TAY
    LDA PXH
    SBC MT1
    BNE skn_no
    CPY #127
    BCS skn_no
    SEC
    RTS
skn_no:
    CLC
    RTS

sk_look:                        ; the rising bones' still sprite: the rise's frame A (0-5)
    PHA                         ;   (its table entry by x / 2, y; FBX, FBY the bones')
    LDA FBXH
    CMP #$80
    ROR A
    STA MT1
    LDA FBXL
    ROR A
    STA MT0
    LDX #0
skl_l:
    CPX LVNOBJ
    BEQ skl_r
    LDA OXL,X
    CMP MT0
    BNE skl_n
    LDA OXH,X
    CMP MT1
    BNE skl_n
    LDA OYL,X
    CMP FBYL
    BNE skl_n
    LDA OYH,X
    CMP FBYH
    BNE skl_n
    PLA
    TAY
    LDA KRGLO,Y                 ; (from the level's art's column)
    CLC
    ADC LVART
    STA OGLO,X
    LDA KRPW,Y
    STA OPW,X
    LDA KRPG,Y
    STA OPG,X
    RTS
skl_n:
    INX
    JMP skl_l
skl_r:
    PLA
    RTS

; ---- the animation phase (bank 1's an_dz): the rise one frame on; past its last, the
; skeleton made and the bones gone ----
sk_anim:
    INC FBC                     ; image_index: 1 .. 5, then 6 is past the end
    LDX FBE
    DEX
    STX MT1
    LDA MT1                     ; (its entry: GOFF + 6 e)
    STA MT2
    LDA #0
    STA MT3
    ASL MT2
    ROL MT3
    LDA MT2
    STA MT0
    LDA MT3
    PHA
    ASL MT2
    ROL MT3
    LDA MT2
    CLC
    ADC MT0
    STA MT2
    PLA
    ADC MT3
    STA MT3
    LDA MT2
    CLC
    ADC #<GOFF
    STA MT2
    LDA MT3
    ADC #>GOFF
    STA MT3
    JSR sk_xy
    LDA FBC
    CMP #6
    BCS ska_end
    JMP sk_look                 ; (the frame shown: image_index, 1-5)
ska_end:
    LDA FBXH                    ; the still sprite hidden, the entry gone
    CMP #$80
    ROR A
    STA MT1
    LDA FBXL
    ROR A
    STA MT0
    LDA FBYL
    PHA
    LDA FBYH
    PHA
    LDY #0
    TYA
    STA (MT2),Y
    PLA
    STA MT3
    PLA
    STA MT2
    JSR obj_hide
    LDA #0
    STA FBE
    JSR en_new                  ; the skeleton: idle, counter 20, hp 1, its stream the
    BCS ska_r                   ;   level stream's state; facing left if px < x + 8
    LDA #ET_SKEL
    STA ETYP,X
    LDA FBXL
    STA EXL,X
    LDA FBXH
    STA EXH,X
    LDA FBYL
    STA EYL,X
    LDA FBYH
    STA EYH,X
    LDA LRNL
    STA ERNL,X
    LDA LRNH
    STA ERNH,X
    LDA #1
    STA EHP,X
    LDA #$FF
    STA ESTRT,X
    LDA #20
    STA ECNT,X
    LDA #SKST_IDLE
    STA ESTAT,X
    LDA FBXL                    ; px < x + 8: left (0), else right (1)
    CLC
    ADC #8
    STA MT0
    LDA FBXH
    ADC #0
    STA MT1
    LDA PXL
    CMP MT0
    LDA PXH
    SBC MT1
    LDA #0
    BCC ska_f
    LDA #1
ska_f:
    STA EFACE,X
    TAY                         ; its look: the stand (6 left, 12 right)
    LDA KSTAND,Y
    TAY
    LDA KRGLO,Y                 ; (from the level's art's column)
    CLC
    ADC LVART
    STA EN0GLO,X
    LDA KRPW,Y
    STA EN0PW,X
    LDA KRPG,Y
    STA EN0PG,X
ska_r:
    RTS
KSTAND:
    .byte 6,12
