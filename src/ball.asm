; ==========================================================================
; Kali's ball and chain (oBall, oChain: the altar's second punishment; the Mines' bank 5:
; after the generator in the game, in the free part of a test cart's image). Entries: the
; jumps after the generator's at $8000 (tools/stbuild.py puts them there), called with
; b5_call (src/game.asm).
;
; The ball is an item (kind IK_BALL, slot type ET_BALL: oItem's flight in bank 1's
; hv_step), then its own step here: 24 or more from the player (the distance between
; the two boxes, as distance_to_object), it takes his speed, swings back or slows. The
; player's step (kb_player, after the friction) holds him the same way. BALLS: the
; ball's slot + 1 (0: none; kaliPunish is KPUN). The four links hang between the two: no
; slots, worked out as they are drawn.
; ==========================================================================
KDX        = $47D3            ; the ball less the player: x, y, each within +-100
KDY        = $47D5            ;   (2 apart, as PXL and PYL)
KDJ        = $47D6            ; the link being drawn
KDN        = $47D7            ; 1: its first step still to come
BFB        = $4E27            ; (src/mines.asm's: the step's collision below)
IK_BALL    = 39               ; its item kind (tools/g1kinds.py)

; ---- a level's start (oLevel's create): what he carries, then the ball ----
kb_start:
    JSR ka_find
    LDA #SH_IMCARRY
    JSR th_call
    LDA #0
    STA BALLS
    LDA KPUN
    CMP #2
    BCC kbm_r
; ---- the ball made at the player ----
kb_new:
    LDX #3
kbm_l:
    LDA PXL,X
    STA IMQXL,X
    DEX
    BPL kbm_l
    LDA #IK_BALL
    STA IMQK
    LDA #SH_IMMAKE
    JSR th_call
    BCS kbm_r                 ; (no slot)
    LDA #0                    ; (its first step is this step's)
    STA ESTAT,X
    LDA #1
    STA KDN                   ; (myGrav 1 in it)
    INX
    STX BALLS
kbm_r:
    RTS

; ---- the ball at the player (the teleporter) ----
kb_tele:
    LDX BALLS
    BEQ kbm_r
    LDA PXL
    SEC
    SBC #8
    STA EXL-1,X
    LDA PXH
    SBC #0
    STA EXH-1,X
    LDA PYL
    SEC
    SBC #10
    STA EYL-1,X
    LDA PYH
    SBC #0
    STA EYH-1,X
    RTS

