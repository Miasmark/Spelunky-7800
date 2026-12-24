; The web balls and the webs they leave (W9, G6-3; oWebBall, and oWeb with dying: off the
; grid, gone after 551 steps). Bank 0. Eight at most, the oldest out: a slot each, of type
; ET_FWEB, which every other pass leaves alone (its EACT stays 0; this file works out itself
; whether it is active), listed oldest first in WBLS (NWB of them, NWBW webs already).
; The slot: EXL/EXH, EYL/EYH the picture's corner (the ball's x, y less 8), EANL y's
; fraction; EVXH xVel (whole), EVYL/EVYH yVel; ESPR 0 the ball, 1 opening (sWebCreate, its
; frame in ECNT), 2 the web; EAL0/EAL1 the steps left; EHP yVel's steps, by fives; ESTAT
; bit 7 made in this step.
WFI        = $4FB5            ; the one in hand (kept while bank 1 looks at the items)
WFT0       = $4FB6            ; (wf_spit's numbers)
WFT1       = $4FB7
WFJ        = MP0              ; an inner loop's
WFX0       = $4E2B            ; an explosion's box (src/mines.asm's EXA0L .. EYA1H)
WFB0       = $4E3C            ; a box to test (its OB0L .. OC1H)
WF_LIFE    = 551            ; (12 - 0.02 a step, to 1: the original's sum a hair over at 550)
NWEB4      = $4FBF            ; (src/mines.asm's NWEB: webs on the grid)

; ---- the balls' and webs' step, then the balls' collisions and frames. Carry set: the ball
; in hand has met nothing yet: bank 1 looks at the items (CPL .. CPB), then wf_cont with
; carry set if it met one ----
wf_first:
    LDA #0
    STA WFI
wf_l:
    LDX WFI
    CPX NWB
    BCC wf_one
    CLC
    RTS
wf_one:
    LDA WBLS,X
    TAX
    STX EK
    JSR wf_act
    BCS wf_on
    JMP wf_n
wf_on:
    LDA ESPR,X
    CMP #2
    BNE wf_ball
    LDA EAL0,X                  ; a web: a step less
    BNE wf_w1
    DEC EAL1,X
wf_w1:
    DEC EAL0,X
    LDA EAL0,X
    ORA EAL1,X
    BNE wf_wn
    LDX WFI
    JSR wf_kill
    JMP wf_l
wf_wn:
    JMP wf_n
wf_ball:
    LDA ESTAT,X
    BPL wf_mv
    LDA #0
    STA ESTAT,X
    BEQ wf_col
wf_mv:
    LDY #0                      ; x + xVel
    LDA EVXH,X
    BPL wf_xp
    DEY
wf_xp:
    CLC
    ADC EXL,X
    STA EXL,X
    TYA
    ADC EXH,X
    STA EXH,X
    LDY #0                      ; y + yVel
    LDA EVYH,X
    BPL wf_yp
    DEY
wf_yp:
    LDA EANL,X
    CLC
    ADC EVYL,X
    STA EANL,X
    LDA EYL,X
    ADC EVYH,X
    STA EYL,X
    TYA
    ADC EYH,X
    STA EYH,X
    LDA EVYH,X                  ; yVel < 6: + 0.2 (51/256, each fifth 52)
    BMI wf_g
    CMP #6
    BCS wf_lf
wf_g:
    INC EHP,X
    LDA EHP,X
    CMP #5
    LDA #51
    BCC wf_g1
    LDA #0
    STA EHP,X
    LDA #52
wf_g1:
    CLC
    ADC EVYL,X
    STA EVYL,X
    BCC wf_lf
    INC EVYH,X
wf_lf:
    LDA EAL0,X                  ; its life over: opening
    BEQ wf_l0
    DEC EAL0,X
    JMP wf_col
wf_l0:
    LDA #1
    STA ESPR,X
wf_col:
    JSR wf_hits
    BCS wf_met
    SEC                         ; (nothing yet: the items, bank 1)
    RTS
wf_cont:
    LDY WFI                     ; (carry: it met one)
    LDX WBLS,Y
    BCC wf_an
wf_met:
    LDX EK                      ; met something: opening, still
    LDA #1
    STA ESPR,X
    LDA #0
    STA EVXH,X
    STA EVYL,X
    STA EVYH,X
    STA EHP,X
wf_an:
    LDA ESPR,X
    BEQ wf_n
    INC ECNT,X                  ; sWebCreate's five frames, then the web
    LDA ECNT,X
    CMP #5
    BCC wf_n
    LDA #2
    STA ESPR,X
    LDA #<WF_LIFE
    STA EAL0,X
    LDA #>WF_LIFE
    STA EAL1,X
    INC NWBW
wf_n:
    INC WFI
    JMP wf_l

; ---- slot X active (carry set): its 16 pixels in the view and 96 around it (oLevel) ----
wf_act:
    JSR s0_x15                ; MT = slot X's x + 15 (A low)
    SEC
    SBC AXBL
    STA MT0
    LDA MT1
    SBC AXBH
    CMP #2
    BCC wfa_y
    BNE wfa_no
    LDA MT0
    CMP #15
    BCS wfa_no
wfa_y:
    LDA EYL,X
    CLC
    ADC #15
    STA MT0
    LDA EYH,X
    ADC #0
    STA MT1
    LDA MT0
    SEC
    SBC AYBL
    STA MT0
    LDA MT1
    SBC AYBH
    BEQ wfa_ok
    CMP #1
    BNE wfa_no
    LDA MT0
    CMP #$BF
    BCS wfa_no
wfa_ok:
    SEC
    RTS
wfa_no:
    CLC
    RTS

; ---- the ball in slot EK: its box (3 .. 11 of 16; opening: all 16) into CPL .. CPB, against
; the solids, the webs and the enemies: carry set if it meets one ----
wf_hits:
    LDY #3
    LDA #8
    LDX EK
    PHA
    LDA ESPR,X
    BEQ wfh_b
    PLA
    LDY #0
    LDA #15
    PHA
wfh_b:
    STY WFT0
    TYA
    CLC
    ADC EXL,X
    STA CPLL
    LDA EXH,X
    ADC #0
    STA CPLH
    PLA
    STA WFT1
    CLC
    ADC CPLL
    STA CPRL
    LDA CPLH
    ADC #0
    STA CPRH
    LDA EYL,X
    CLC
    ADC WFT0
    STA CPTL
    LDA EYH,X
    ADC #0
    STA CPTH
    LDA #0                      ; (a row more with a fraction)
    CMP EANL,X
    LDA WFT1
    BCS wfh_f
    ADC #1
wfh_f:
    STA WFJ
    CLC
    ADC CPTL
    STA CPBL
    LDA CPTH
    ADC #0
    STA CPBH
    LDA EXL,X                   ; the solids: the box's corners
    STA EXCL
    EOR #$FF
    STA ECKXL
    LDA EXH,X
    STA EXCH
    LDA EYL,X
    STA EYCL
    LDA EYH,X
    STA EYCH
    LDA #0
    STA EBIG
    LDA WFJ
    PHA
    JSR en_near
    PLA
    CLC
    ADC WFT0
    PHA                         ; (the lowest row)
    TAY
    LDA WFT0
    JSR ept_solid
    BNE wfh_s1
    PLA
    PHA
    TAY
    LDA WFT0
    CLC
    ADC WFT1
    JSR ept_solid
    BNE wfh_s1
    LDA WFT0
    TAY
    JSR ept_solid
    BNE wfh_s1
    LDY WFT0
    TYA
    CLC
    ADC WFT1
    JSR ept_solid
wfh_s1:
    TAY
    PLA
    TYA
    BNE wfh_y
    LDA NWEB4                   ; the webs on the grid: the four corners' cells
    BEQ wfh_fw
    LDA CPTL
    STA MT0
    LDA CPTH
    JSR wfh_row
    BNE wfh_y
    LDA CPBL
    STA MT0
    LDA CPBH
    JSR wfh_row
    BNE wfh_y
wfh_fw:
    JSR wf_any                  ; the free ones
    BCS wfh_r
    LDX #0                      ; the enemies, active, but the giant spiders
wfh_e:
    CPX NEN
    BCS wfh_n
    LDY ETYP,X
    BEQ wfh_en
    CPY #ET_BOMB
    BCS wfh_en
    CPY #ET_GSP
    BEQ wfh_en
    LDA EACT,X
    BEQ wfh_en
    LDA EBOXB,Y
    CLC
    ADC ESPR,X
    TAY
    JSR ecl_box
    BCS wfh_r
wfh_en:
    INX
    JMP wfh_e
wfh_n:
    CLC
    RTS
wfh_y:
    SEC
wfh_r:
    RTS

wfh_row:                        ; the row at MT0 (A its high byte): a web in the cells of the
    STA MT1                     ;   box's left and right: Z clear
    JSR cell_of
    TAY
    LDA LMROWLO,Y
    STA PTR3
    LDA LMROWHI,Y
    STA PTR3+1
    LDA CPLL
    STA MT0
    LDA CPLH
    STA MT1
    JSR cell_of
    TAY
    LDA (PTR3),Y
    AND #64
    BNE wfr_r
    LDA CPRL
    STA MT0
    LDA CPRH
    STA MT1
    JSR cell_of
    TAY
    LDA (PTR3),Y
    AND #64
wfr_r:
    RTS

; ---- any web of the list whose box meets CPL .. CPB: carry set, WFJ its place ----
wf_any:
    LDX NWB
wfy_l:
    DEX
    BMI wfy_no
    STX WFJ
    LDA WBLS,X
    TAX
    LDA ESPR,X
    CMP #2
    BNE wfy_n
    JSR wf_meet
    BCS wfy_r
wfy_n:
    LDX WFJ
    JMP wfy_l
wfy_no:
    CLC
wfy_r:
    RTS

wf_meet:                        ; slot X's 16 pixels (a row more with a fraction) against
    LDA CPRL                    ;   CPL .. CPB (inclusive): carry set if they meet
    CMP EXL,X
    LDA CPRH
    SBC EXH,X
    BCC wfm_r
    JSR s0_x15                ; MT = slot X's x + 15 (A low)
    CMP CPLL
    LDA MT1
    SBC CPLH
    BCC wfm_r
    LDA CPBL
    CMP EYL,X
    LDA CPBH
    SBC EYH,X
    BCC wfm_r
    LDA EANL,X
    CMP #1
    LDA EYL,X
    ADC #15
    STA MT0
    LDA EYH,X
    ADC #0
    STA MT1
    LDA MT0
    CMP CPTL
    LDA MT1
    SBC CPTH
wfm_r:
    RTS

; ---- the list's X-th gone ----
wf_kill:
    LDY WBLS,X
    LDA ESPR,Y
    CMP #2
    BNE wfk_b
    DEC NWBW
wfk_b:
    LDA #0
    STA ETYP,Y
    DEC NWB
wfk_l:
    CPX NWB
    BCS wfk_r
    LDA WBLS+1,X
    STA WBLS,X
    INX
    BNE wfk_l
wfk_r:
    RTS

; ---- the webs an explosion's box meets (bank 1's ex_webs), or the slash's (jr_whip: the box
; in CPL .. CPB): gone ----
wf_excut:
    LDX #1
wfc_x:
    LDA WFX0,X
    STA CPLL,X
    LDA WFX0+2,X
    STA CPRL,X
    LDA WFX0+4,X
    STA CPTL,X
    LDA WFX0+6,X
    STA CPBL,X
    DEX
    BPL wfc_x
wf_cut:
    JSR wf_any
    BCC wfc_r
    LDX WFJ
    JSR wf_kill
    JMP wf_cut
wfc_r:
    RTS

; ---- a thing's box (OB0 .. OC1) against the webs (bank 1's wb_box, bank 3's dm_web): carry
; set if it meets one ----
wf_stop:
    LDX #1
wfs_x:
    LDA WFB0,X
    STA CPLL,X
    LDA WFB0+2,X
    STA CPRL,X
    LDA WFB0+4,X
    STA CPTL,X
    LDA WFB0+6,X
    STA CPBL,X
    DEX
    BPL wfs_x
    JMP wf_any

; ---- the player's point in a web (each step, before his: gh_game): PINW its place + 1 ----
wf_pin:
    LDY #0
    STY PINW
wfp_l:
    CPY NWB
    BCS wfp_r
    LDX WBLS,Y
    INY
    LDA ESPR,X
    CMP #2
    BNE wfp_l
    LDA PXL
    SEC
    SBC EXL,X
    STA MT0
    LDA PXH
    SBC EXH,X
    BNE wfp_l
    LDA MT0
    CMP #16
    BCS wfp_l
    LDA #0                      ; (with a fraction, from the next row down)
    CMP EANL,X
    LDA PYL
    SBC EYL,X
    STA MT0
    LDA PYH
    SBC EYH,X
    BNE wfp_l
    LDA MT0
    CMP #16
    BCS wfp_l
    STY PINW