; ---- the altar defiled (oSacAltarLeft's destroy event), by kaliPunish, then + 1. Carry
; set: bank 0's part: X 0 the Kali head's spiders, 2 the ghost ----
kb_pun:
    LDX KPUN
    INC KPUN                  ; (at most 255)
    BNE kbp_1
    DEC KPUN
kbp_1:
    CPX #1
    BCC kbp_h
    BEQ kbp_b
    LDA GHE                   ; 2 on: dark and the ghost there already: the head's spiders
    LSR A
    LDA DKLV
    BEQ kbp_d
    BCC kbp_g
kbp_h:
    LDX #0
    SEC
    RTS
kbp_d:
    LDA #2                    ; dark from here on (2: its arrow traps don't glow)
    STA DKLV
    BCS kbp_n
kbp_g:
    LDX #2                    ; (carry: a ghost to make)
    SEC
    RTS
kbp_b:
    JSR kb_new
kbp_n:
    CLC
    RTS

; ---- the level's sacrificial altar: KALTC, KALTR, from Kali's head (one thing, made with
; it; its cell is the altar's left half's, its own place in its offsets); none: KALTC 0 ----
GOFF       = $7A40            ; (src/gen.asm's: the things, 6 bytes each; their count)
GNOFF      = $7E55
GO_KALI    = 5
ka_find:
    LDA #0
    STA KALTC
    LDA #<GOFF
    STA PTR2
    LDA #>GOFF
    STA PTR2+1
    LDX GNOFF
    BEQ kaf_r
kaf_l:
    LDY #0
    LDA (PTR2),Y
    CMP #GO_KALI
    BEQ kaf_y
    LDA PTR2
    CLC
    ADC #6
    STA PTR2
    BCC kaf_n
    INC PTR2+1
kaf_n:
    DEX
    BNE kaf_l
kaf_r:
    RTS
kaf_y:
    LDY #2
    LDA (PTR2),Y
    STA KALTC
    INY
    LDA (PTR2),Y
    STA KALTR
    RTS

; ---- oSacAltarLeft's step (each half's; bank 4's lv_step, while KALTC): in view (x past
; the view's x - 20 and short of its x + 324, y past its y - 20 and short of its y + 244),
; no solid at (x, y + 16): destroyed, as by a blast (bank 4's ex_altst) ----
EXQ        = $4E44            ; (src/mines2.asm's: a cell's column, row)
EXR        = $4E45
ka_step:
    LDX KALTR                 ; (the map: both halves' floors there, as nearly always)
    INX
    JSR ka_row
    AND (PTR),Y
    LSR A
    BCS kaf_r
    DEX                       ; the altar gone: no more
    JSR ka_row
    LSR A
    BCS kas_1
    LDA #0
    STA KALTC
    RTS
kas_1:
    LDA KALTC
    JSR kas_h
    LDA KALTC
    BEQ kas_r                 ; (both gone with the left one)
    CLC
    ADC #1
kas_h:                        ; the half at column A
    STA EXQ
    LDX #0
    JSR ka_16                 ; PTX = its x
    SEC
    SBC IVXL
    TAY
    LDA PTXH
    SBC IVXH
    BEQ kas_x
    CMP #1                    ; (0 .. 342: $156)
    BNE kas_r
    CPY #$57
    BCS kas_r
kas_x:
    LDA KALTR
    STA EXR
    LDX #PTYL-PTXL
    JSR ka_16                 ; PTY = its y
    SEC
    SBC IVYL
    TAY
    LDA PTYH
    SBC IVYH
    BEQ kas_y
    CMP #1                    ; (0 .. 262: $106)
    BNE kas_r
    CPY #7
    BCC kas_y
kas_r:
    RTS
kas_y:
    LDA PTYL                  ; + 16
    CLC
    ADC #16
    STA PTYL
    BCC kas_p
    INC PTYH
kas_p:
    LDX EXR                   ; a brick there?
    INX
    JSR ka_row
    LDY EXQ
    LDA (PTR),Y
    LSR A
    BCS kas_r
    LDX NBK                   ; a push block? (all the level's: pts_abs knows only those near
kas_q:                        ;   the player. An altar can be made on one)
    DEX
    BMI kas_o
    LDA PTXL
    SEC
    SBC BKXL,X
    TAY
    LDA PTXH
    SBC BKXH,X
    BNE kas_q
    CPY #16
    BCS kas_q
    LDA PTYL
    SEC
    SBC BKYL,X
    TAY
    LDA PTYH
    SBC BKYH,X
    BNE kas_q
    CPY #16
    BCS kas_q
    RTS
kas_o:
    LDX #1                    ; the boulder?
kas_i:
    LDA PTXL,X
    STA QX1L,X
    STA QX2L,X
    LDA PTYL,X
    STA QY1L,X
    STA QY2L,X
    DEX
    BPL kas_i
    JSR bl_meets
    BCS kas_e
    LDA GHE
    PHA
    LDA #102                  ; destroyed, with the other half: the defile
    JSR area2
    PLA                       ; (what it made steps from the next step, unlike a blast's,
    EOR GHE                   ;   after this step's: the ghost's bit 7, the ball's state's)
    LSR A
    BCC kas_g
    LDA GHE
    ORA #$80
    STA GHE
kas_g:
    LDX BALLS
    BEQ kas_c
    LDA KPUN                  ; (2 now: the ball just made)
    CMP #2
    BNE kas_c
    LDA #$80
    STA ESTAT-1,X
kas_c:
    LDA #0
    STA KALTC
    LDA #108                  ; the caches, as after a blast: what was in a brick now gone
    JSR b0_call               ;   (bank 0's br_look), the things at rest, the enemies'
    INC ENVG                  ;   cell cache, the push blocks at rest
    LDA #$FF
    STA NBCX
    LDX #15
    LDA #0
kas_b:
    STA BREST,X
    DEX
    BPL kas_b
kas_e:
    RTS

ka_row:                       ; A = the map at the altar's left half's column, row X; Y the
    LDA LMROWLO,X             ;   right half's
    STA PTR
    LDA LMROWHI,X
    STA PTR+1
    LDY KALTC
    LDA (PTR),Y
    INY
    RTS

ka_16:                        ; 16 A at PTX (X 0) or PTY: A its low byte
    STA PTXL,X
    LDA #0
    LDY #4
ka16_l:
    ASL PTXL,X
    ROL A
    DEY
    BNE ka16_l
    STA PTXH,X
    LDA PTXL,X
    RTS

; ---- KDX, KDY: the ball less the player ----
kb_rel:
    LDX BALLS
    DEX
    LDY #0
    JSR kbr_1
    TXA                       ; (EYL, EYH: 64 past EXL, EXH)
    CLC
    ADC #$40
    TAX
    LDY #2
kbr_1:
    LDA EXL,X
    CLC
    ADC KBO,Y
    STA MT0
    LDA EXH,X
    ADC #0
    STA MT1
    LDA MT0
    SEC
    SBC PXL,Y
    STA MT0
    LDA MT1
    SBC PXH,Y
    BMI kbr_n
    BNE kbr_h
    LDA MT0
    CMP #100
    BCC kbr_s
kbr_h:
    LDA #100
    BNE kbr_s
kbr_n:
    CMP #$FF
    BNE kbr_m
    LDA MT0
    CMP #$9C
    BCS kbr_s
kbr_m:
    LDA #$9C
kbr_s:
    STA KDX,Y
    RTS
KBO:
    .byte 8,0,10              ; (the slot's place from its x, y)

; ---- carry set: the ball 24 or more from the player (KDX, KDY too) ----
kb_far:
    JSR kb_rel
    JSR pl_bx                 ; BXL, BXR (X = PSPR)
    LDA PBT,X
    STA MT0
    LDA PBB,X
    STA MT1
    LDX KDY
    INX                       ; (its box: y - 4 .. y + 5)
    TXA
    JSR kb_gap
    PHA
    LDA BXL
    STA MT0
    LDA BXR
    STA MT1
    LDA KDX                   ; (x - 5 .. x + 4)
    JSR kb_gap
    TAX
    PLA
    CPX #24
    BCS kbf_r
    CMP KBT,X
kbf_r:
    RTS
kb_gap:                       ; A: how far A - 5 .. A + 4 is from MT0 .. MT1 (0: they meet)
    SEC
    SBC #5
    STA MT2
    SEC
    SBC MT1
    BPL kbg_r
    LDA MT0
    CLC
    SBC MT2
    SEC
    SBC #8
    BPL kbg_r
    LDA #0
kbg_r:
    RTS
KBT:                          ; the least gap across, by the other's: 24 in all
    .byte 24,24,24,24,24,24,24,23,23,23,22,22,21,21,20,19,18,17,16,15,14,12,10,7

kb_abs:                       ; A = |A|
    BPL kba_r
    EOR #$FF
    CLC
    ADC #1
kba_r:
    RTS

; ---- oBall's step, after oItem's (bank 1; slot EK, BFB its floor) ----
kb_step:
    JSR en_store
    LDA KDN                   ; its first step: myGrav 1 (then 0.6)
    BEQ kbs_1
    LDA #0
    STA KDN
    LDA BFB
    BNE kbs_1
    STA EVYL,X
    LDA #1
    STA EVYH,X
    LDA #$FF
    STA ESTRT,X
kbs_1:
    JSR kb_far
    LDX EK
    BCS kbs_f
    LDA BFB
    BEQ kbs_r
kbs_0:                        ; near him and on the floor: still
    LDA #0
    STA EVXL,X
    STA EVXH,X
kbs_r:
    RTS
kbs_f:
    LDA KDX
    JSR kb_abs
    CMP #24
    BCS kbs_p
    LDA BFB
    BEQ kbs_p
    LDA EVXH,X                ; above or below him, on the floor: xVel * 0.5, under 0.5: 0
    CMP #$80
    ROR A
    STA EVXH,X
    ROR EVXL,X
    TAY
    BEQ kbs_s
    INY
    BNE kbs_y
    LDA EVXL,X
    CMP #$81
    BCC kbs_y
    BCS kbs_z
kbs_s:
    LDA EVXL,X
    BMI kbs_y
kbs_z:
    JSR kbs_0
    BEQ kbs_y
kbs_p:                        ; drawn to him
    LDA KDX
    BEQ kbs_z
    LDA XVL
    ORA XVH
    BEQ kbs_o
    LDA XVH                   ; he moves away from it, and it's no higher: his speed
    EOR KDX
    BPL kbs_o
    LDA KDY
    BMI kbs_o
    LDA XVL
    STA EVXL,X
    LDA XVH
    STA EVXH,X
    JMP kbs_y
kbs_o:
    LDA EVXL,X
    ORA EVXH,X
    BEQ kbs_2
    LDA EVXH,X
    EOR KDX
    BMI kbs_y
    LDA #0                    ; away from him: xVel * -0.5
    SEC
    SBC EVXL,X
    STA EVXL,X
    LDA #0
    SBC EVXH,X
    CMP #$80
    ROR A
    STA EVXH,X
    ROR EVXL,X
    JMP kbs_y
kbs_2:
    LDA #2                    ; still: 2 toward him
    BIT KDX
    BMI kbs_3
    LDA #$FE
kbs_3:
    STA EVXH,X
kbs_y:
    LDA KDY                   ; he is above, 24 or more: yVel 0
    BMI kbs_e
    CMP #24
    BCC kbs_e
    LDA #0
    STA EVYL,X
    STA EVYH,X
    LDA #$FF
    STA ESTRT,X
kbs_e:
    RTS

; ---- the player held (characterStepEvent lines 899-926: his speeds after the friction) ----
kb_player:
    JSR kb_far
    BCC kbl_r
    LDA KDX
    JSR kb_abs
    CMP #25
    BCC kbl_y
    LDA XVH                   ; moving away across: xVel 0
    EOR KDX
    BPL kbl_y
    LDA #0
    STA XVL
    STA XVH
kbl_y:
    LDA KDY
    JSR kb_abs
    CMP #25
    BCC kbl_r
    LDA YVH
    EOR KDY
    BPL kbl_r                 ; (moving toward it)
    LDA YVL
    ORA YVH
    BEQ kbl_r
    LDA YVH
    BMI kbl_0                 ; rising: yVel 0
    LDY #K_R                  ; falling: he hangs, and swings under it unless the stick
    LDA KDX                   ;   holds him away
    BEQ kbl_f
    BMI kbl_1
    DEY                       ; (K_L)
kbl_1:
    TYA
    AND KEYS
    BNE kbl_f
    LDA XVL
    ORA XVH
    BEQ kbl_n
    LDA XVH
    EOR KDX
    BPL kbl_f
    LDA #0                    ; away from it: xVel * -0.25
    SEC
    SBC XVL
    STA XVL
    LDA #0
    SBC XVH
    LDX #2
kbl_q:
    CMP #$80
    ROR A
    ROR XVL
    DEX
    BNE kbl_q
    STA XVH
    JMP kbl_f
kbl_n:
    LDA #1                    ; still: 1 toward it
    BIT KDX
    BPL kbl_s
    LDA #$FF
kbl_s:
    STA XVH
kbl_f:
    LDA #0
    STA FALLT
kbl_0:
    LDA #0
    STA YVL
    STA YVH
kbl_r:
    RTS

; ---- the four links drawn (oChain: the ball's place + k quarters of the way to him;
; here his + j quarters of the way to the ball, j = 4 - k) ----
kb_draw:
    JSR kb_rel
    LDA #3
    STA KDJ
kbw_l:
    LDA KDX
    JSR kbw_q
    SEC
    SBC #4                    ; (the art from the sprite's x + 4, its origin 8, 8)
    LDY #0
    JSR kbw_a
    LSR A
    STA SXH
    LDA MT0
    ROR A
    STA SXL
    LDA KDY
    JSR kbw_q
    SEC
    SBC #8
    LDY #2
    JSR kbw_a
    STA SYH
    LDA MT0
    STA SYL
    LDA #KBGLO
    STA SGLO
    LDA #KBPW
    STA SPW
    LDA #KBPG
    STA SPG
    JSR spr_emit
    DEC KDJ
    BPL kbw_l
    RTS
kbw_q:                        ; A = A * KDJ / 4, down
    LDX KDJ
    BEQ kbq_0
    CPX #3
    BNE kbq_n
    STA MT1                   ; 3/4: less the quarter, up
    CLC
    ADC #3
    JSR kbq_4
    STA MT0
    LDA MT1
    SEC
    SBC MT0
    RTS
kbq_0:
    TXA
    RTS
kbq_n:
    CPX #2
    BEQ kbq_2
kbq_4:
    CMP #$80
    ROR A
kbq_2:
    CMP #$80
    ROR A
    RTS
kbw_a:                        ; the player's x (Y 0) or y (2) + A (signed): MT0, A high
    LDX #0
    CMP #$80
    BCC kbw_p
    DEX
    CLC
kbw_p:
    ADC PXL,Y
    STA MT0
    TXA
    ADC PXH,Y
    RTS

; ==========================================================================
; The level-complete room's ball and chain (oBall2, oChain2; called from
; src/transition.asm): it stays where it is till he is 24 away (the gap between the two
; boxes: 36 from it running, 34 standing), then it is 24 behind him. The four links hang
; between them. The ball and its links are one picture for each distance (0-17, 2 pixels
; each: tools/roomart.py ball_images), all put in MARIA's $5000 at the room's start
; (sh_clear zeroes it at the next load), and one header (TNLBL).
; ==========================================================================

; ---- the room's start: the tunnel man's RAM 0 ----
kb_rst:
    LDX #$13
    LDA #0
kzu_z:
    STA TMH,X
    DEX
    BPL kzu_z
    LDX #TNC_BL
    STX TNBC
    LDA #$FF                  ; (the pictures: at the first step)
    STA KDX
    RTS

; ---- a step, after his own ----
kb_rs:
    LDA KPUN
    CMP #2
    BCC kzu_r
    BIT KDX
    BPL kzg_m
    JSR kb_rp
kzg_m:
    LDX #18                   ; how far: 36 pixels running, 34 standing
    LDA TNPT
    BEQ kzg_s
    DEX
kzg_s:
    STX KDJ
    LDA TNPX                  ; (his x / 2: TNPX + 4)
    SEC
    SBC KDX
    CLC
    ADC #4
    CMP KDJ
    BCC kzg_d
    LDA TNPX
    SEC
    SBC #8
    STA KDX
    LDA #12
kzg_d:
    TAX
    LDA KRCL,X
    STA TNLBL
    LDA KRPW,X
    STA TNLBL+1
    LDA KDX
    SEC
    SBC #3
    STA TNLBL+3
    RTS
kzu_r:
    RTS

; ---- the pictures (at the first step, the tunnel man known). The light grey is palette
; 1's, his blue: with him there they are all in the wall's grey (KDJ: the colour bits
; kept), and the blue stays ----
kb_rp:
    LDX #$F0
    LDA TMH
    BNE kzu_g
    LDA #$08
    STA TNBC
    LDX #$FF
kzu_g:
    STX KDJ
    LDA #20                   ; the ball at x 40 (KDX: its x / 2)
    STA KDX
    LDA #KRC0                 ; lines 185-190: pages $56-$51 (the CPU's $D6-$D1)
    STA PTR
    LDA #$D6
    STA PTR+1
    LDA #<KRLN
    STA PTR2
    LDA #>KRLN
    STA PTR2+1
    LDX #6
kzu_p:
    LDY #KRN-1
kzu_c:
    LDA (PTR2),Y
    AND KDJ
    STA (PTR),Y
    DEY
    BPL kzu_c
    DEC PTR+1
    LDA PTR2
    CLC
    ADC #KRN
    STA PTR2
    BCC kzu_h
    INC PTR2+1
kzu_h:
    DEX
    BNE kzu_p
    LDY #17                   ; lines 183 and 184: the ball's own, in each picture
kzu_b:
    LDX KRCL,Y
    LDA KRTP
    AND KDJ
    STA $D800,X
    LDA KRTP+1
    AND KDJ
    STA $D801,X
    LDA KRTP+2
    AND KDJ
    STA $D802,X
    LDA KRTP+3
    AND KDJ
    STA $D700,X
    LDA KRTP+4
    AND KDJ
    STA $D701,X
    LDA KRTP+5
    AND KDJ
    STA $D702,X
    DEY
    BPL kzu_b
    RTS