wfp_r:
    RTS
; ---- his jump out of it (pl_webjump): its life - 1, 50 steps' worth ----
wf_jump:
    LDX PINW
    LDY WBLS-1,X
    LDA EAL0,Y
    SEC
    SBC #50
    TAX
    LDA EAL1,Y
    SBC #0
    BCS wfj_1
    LDA #0
    TAX
wfj_1:
    STA EAL1,Y
    CPX #0                      ; (none left: gone at its own step)
    BNE wfj_2
    ORA #0
    BNE wfj_2
    INX
wfj_2:
    TXA
    STA EAL0,Y
    RTS

; ---- the giant spider (slot EK) squirts: a ball at (x + 16, y + 16), its numbers from her
; stream: yVel -(random(3) + 1), xVel rand(1,3) either way, life rand(20,100) ----
wf_spit:
    LDA #3
    JSR en_rand
    STA WFT0                    ; (the whole; its fraction the product's middle byte)
    LDX EK
    LDA ERNL,X
    ASL A
    LDA #0
    ROL A
    STA MT1                     ; (2 L + L >> 8)
    LDA ERNL,X
    ASL A
    CLC
    ADC ERNL,X
    LDA MT1
    ADC ERNH,X
    CLC
    ADC ERNH,X
    CLC
    ADC ERNH,X
    STA WFT1
    LDA WFT0                    ; yVel = -(1 + whole.fraction)
    CLC
    ADC #1
    STA WFT0
    LDA #0
    SEC
    SBC WFT1
    STA WFT1
    LDA #0
    SBC WFT0
    STA WFT0
    LDA #3                      ; xVel
    JSR en_rand
    CLC
    ADC #1
    PHA
    LDA #2
    JSR en_rand
    TAY
    PLA
    CPY #0
    BNE wsp_x
    EOR #$FF
    CLC
    ADC #1
wsp_x:
    PHA
    LDA #81                     ; life
    JSR en_rand
    CLC
    ADC #20
    PHA
    JSR wf_new
    BCS wsp_no
    PLA
    STA EAL0,X
    PLA
    STA EVXH,X
    LDA WFT1
    STA EVYL,X
    LDA WFT0
    STA EVYH,X
    LDY EK
    LDA EXL,Y                   ; (the picture's corner: 8 less)
    ADC #8
    STA EXL,X
    LDA EXH,Y
    ADC #0
    STA EXH,X
    LDA EYL,Y
    CLC
    ADC #8
    STA EYL,X
    LDA EYH,Y
    ADC #0
    STA EYH,X
    RTS
wsp_no:
    PLA
    PLA
    RTS

wf_new:                         ; a ball's slot (X) at the list's end; carry set: none
    LDA NWB
    CMP #8
    BCC wfn_1
    LDX #0                      ; (full: the oldest gone)
    JSR wf_kill
wfn_1:
    JSR en_new
    BCS wfn_r
    LDA #ET_FWEB
    STA ETYP,X
    LDA #$80
    STA ESTAT,X
    TXA
    LDY NWB
    STA WBLS,Y
    INC NWB
wfn_r:
    RTS

; ---- the web cannon fired (scrUseItem 346-396; bank 2's imu_gun): firing 0, not ducking: the
; flash at (x -+ 12, y), a ball at (x -+ 12, y - 2). It meets the cannon in his hands at once
; and opens there, so its speeds don't matter (five numbers drawn). Not hanging or climbing:
; yVel - 1, xVel a pixel back ----
wf_gun:
    LDA PFIRE
    BNE wfg_r
    LDA PSPR
    CMP #SP_DUCK
    BEQ wfg_r
    CMP #SP_CRAWL
    BNE wfg_go
wfg_r:
    RTS
wfg_go:
    LDA #1
    STA DZSN
    LDA PFACE
    CLC
    ADC #DZ_BLASTL
    STA DZSK
    LDY #$FF
    LDA #$F4
    LDX PFACE
    BEQ wfg_f
    LDY #0
    LDA #12
wfg_f:
    CLC
    ADC PXL
    STA DZSXL
    TYA
    ADC PXH
    STA DZSXH
    LDA PYL
    STA DZSYL
    LDA PYH
    STA DZSYH
    LDA #DZ_SPAWN
    JSR area2
    LDX #5
wfg_l:
    LDA #1
    JSR lr_rand
    DEX
    BNE wfg_l
    JSR wf_new
    BCS wfg_k
    LDA #20
    STA EAL0,X
    LDA DZSXL                   ; (the picture's corner: x - 8, y - 2 - 8)
    SEC
    SBC #8
    STA EXL,X
    LDA DZSXH
    SBC #0
    STA EXH,X
    LDA PYL
    SEC
    SBC #10
    STA EYL,X
    LDA PYH
    SBC #0
    STA EYH,X
wfg_k:
    LDA PST
    CMP #ST_HANG
    BEQ wfg_s
    CMP #ST_CLIMB
    BEQ wfg_s
    DEC YVH
    LDA #$FF                    ; (a new yVel run)
    STA PSTRT
    LDA PFACE
    BEQ wfg_kl
    DEC XVH
    JMP wfg_s
wfg_kl:
    INC XVH
wfg_s:
    LDA #20
    STA PFIRE
    LDA #SN_SHOTGUN
    JMP sfx_req

; ---- drawn: the webs (WFT0 2: build_spr's first, behind all; fading in three shades) or the
; balls (0: over all) ----
wf_dwebs:
    LDA #2
    BNE wfd_go
wf_dballs:
    LDA #0
wfd_go:
    STA WFT0
    LDX NWB
wfd_l:
    DEX
    BMI wfd_r
    STX WFI
    LDY WBLS,X
    LDA ESPR,Y
    AND #2
    CMP WFT0
    BNE wfd_n
    LDA EXH,Y
    LSR A
    STA SXH
    LDA EXL,Y
    ROR A
    STA SXL
    LDA EYL,Y
    STA SYL
    LDA EYH,Y
    STA SYH
    LDX #4                      ; its picture: the web, or the frame's
    LDA WFT0
    BNE wfd_p
    LDX ECNT,Y
wfd_p:
    LDA WBGLO,X
    STA SGLO
    LDA #WB_PG
    STA SPG
    LDX #0                      ; its shade
    LDA WFT0
    BEQ wfd_s
    LDA EAL1,Y                  ; (over 367, over 183 of the 550)
    CMP #1
    BCC wfd_s0
    BNE wfd_s
    LDA EAL0,Y
    CMP #111
    BCS wfd_s
    BCC wfd_s1
wfd_s0:
    LDA EAL0,Y
    CMP #183
    BCS wfd_s1
    INX
wfd_s1:
    INX
wfd_s:
    LDA WBPW,X
    STA SPW
    JSR spr_emit
wfd_n:
    LDX WFI
    JMP wfd_l
wfd_r:
    RTS

; ---- R7: runs of instructions that stood in several places (build/harness/patch_r7.py). Each
; leaves A, X, Y and the flags as the run did ----
s0_new:                       ; slot X made: its y's high byte, its random numbers, life 1
    STA EYH,X
    LDA LRNL
    STA ERNL,X
    LDA LRNH
    STA ERNH,X
    LDA #1
    STA EHP,X
    LDA #$FF
    STA ESTRT,X
    RTS
s0_qy:                        ; QX2H; QY1 = the player's top; A = PYL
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
    RTS
s0_y4:                        ; slot X's x's high byte, its y the player's - 4
    SBC #0
    STA EXH,X
    LDA PYL
    SEC
    SBC #4
    STA EYL,X
    LDA PYH
    SBC #0
    STA EYH,X
    RTS
s0_mt4:                       ; MT x 4
    ASL MT0
    ROL MT1
    ASL MT0
    ROL MT1
    RTS
s0_qx5:                       ; QX1 = the player's x - 5; A = PXL
    LDA PXL
    SEC
    SBC #5
    STA QX1L
    LDA PXH
    SBC #0
    STA QX1H
    LDA PXL
    CLC
    RTS
s0_bt:                        ; BT1 and the carry; A = BT0
    ADC #0
    STA BT1
    LDA BT0
    RTS
s0_eqx:                       ; SX and the worn thing's side
    LDX PFACE
    LDA SXL
    CLC
    ADC EQDXL,X
    STA SXL
    LDA SXH
    ADC EQDXH,X
    STA SXH
    RTS
s0_x15:                       ; MT = slot X's x + 15 (A low)
    LDA EXL,X
    CLC
    ADC #15
    STA MT0
    LDA EXH,X
    ADC #0
    STA MT1
    LDA MT0
    RTS
s0_vany:                      ; slot X moving? (Z)
    LDA EVXH,X
    ORA EVXL,X
    ORA ECYL,X
    RTS
s0_fbx2:                      ; MT = FBX / 2
    LDA FBXH
    CMP #$80
    ROR A
    STA MT1
    LDA FBXL
    ROR A
    STA MT0
    RTS
