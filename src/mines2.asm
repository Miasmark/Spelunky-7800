; The Mines' second bank (bank 4 of the CPU's half): code that doesn't fit the first.
; Assembled at $8000 with the fixed bank's symbols (the RAM sprite block's image, here
; at first, is packed in bank 2 now). Called only through the fixed bank's area2 (A: an entry's offset),
; which has this bank in and the caller's back after; nothing here calls the first
; Mines bank, or anything that switches banks.
    .org $8000
    JMP gs_step                 ; 0: a giant spider's step (types 6, 7)
    JMP gs_anim                 ; 3: its animation (type 7)
    JMP gs_col                  ; 6: it meets the player (type 7)
    JMP gs_whip                 ; 9: a whip meets it (type 7)
    JMP gs_alarm                ; 12: its alarm 0 (type 7)
    JMP gs_draw                 ; 15: drawn (type 7: two 16-line parts)
    JMP scr_step                ; 18: a scarab's step (type 8)
    JMP scr_col                 ; 21: it meets the player
    JMP scr_anim                ; 24: its animation
    JMP xm_build                ; 27: GSOL's chunk masks (a level's start)
    JMP ex_near                 ; 30: the things near an explosion
    JMP br_add                  ; 33: a cell a blast destroyed
    JMP rope_draw               ; 36: the ropes' draw
    JMP bat_step                ; 39: a bat's step (type 2)
    JMP an_look                 ; 42: a snake's or a bat's frame (en_draw: slot EK)

; ==========================================================================
; The giant spider: hanging (oGiantSpiderHang, type 6: hp 10), loose (oGiantSpider,
; type 7). Loose: ESTAT status (0 idle, 1 bounce, 2 recover, 3 crawl, 5 squirt), ESPR its
; sprite (0 Flip, 1 sGiantSpider, 2 Jump, 3 Crawl, 4 Squirt), EANL its image_index in
; tenths, ECFL bit 2 image_speed 0.8 (else 0.4), EAL0 alarm 0, EAL1 whipped, ECYL/ECYH
; squirtTimer, ECNT the frame drawn (GSF*).
; ==========================================================================
ECFL       = $4F20
ECYL       = $4FC0
ECYH       = $4FE0
GS_IDLE    = 0
GS_BOUNCE  = 1
GS_RECOVER = 2
GS_CRAWL   = 3
GS_SQUIRT  = 5
GSDX       = $4F0C
GSDY       = $4F0D
GSCL       = $4F0E            ; the step's collisions: left, right, bottom, top
GSCR       = $4F0F
GSCB       = $4F10
GSCT       = $4F11
GSPX       = $4F12            ; |px - (x + 16)|, and px < x + 16
GSPL       = $4F13

gs_step:
    LDX EK
    LDA ETYP,X
    CMP #ET_GSPH
    BEQ gh_step
    JMP gl_step

; ---- hanging: in the view (-32 .. +0); in a solid at (x + 16, y + 8): hp 0; dead: gone
; (its gems and paste: not yet); hurt (hp < 10), nothing above (x, y - 16), or the player
; within 90, below it, within 8 of its middle: loose ----
gh_step:
    JSR gs_inview
    BCS gh_go
    RTS
gh_go:
    LDA #16
    LDY #8
    JSR ept_solid
    BEQ gh_hp
    LDX EK
    LDA #0
    STA EHP,X
gh_hp:
    LDX EK
    LDA EHP,X
    BEQ gh_die
    BPL gh_live
gh_die:
    JSR gs_gems
    LDX EK
    LDA #ET_NONE
    STA ETYP,X
    RTS
gh_live:
    CMP #10
    BCC gh_drop
    LDA #0
    LDY #$F0
    JSR ept_solid
    BEQ gh_drop
    JSR gs_dist                 ; within 90, below, within 8 of x + 16
    LDA GSDX
    CMP #90
    BCS gh_r
    JSR gs_d2
    CMP #<8100
    LDA MT1
    SBC #>8100
    BCS gh_r
    LDX EK
    LDA EYL,X                   ; py > y
    CMP PYL
    LDA EYH,X
    SBC PYH
    BCS gh_r
    JSR gs_pmid
    LDA GSPX
    CMP #8
    BCS gh_r
gh_drop:
    LDX EK                      ; loose (the same slot and stream): its create event
    LDA #ET_GSP
    STA ETYP,X
    LDA #0
    STA EVXL,X
    STA EVXH,X
    STA EVYL,X
    STA EVYH,X
    STA ESTAT,X
    STA ESPR,X
    STA EANL,X
    STA EANH,X
    STA EAL0,X
    LDA #$FF
    STA ESTRT,X
    LDA #10                     ; whipped 10
    STA EAL1,X
    LDA #4                      ; image_speed 0.8 (sGiantSpiderFlip)
    STA ECFL,X
    JSR gs_squirtt              ; squirtTimer = rand(100,1000)
    JMP gs_frame
gh_r:
    RTS

gs_squirtt:                     ; squirtTimer = rand(100,1000): 100 + 901 * s >> 16
    LDX EK
    LSR ERNH,X                  ; (the slot's stream: one step, as en_rand)
    ROR ERNL,X
    BCC gst_m
    LDA ERNH,X
    EOR #$B4
    STA ERNH,X
gst_m:
    LDA ERNL,X                  ; s * 901 >> 16: s * 900 + s, the top 16 bits of 26
    STA MT0
    LDA ERNH,X
    STA MT1
    LDA #0
    STA MP0
    STA MP1
    STA MT2
    STA MT3
    LDY #16                     ; 901 = $0385: (s * $385) >> 16 by shift-and-add
gst_l:
    LSR MT1
    ROR MT0
    BCC gst_n
    LDA MT2
    CLC
    ADC #$85
    STA MT2
    LDA MT3
    ADC #$03
    STA MT3
gst_n:
    LSR MT3
    ROR MT2
    ROR MP1
    ROR MP0
    DEY
    BNE gst_l
    LDX EK
    LDA MT2
    CLC
    ADC #100
    STA ECYL,X
    LDA MT3
    ADC #0
    STA ECYH,X
    RTS

; ---- loose ----
gl_step:
    JSR gs_inview
    BCS gl_go
    RTS
gl_go:
    JSR en_moveto
    LDA #3                      ; yVel += 0.3, at most 10
    JSR en_grav
    LDX EK                      ; whipped - 1
    LDA EAL1,X
    BEQ gl_w
    DEC EAL1,X
gl_w:
    LDA #16                     ; in a solid at (x + 16, y + 24): hp 0
    LDY #24
    JSR ept_solid
    BEQ gl_hp
    LDX EK
    LDA #0
    STA EHP,X
gl_hp:
    LDX EK
    LDA EHP,X
    BEQ gl_die
    BPL gl_live
gl_die:
    JSR gs_gems                 ; its gems (its paste: not yet)
    LDX EK
    LDA #ET_NONE
    STA ETYP,X
    RTS

; ---- dead (either kind): rand(1,3) big gems at (x + 16, y + 24), each rand(1,3) an
; emerald, a sapphire or a ruby, xVel rand(0,3) - rand(0,3), yVel -2 (its stream) ----
TRMXL      = $4F14            ; (a treasure made: src/things.asm's; the scarab's
TRMXH      = $4F15            ;   temporaries, never at once)
TRMYL      = $4F16
TRMYH      = $4F17
TRMK       = $4F18
TRMVX      = $4F19
TRMVY      = $4F1A
gs_gems:
    LDA #3
    JSR en_rand
    CLC
    ADC #1
    STA GSDX
gsg_l:
    LDA #3                      ; n: 1 emerald (kind 4), 2 sapphire (3), 3 ruby (2)
    JSR en_rand
    STA MT2
    LDA #4
    SEC
    SBC MT2
    STA TRMK
    LDA EXCL
    CLC
    ADC #16
    STA TRMXL
    LDA EXCH
    ADC #0
    STA TRMXH
    LDA EYCL
    CLC
    ADC #24
    STA TRMYL
    LDA EYCH
    ADC #0
    STA TRMYH
    LDA #4
    JSR en_rand
    STA TRMVX
    LDA #4
    JSR en_rand
    STA MT2
    LDA TRMVX
    SEC
    SBC MT2
    STA TRMVX
    LDA #$FE
    STA TRMVY
    LDA #SH_TRMAKE
    JSR th_call
    BCS gsg_n
    LDA #$80                    ; (made among the steps: its own from the next)
    STA ESTAT,X
gsg_n:
    DEC GSDX
    BNE gsg_l
    RTS
gl_live:
    JSR gs_flags
    LDA GSCR                    ; walls: right xVel 1, left xVel -1
    BEQ gl_c1
    LDA #1
    JSR gs_xv
gl_c1:
    LDA GSCL
    BEQ gl_c2
    LDA #$FF
    JSR gs_xv
gl_c2:
    LDA GSCT                    ; between floor and ceiling: crawling, toward the player
    BEQ gl_c3
    LDA GSCB
    BEQ gl_c3
    LDX EK
    LDA ESTAT,X
    CMP #GS_CRAWL
    BEQ gl_c3
    LDA #GS_CRAWL
    STA ESTAT,X
    JSR gs_toward1
gl_c3:
    JSR gs_dist                 ; dist
    LDX EK                      ; squirtTimer - 1
    LDA ECYL,X
    ORA ECYH,X
    BEQ gl_s
    LDA ECYL,X
    BNE gl_s1
    DEC ECYH,X
gl_s1:
    DEC ECYL,X
gl_s:
    LDA ESTAT,X
    BNE gl_n0
    LDA ESPR,X                  ; idle: sGiantSpider (unless flipping), alarm 0 rand(5,20),
    BEQ gl_i1                   ;   then squirt or recover
    LDA #1
    STA ESPR,X
gl_i1:
    LDA #16
    JSR en_rand
    CLC
    ADC #5
    LDX EK
    STA EAL0,X
    LDA ECYL,X
    ORA ECYH,X
    BNE gl_i2
    LDA #GS_SQUIRT
    STA ESTAT,X
    JMP gl_top
gl_i2:
    LDA #GS_RECOVER
    STA ESTAT,X
    JMP gl_top
gl_n0:
    CMP #GS_CRAWL
    BNE gl_n3
    LDA #3                      ; crawling: Crawl; out of the gap: idle; walls turn it
    STA ESPR,X
    LDA GSCT
    BEQ gl_c0
    LDA GSCB
    BEQ gl_c0
    LDA GSCR
    BEQ gl_cl
    LDA #$FF
    JSR gs_xv
    JMP gl_top
gl_cl:
    LDA GSCL
    BNE m2fb_001
    JMP gl_top
m2fb_001:
    LDA #1
    JSR gs_xv
    JMP gl_top
gl_c0:
    LDA #GS_IDLE
    STA ESTAT,X
    JMP gl_top
gl_n3:
    CMP #GS_SQUIRT
    BNE gl_n5
    LDA #4                      ; squirting: Squirt; at frame 5 with the timer out: its web
    STA ESPR,X                  ;   ball (not yet), squirtTimer = rand(100,1000)
    LDA EANL,X
    CMP #50
    BCS m2fb_002
    JMP gl_top
m2fb_002:
    LDA ECYL,X
    ORA ECYH,X
    BNE gl_top
    JSR gs_squirtt
    JMP gl_top
gl_n5:
    CMP #GS_RECOVER
    BNE gl_n2
    LDA GSCB                    ; recovering: on the ground, xVel 0
    BEQ gl_top
    LDA #0
    JSR gs_xv
    JMP gl_top
gl_n2:
    CMP #GS_BOUNCE              ; bouncing within 120: Jump; on the ground a leap
    BNE gl_idle
    LDA GSDX
    CMP #120
    BCS gl_idle
    JSR gs_d2
    CMP #<14400
    LDA MT1
    SBC #>14400
    BCS gl_idle
    LDX EK
    LDA #2
    STA ESPR,X
    LDA GSCB
    BEQ gl_top
    LDA #1
    STA ESPR,X
    LDA #4                      ; yVel = -rand(3,6)
    JSR en_rand
    CLC
    ADC #3
    EOR #$FF
    CLC
    ADC #1
    JSR gs_yv
    JSR gs_toward25             ; xVel +-2.5 toward the player
    LDA #4                      ; rand(1,4) == 1: idle, still
    JSR en_rand
    CMP #0
    BNE gl_top
    LDX EK
    LDA #GS_IDLE
    STA ESTAT,X
    LDA #0
    JSR gs_xv
    LDA #0
    JSR gs_yv
    JMP gl_top
gl_idle:
    LDX EK                      ; (anything else: idle)
    LDA #GS_IDLE
    STA ESTAT,X
gl_top:
    LDA GSCT                    ; a ceiling: yVel 1
    BNE m2fb_003
    JMP gs_frame
m2fb_003:
    LDA #1
    JSR gs_yv
    JMP gs_frame

; ---- alarm 0 (not squirting): bouncing, Jump; on the ground sGiantSpider, yVel
; -rand(2,5), xVel 2.5 toward the player ----
gs_alarm:
    LDX EK
    LDA ESPR,X
    CMP #4
    BEQ gsa_r
    LDA #GS_BOUNCE
    STA ESTAT,X
    LDA #2
    STA ESPR,X
    JSR ecol_bot
    BEQ gsa_r
    LDX EK
    LDA #1
    STA ESPR,X
    LDA #4
    JSR en_rand
    CLC
    ADC #2
    EOR #$FF
    CLC
    ADC #1
    JSR gs_yv
    JSR gs_toward25
gsa_r:
    JMP gs_frame

gs_flags:                       ; the four collisions (its bounds: the type's)
    JSR ecol_left
    STA GSCL
    JSR ecol_right
    STA GSCR
    JSR ecol_bot
    STA GSCB
    JSR ecol_top
    STA GSCT
    LDX EK
    RTS

gs_xv:                          ; xVel = A (whole, signed)
    LDX EK
    STA EVXH,X
    LDA #0
    STA EVXL,X
    RTS
gs_yv:                          ; yVel = A (whole, signed), a new run
    LDX EK
    STA EVYH,X
    LDA #0
    STA EVYL,X
    LDA #$FF
    STA ESTRT,X
    RTS
gs_toward1:                     ; xVel -1 if the player is left of x + 16, else 1
    JSR gs_pmid
    LDA #1
    LDY GSPL
    BEQ gtw_1
    LDA #$FF
gtw_1:
    JMP gs_xv
gs_toward25:                    ; xVel -2.5 if the player is left of x + 16, else 2.5
    JSR gs_pmid
    LDX EK
    LDA #$80
    STA EVXL,X
    LDA #2
    LDY GSPL
    BEQ gtw_2
    LDA #$80                    ; -2.5 = $FD80
    STA EVXL,X
    LDA #$FD
gtw_2:
    STA EVXH,X
    RTS

gs_pmid:                        ; GSPX = |px - (x + 16)| (to 255), GSPL = 1 if px < x + 16
    LDX EK
    LDA EXL,X
    CLC
    ADC #16
    STA MT0
    LDA EXH,X
    ADC #0
    STA MT1
    LDA #0
    STA GSPL
    LDA PXL
    SEC
    SBC MT0
    STA MT0
    LDA PXH
    SBC MT1
    STA MT1
    BPL gpm_p
    INC GSPL
gpm_p:
    JSR abs_mt
    LDA MT1
    BEQ gpm_s
    LDA #$FF
    STA MT0
gpm_s:
    LDA MT0
    STA GSPX
    RTS

gs_inview:                      ; its view test: x - (VX - 32) in 1 .. 351, y - (OVY - 32)
    LDX EK                      ;   in 1 .. 271: carry set
    LDA EXL,X
    CLC
    ADC #32
    STA MT0
    LDA EXH,X
    ADC #0
    STA MT1
    LDA MT0
    SEC
    SBC VXL
    STA MT0
    LDA MT1
    SBC VXH
    BMI giv_no
    BNE giv_x1
    LDA MT0
    BEQ giv_no
    JMP giv_y
giv_x1:
    CMP #1
    BNE giv_no
    LDA MT0
    CMP #$60                    ; 352
    BCS giv_no
giv_y:
    LDA EYL,X
    CLC
    ADC #32
    STA MT0
    LDA EYH,X
    ADC #0
    STA MT1
    LDA MT0
    SEC
    SBC OVYL
    STA MT0
    LDA MT1
    SBC OVYH
    BMI giv_no
    BNE giv_y1
    LDA MT0
    BEQ giv_no
    SEC
    RTS
giv_y1:
    CMP #1
    BNE giv_no
    LDA MT0
    CMP #$10                    ; 272
    BCS giv_no
    SEC
    RTS
giv_no:
    CLC
    RTS

; ---- distance_to_object(oCharacter): its box (EBOXB + ESPR) to the player's (ecl_pbox):
; GSDX, GSDY (each to 255) ----
gs_dist:
    JSR ecl_pbox
    LDX EK
    LDY ETYP,X
    LDA EBOXB,Y
    CLC
    ADC ESPR,X
    TAY
    LDA EXL,X                   ; dx = max(pL - (x + r), (x + l) - pR, 0)
    CLC
    ADC EBX1,Y
    STA MT0
    LDA EXH,X
    ADC #0
    STA MT1
    LDA CPLL
    SEC
    SBC MT0
    STA MT2
    LDA CPLH
    SBC MT1
    BPL gsd_x
    LDA EXL,X
    CLC
    ADC EBX0,Y
    STA MT0
    LDA EXH,X
    ADC #0
    STA MT1
    LDA MT0
    SEC
    SBC CPRL
    STA MT2
    LDA MT1
    SBC CPRH
    BPL gsd_x
    LDA #0
    STA MT2
gsd_x:
    BEQ gsd_xs
    LDA #$FF
    STA MT2
gsd_xs:
    LDA MT2
    STA GSDX
    LDA EYL,X
    CLC
    ADC EBY1,Y
    STA MT0
    LDA EYH,X
    ADC #0
    STA MT1
    LDA CPTL
    SEC
    SBC MT0
    STA MT2
    LDA CPTH
    SBC MT1
    BPL gsd_y
    LDA EYL,X
    CLC
    ADC EBY0,Y
    STA MT0
    LDA EYH,X
    ADC #0
    STA MT1
    LDA MT0
    SEC
    SBC CPBL
    STA MT2
    LDA MT1
    SBC CPBH
    BPL gsd_y
    LDA #0
    STA MT2
gsd_y:
    BEQ gsd_ys
    LDA #$FF
    STA MT2
gsd_ys:
    LDA MT2
    STA GSDY
    RTS
gs_d2:                          ; MT0/MT1 = GSDX^2 + GSDY^2 (each under 160), A = MT0
    LDY GSDY
    CPY #160
    BCS gd2_big
    LDA SQL,Y
    STA MT0
    LDA SQH,Y
    STA MT1
    LDY GSDX
    CPY #160
    BCS gd2_big
    LDA SQL,Y
    CLC
    ADC MT0
    STA MT0
    LDA SQH,Y
    ADC MT1
    STA MT1
    LDA MT0
    RTS
gd2_big:
    LDA #$FF
    STA MT0
    STA MT1
    RTS

; ---- its own collision with the player (the boxes meet): within 16 of x + 16; jumped
; on (not dead, jumping or falling, above y + 16): the player bounces (-6 - 0.2 yVel),
; hp - (fallTimer / 16 + 1); else, not invincible: the hurt, life - 2 ----
gs_col:
    JSR gs_pmid
    LDA GSPX
    CMP #17
    BCC gsc_in
    RTS
gsc_in:
    LDA DEAD
    BNE gsc_hurt
    LDA PST
    CMP #ST_JUMP
    BEQ gsc_j
    CMP #ST_FALL
    BNE gsc_hurt
gsc_j:
    LDX EK
    LDA EYL,X
    CLC
    ADC #16
    STA MT0
    LDA EYH,X
    ADC #0
    STA MT1
    LDA PYL
    CMP MT0
    LDA PYH
    SBC MT1
    BCS gsc_hurt
    LDX #2                      ; the player: yVel = -6 - 0.2 yVel
    LDA #1
    LDY #5
    JSR vscale
    LDA #0
    SEC
    SBC MP0
    STA YVL
    LDA #$FA
    SBC MP1
    STA YVH
    LDA FALLT                   ; hp -= floor(fallTimer / 16) + 1; fallTimer = 0
    LSR A
    LSR A
    LSR A
    LSR A
    CLC
    ADC #1
    STA MT0
    LDX EK
    LDA EHP,X
    SEC
    SBC MT0
    STA EHP,X
    LDA #0
    STA FALLT
    RTS
gsc_hurt:
    LDA INVINC
    BNE gsc_r
    LDA #30
    STA BLINK
    STA INVINC
    LDX EK
    LDA PYL                     ; the player above its y: yVel -6
    CMP EYL,X
    LDA PYH
    SBC EYH,X
    BCS gsc_h1
    LDA #0
    STA YVL
    LDA #$FA
    STA YVH
gsc_h1:
    LDA PXL                     ; the player left of its x: xVel -6, else 6
    CMP EXL,X
    LDA PXH
    SBC EXH,X
    LDA #0
    STA XVL
    LDA #6
    BCS gsc_h2
    LDA #$FA
gsc_h2:
    STA XVH
    LDA #SN_HURT               ; (sound)
    JSR sfx_req
    LDA PLIFE                   ; life - 2, if any left
    BEQ gsc_r
    BMI gsc_r
    SEC
    SBC #2
    STA PLIFE
gsc_r:
    RTS

; ---- the whip: unless whipped lately, hp - 1 and whipped for 10 ----
gs_whip:
    LDX EK
    LDA EAL1,X
    BNE gsw_r
    DEC EHP,X
    LDA #10
    STA EAL1,X
gsw_r:
    RTS

; ---- the animation (tenths: 0.8 flipping, else 0.4). Animation End: the flip becomes
; sGiantSpider at 0.4; the squirt ends: idle at 0.4 ----
gs_anim:
    LDX EK
    LDA ECFL,X
    AND #4
    BEQ gan_4
    LDA #8
    BNE gan_a
gan_4:
    LDA #4
gan_a:
    CLC
    ADC EANL,X
    STA EANL,X
    LDY ESPR,X
    CMP GSNT,Y                  ; past its frames (in tenths): wrap, and the end event
    BCC gs_frame
    SEC
    SBC GSNT,Y
    STA EANL,X
    CPY #0
    BNE gan_sq
    LDA #1                      ; the flip done: sGiantSpider, 0.4
    STA ESPR,X
    LDA ECFL,X
    AND #$FB
    STA ECFL,X
    JMP gs_frame
gan_sq:
    CPY #4
    BNE gs_frame
    LDA #GS_IDLE                ; the squirt done: idle, 0.4
    STA ESTAT,X
    LDA ECFL,X
    AND #$FB
    STA ECFL,X
gs_frame:                       ; the frame drawn: GSCB[sprite] + its frame (the flip's
    LDX EK                      ;   every other one, the squirt's as sGiantSpider's)
    LDA EANL,X
    LDY #0
gfr_d:
    CMP #10
    BCC gfr_dd
    SBC #10
    INY
    JMP gfr_d
gfr_dd:
    TYA
    LDY ESPR,X
    CPY #0
    BNE gfr_1
    LSR A
gfr_1:
    CPY #4
    BNE gfr_2
    AND #3
gfr_2:
    CLC
    ADC GSFB,Y
    STA ECNT,X
    RTS

; ---- drawn: its two 16-line parts at x / 2, y and y + 16 ----
gs_draw:
    LDX EK
    LDA EXH,X
    LSR A
    STA SXH
    LDA EXL,X
    ROR A
    STA SXL
    LDA EYL,X
    STA SYL
    LDA EYH,X
    STA SYH
    LDY ECNT,X
    LDA GSG0,Y
    STA SGLO
    LDA GSPW,Y
    STA SPW
    LDA GSP0,Y
    STA SPG
    JSR spr_emit
    LDX EK
    LDA EXH,X
    LSR A
    STA SXH
    LDA EXL,X
    ROR A
    STA SXL
    LDA EYL,X
    CLC
    ADC #16
    STA SYL
    LDA EYH,X
    ADC #0
    STA SYH
    LDY ECNT,X
    LDA GSG1,Y
    STA SGLO
    LDA GSPW,Y
    STA SPW
    LDA GSP1,Y
    STA SPG
    JMP spr_emit

; ==========================================================================
; The scarab (oScarab, type 8; dark levels only). Its speeds are signed 8.16: xVel in
; EVXH.EVXL.ECYL, yVel in EVYH.EVYL.ECYH (tools/scarab.py: the original's doubles need
; 16 fraction bits, n = round(1 / frac) worked out exactly, and two lists of
; exceptions); ECNT its counter; EANL/EANH its image_index (halves; frames 0-2). Code
; that sets a slot's speeds from outside (the explosion, a web) goes through cv_ysetx,
; which sets ECFL bit 5: the low bytes are 0 then. Its status is always IDLE.
; ==========================================================================
NSCAR      = $4DDC
SCVL       = $4F14            ; the speed being worked: low, middle, high (signed 8.16)
SCVM       = $4F15
SCVH       = $4F16
SCQ0       = $4F17            ; a quotient (5 bytes); the division's dividend
SCQ1       = $4F18
SCQ2       = $4F19
SCQ3       = $4F1A
SCQ4       = $4F1B
SCR0       = $4F1C            ; a remainder (3 bytes)
SCR1       = $4F1D
SCR2       = $4F1E
SCK        = $4F1F            ; a counter; the flee's flags (bit 0: s a square)
SCDX       = $4F0C            ; (the giant spider's temporaries: never at once)
SCDY       = $4F0D            ; dx, dy: the player - (x + 8, y + 8)
SCSL       = $4F0E            ; s = dx^2 + dy^2
SCSH       = $4F0F
SCT0       = $4F10            ; a trial (3 bytes); a magnitude
SCT1       = $4F11
SCT2       = $4F12
SCA        = $4F13            ; the axis worked (0 x, 1 y)

; ---- its step: in the view (oEnemy's -20 .. +4); moveTo; in a solid at (x+8, y+8):
; hp -999; dead: gone (its sparks not made); IDLE: each speed 0.5 toward 0 (0 under 1),
; the counter, a new direction, the bounces ----
scr_step:
    JSR en_inview
    BCS scr_go
    RTS
scr_go:
    LDX EK
    LDA ECFL,X                  ; set from outside: the low bytes 0
    AND #32
    BEQ scr_mv
    LDA #0
    STA ECYL,X
    STA ECYH,X
    LDA ECFL,X
    AND #$DF
    STA ECFL,X
scr_mv:
    JSR scr_move
    LDA #8
    LDY #8
    JSR ept_solid
    BEQ scr_hp
    LDX EK
    LDA #$80                    ; (hp -999: the least a byte holds)
    STA EHP,X
scr_hp:
    LDX EK
    LDA EHP,X
    BEQ scr_die
    BPL scr_live
scr_die:
    LDA #ET_NONE
    STA ETYP,X
    RTS
scr_live:
    JSR scr_ldx                 ; 0.5 toward 0, 0 under 1
    JSR scr_decay
    JSR scr_stx
    JSR scr_ldy
    JSR scr_decay
    JSR scr_sty
    LDX EK                      ; both 0 and the counter over 0: counter - 1
    LDA EVXH,X
    ORA EVXL,X
    ORA ECYL,X
    ORA EVYH,X
    ORA EVYL,X
    ORA ECYH,X
    BNE scr_c0
    LDA ECNT,X
    BEQ scr_c0
    DEC ECNT,X
scr_c0:
    LDA ECNT,X                  ; counter 0, xVel < 1, yVel < 1: a new direction, and
    BNE scr_bnc                 ;   counter rand(10,30)
    LDA EVXH,X
    BEQ scr_c1
    BPL scr_bnc
scr_c1:
    LDA EVYH,X
    BEQ scr_c2
    BPL scr_bnc
scr_c2:
    JSR scr_dir
    LDA #21
    JSR en_rand
    CLC
    ADC #10
    LDX EK
    STA ECNT,X
scr_bnc:                        ; right and xVel > 0, left and < 0, top and yVel < 0,
    JSR scr_ldx                 ;   bottom and > 0: the speed's sign turned
    JSR scr_pos
    BCC scr_b1
    JSR ecol_right
    BEQ scr_b1
    JSR scr_neg
    JSR scr_stx
scr_b1:
    LDA SCVH
    BPL scr_b2
    JSR ecol_left
    BEQ scr_b2
    JSR scr_neg
    JSR scr_stx
scr_b2:
    JSR scr_ldy
    LDA SCVH
    BPL scr_b3
    JSR ecol_top
    BEQ scr_b3
    JSR scr_neg
    JSR scr_sty
scr_b3:
    JSR scr_pos
    BCC scr_b4
    JSR ecol_bot
    BEQ scr_b4
    JSR scr_neg
    JMP scr_sty
scr_b4:
    RTS

scr_pos:                        ; the speed worked over 0: carry set
    LDA SCVH
    BMI scr_pn
    ORA SCVM
    ORA SCVL
    BEQ scr_pn
    SEC
    RTS
scr_pn:
    CLC
    RTS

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

scr_decay:                      ; over 0: - 0.5; under 0: + 0.5; then under 1 (|v|): 0
    LDA SCVH
    BMI scd_neg
    ORA SCVM
    ORA SCVL
    BEQ scd_r
    LDA SCVM
    SEC
    SBC #$80
    STA SCVM
    LDA SCVH
    SBC #0
    STA SCVH
    JMP scd_t
scd_neg:
    LDA SCVM
    CLC
    ADC #$80
    STA SCVM
    LDA SCVH
    ADC #0
    STA SCVH
scd_t:
    LDA SCVH
    BEQ scd_0                   ; 0 <= v < 1
    CMP #$FF
    BNE scd_r
    LDA SCVM                    ; -1 < v < 0 (-1 itself stays)
    ORA SCVL
    BEQ scd_r
scd_0:
    LDA #0
    STA SCVH
    STA SCVM
    STA SCVL
scd_r:
    RTS

; ---- moveTo(xVel, yVel): en_moveto's, with the steps from the 8.16 speeds ----
scr_move:
    JSR scr_ldx
    JSR scr_steps
    LDA MVN
    BEQ scm_y
    LDA SCVH
    BMI scm_l
scm_r:
    LDA EBT
    CLC
    ADC #5
    STA ET0
    LDA EBR
    JSR eline_v
    BNE scm_y
    INC EXCL
    BNE scm_r1
    INC EXCH
scm_r1:
    DEC MVN
    BNE scm_r
    JMP scm_y
scm_l:
    LDA EBT
    CLC
    ADC #5
    STA ET0
    LDA EBL
    SEC
    SBC #1
    JSR eline_v
    BNE scm_y
    LDA EXCL
    BNE scm_l1
    DEC EXCH
scm_l1:
    DEC EXCL
    DEC MVN
    BNE scm_l
scm_y:
    JSR scr_ldy
    JSR scr_steps
    LDA MVN
    BEQ scm_r0
    LDA SCVH
    BMI scm_u
scm_d:
    JSR ecol_bot
    BNE scm_r0
    INC EYCL
    BNE scm_d1
    INC EYCH
scm_d1:
    DEC MVN
    BNE scm_d
    RTS
scm_u:
    JSR ecol_top
    BNE scm_r0
    LDA EYCL
    BNE scm_u1
    DEC EYCH
scm_u1:
    DEC EYCL
    DEC MVN
    BNE scm_u
scm_r0:
    RTS

; ---- the speed worked's pixels this step (MVN): floor(|v|), one more when time mod
; round(65536 / F) is 0 (F its 16-bit fraction; n = (floor(2^17 / F) + 1) / 2) ----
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

; ---- a new direction: from the player within 64 (point_direction(x+8, y+8, player) +
; 180: away, 4 a step), else rand(0,360) ----
scr_dir:
    LDA PXL                     ; dx = px - (x + 8) in -63 .. 63
    SEC
    SBC #8
    STA MT0
    LDA PXH
    SBC #0
    STA MT1
    LDA MT0
    SEC
    SBC EXCL
    STA SCDX
    LDA MT1
    SBC EXCH
    LDX #0
    JSR scr_r63
    BCC scr_rnd
    LDA PYL                     ; dy alike
    SEC
    SBC #8
    STA MT0
    LDA PYH
    SBC #0
    STA MT1
    LDA MT0
    SEC
    SBC EYCL
    STA SCDY
    LDA MT1
    SBC EYCH
    LDX #1
    JSR scr_r63
    BCC scr_rnd
    LDA SCDX                    ; s = dx^2 + dy^2 < 4096
    JSR scr_abs
    TAY
    LDA SQL,Y
    STA SCSL
    LDA SQH,Y
    STA SCSH
    LDA SCDY
    JSR scr_abs
    TAY
    LDA SQL,Y
    CLC
    ADC SCSL
    STA SCSL
    LDA SQH,Y
    ADC SCSH
    STA SCSH
    CMP #$10
    BCC scr_flee
scr_rnd:
    JMP scr_rdir

scr_r63:                        ; A:SCDX,X (X 0: dx, 1: dy) in -63 .. 63: carry set
    CMP #0
    BEQ scr_r6p
    CMP #$FF
    BNE scr_r6n
    LDA SCDX,X
    CMP #$C1
    RTS
scr_r6p:
    LDA SCDX,X
    CMP #64
    BCS scr_r6n
    SEC
    RTS
scr_r6n:
    CLC
    RTS

scr_abs:
    BPL scr_ab
    EOR #$FF
    CLC
    ADC #1
scr_ab:
    RTS

scr_flee:
    LDA SCSL                    ; s 0: the player at (x+8, y+8): direction 180
    ORA SCSH
    BNE scf_s
    LDA #0                      ; xVel -4, yVel 0 (-4 sin(pi): a double's 1e-16)
    STA SCVL
    STA SCVM
    LDA #$FC
    STA SCVH
    JSR scr_stx
    JMP scr_v0y
scf_s:
    LDA #0                      ; s a square (d whole): bit 0
    STA SCK
    LDY #1
scf_q:
    LDA SQL,Y
    CMP SCSL
    BNE scf_qn
    LDA SQH,Y
    CMP SCSH
    BNE scf_qn
    INC SCK
    JMP scf_x
scf_qn:
    INY
    CPY #64
    BCC scf_q
scf_x:
    LDA #0
    STA SCA
    LDA SCDX
    JSR scr_fmag
    JSR scr_stx
    LDA #1
    STA SCA
    LDA SCDY
    JSR scr_fmag
    JMP scr_sty

; ---- the flee's speed on one axis (A = a: dx or dy): -sign(a) * 4 |a| / sqrt(s), from
; floor(4 |a| 65536 / sqrt(s)) = isqrt(floor(a^2 2^36 / s)); + 1 2^-16 when s is a
; square and a^2 isn't s, unless (dx, dy) is one of the axis' exceptions ----
scr_fmag:
    STA MT3                     ; (a, for its sign)
    CMP #0
    BNE scf_nz
    STA SCVH
    STA SCVM
    STA SCVL
    RTS
scf_nz:
    JSR scr_abs
    TAY
    LDA SQL,Y                   ; a^2
    STA SCR0
    LDA SQH,Y
    STA SCR1
    CMP SCSH
    BNE scf_div
    LDA SCR0
    CMP SCSL
    BNE scf_div
    LDA #0                      ; a^2 = s: 4 exactly
    STA SCT0
    STA SCT1
    LDA #4
    STA SCT2
    JMP scf_sign
scf_div:
    LDA #0                      ; Q = floor(a^2 2^36 / s): 36 steps from the remainder
    STA SCQ0                    ;   a^2 (< s)
    STA SCQ1
    STA SCQ2
    STA SCQ3
    STA SCQ4
    LDY #36
scf_dl:
    ASL SCR0
    ROL SCR1
    LDA SCR0
    CMP SCSL
    LDA SCR1
    SBC SCSH
    BCC scf_dn
    LDA SCR0
    SBC SCSL
    STA SCR0
    LDA SCR1
    SBC SCSH
    STA SCR1
    SEC
scf_dn:
    ROL SCQ0
    ROL SCQ1
    ROL SCQ2
    ROL SCQ3
    ROL SCQ4
    DEY
    BNE scf_dl
    LDY #4                      ; isqrt(Q), Q < 2^36: its top bits to bit 39 first
scf_al:
    ASL SCQ0
    ROL SCQ1
    ROL SCQ2
    ROL SCQ3
    ROL SCQ4
    DEY
    BNE scf_al
    LDA #0
    STA SCT0                    ; the root
    STA SCT1
    STA SCT2
    STA SCR0                    ; the remainder
    STA SCR1
    STA SCR2
    LDY #18
scf_sl:
    LDX #2                      ; two bits of Q into the remainder
scf_s2:
    ASL SCQ0
    ROL SCQ1
    ROL SCQ2
    ROL SCQ3
    ROL SCQ4
    ROL SCR0
    ROL SCR1
    ROL SCR2
    DEX
    BNE scf_s2
    LDA SCT0                    ; the trial: root * 4 + 1 (MP0..MP2)
    ASL A
    STA MP0
    LDA SCT1
    ROL A
    STA MP1
    LDA SCT2
    ROL A
    STA MP2
    ASL MP0
    ROL MP1
    ROL MP2
    INC MP0
    LDA SCR0                    ; remainder >= trial: - trial, root * 2 + 1
    CMP MP0
    LDA SCR1
    SBC MP1
    LDA SCR2
    SBC MP2
    BCC scf_s0
    LDA SCR0
    SBC MP0
    STA SCR0
    LDA SCR1
    SBC MP1
    STA SCR1
    LDA SCR2
    SBC MP2
    STA SCR2
    SEC
    BCS scf_sr
scf_s0:
    CLC
scf_sr:
    ROL SCT0
    ROL SCT1
    ROL SCT2
    DEY
    BNE scf_sl
    LDA SCK                     ; s a square: + 1, unless an exception
    AND #1
    BEQ scf_sign
    JSR scr_fexc
    BCS scf_sign
    INC SCT0
    BNE scf_sign
    INC SCT1
    BNE scf_sign
    INC SCT2
scf_sign:
    LDA SCT0
    STA SCVL
    LDA SCT1
    STA SCVM
    LDA SCT2
    STA SCVH
    LDA MT3                     ; a over 0: the speed under 0
    BMI scf_r
    JMP scr_neg
scf_r:
    RTS

scr_fexc:                       ; (dx, dy) in the axis' exceptions: carry set
    LDA SCA
    BNE sfe_y
    LDY #SCFXN
sfe_xl:
    DEY
    BMI sfe_no
    LDA SCFXX,Y
    CMP SCDX
    BNE sfe_xl
    LDA SCFXY,Y
    CMP SCDY
    BNE sfe_xl
    SEC
    RTS
sfe_y:
    LDY #SCFYN
sfe_yl:
    DEY
    BMI sfe_no
    LDA SCFYX,Y
    CMP SCDX
    BNE sfe_yl
    LDA SCFYY,Y
    CMP SCDY
    BNE sfe_yl
    SEC
    RTS
sfe_no:
    CLC
    RTS

; ---- dir = rand(0,360) (its stream: (s * 361) >> 16): xVel = 4 cos, yVel = -4 sin, by
; quadrant from COS4 (SCC0-2: r = 0..90); 30, 120 and 150 degrees: 1.99998 (the
; double's -1.9999999999999998, under 2) ----
scr_rdir:
    LDX EK                      ; the stream's next (en_rand's LFSR)
    LSR ERNH,X
    ROR ERNL,X
    BCC srd_m
    LDA ERNH,X
    EOR #$B4
    STA ERNH,X
srd_m:
    LDA #0                      ; s * 105 (24 bits)
    STA MP0
    STA MP1
    STA MP2
    LDA #105
    STA SCK
    LDY #8
srd_ml:
    ASL MP0
    ROL MP1
    ROL MP2
    ASL SCK
    BCC srd_mn
    LDA MP0
    CLC
    ADC ERNL,X
    STA MP0
    LDA MP1
    ADC ERNH,X
    STA MP1
    LDA MP2
    ADC #0
    STA MP2
srd_mn:
    DEY
    BNE srd_ml
    LDA MP1                     ; + s * 256: bits 16-24 the degrees
    CLC
    ADC ERNL,X
    LDA MP2
    ADC ERNH,X
    STA MT0
    LDA #0
    ADC #0
    STA MT1
    LDA #0                      ; the quadrant (360: 0)
    STA SCK
srd_q:
    LDA MT1
    BNE srd_qs
    LDA MT0
    CMP #90
    BCC srd_qd
srd_qs:
    LDA MT0
    SEC
    SBC #90
    STA MT0
    LDA MT1
    SBC #0
    STA MT1
    INC SCK
    JMP srd_q
srd_qd:
    LDA SCK
    AND #3
    STA SCK
    STA SCA                     ; (the quadrant, kept)
    LDA SCK                     ; x: C[r] in quadrants 0, 2; C[90 - r] in 1, 3
    LSR A
    LDA MT0
    BCC srd_xc
    LDA #90
    SEC
    SBC MT0
srd_xc:
    JSR scr_cmag
    LDA SCA                     ; x under 0 in quadrants 1, 2
    CMP #1
    BEQ srd_xn
    CMP #2
    BNE srd_xs
srd_xn:
    JSR scr_neg
srd_xs:
    LDY #120                    ; 120 degrees: x 1.99998
    JSR srd_ex
    JSR scr_stx
    LDA SCA                     ; y: C[90 - r] in quadrants 0, 2; C[r] in 1, 3
    LSR A
    LDA MT0
    BCS srd_yc
    LDA #90
    SEC
    SBC MT0
srd_yc:
    JSR scr_cmag
    LDA SCA                     ; y under 0 in quadrants 0, 1
    CMP #2
    BCS srd_ys
    JSR scr_neg
srd_ys:
    LDY #30                     ; 30 and 150 degrees: y 1.99998
    JSR srd_ex
    LDY #150
    JSR srd_ex
    JMP scr_sty

scr_cmag:                       ; the speed worked = COS4[A]
    TAY
    LDA SCC0,Y
    STA SCVL
    LDA SCC1,Y
    STA SCVM
    LDA SCC2,Y
    STA SCVH
    RTS

srd_ex:                         ; dir = Y (the quadrant SCA, r MT0): |v| = $1FFFF
    STY SCT0
    LDA SCA                     ; dir = quadrant * 90 + r
    ASL A
    TAY
    LDA SRDQ,Y
    CLC
    ADC MT0
    STA SCT1
    LDA SRDQ+1,Y
    ADC #0
    BNE srd_exr
    LDA SCT1
    CMP SCT0
    BNE srd_exr
    LDA SCVH                    ; (the sign kept)
    PHP
    LDA #$FF
    STA SCVL
    STA SCVM
    LDA #1
    STA SCVH
    PLP
    BPL srd_exr
    JMP scr_neg
srd_exr:
    RTS
SRDQ:
    .byte 0,0,90,0,180,0,14,1

scr_v0y:                        ; yVel 0
    LDX EK
    LDA #0
    STA EVYH,X
    STA EVYL,X
    STA ECYH,X
    RTS

; ---- the player meets it (its collision with oCharacter): collect + 4000 (the Mines),
; collectCounter + 20 (100 at most); gone ----
scr_col:
    SED
    CLC
    LDA COLL1
    ADC #$40
    STA COLL1
    LDA COLL2
    ADC #0
    STA COLL2
    CLD
    LDA CCNT
    CLC
    ADC #20
    CMP #101
    BCC scc_c
    LDA #100
scc_c:
    STA CCNT
    LDX EK
    LDA #ET_NONE
    STA ETYP,X
    RTS

; ---- its animation: image_index + 0.5 over three frames ----
scr_anim:
    LDX EK
    LDA EANL,X
    EOR #$80
    STA EANL,X
    BMI sca_f
    INC EANH,X
    LDA EANH,X
    CMP #3
    BCC sca_f
    LDA #0
    STA EANH,X
sca_f:
    LDY EANH,X
    LDA SCGLO,Y
    STA EN0GLO,X
    LDA SCPW,Y
    STA EN0PW,X
    LDA SCPG,Y
    STA EN0PG,X
    RTS

; ---- a snake's or a bat's frame (en_draw, slot EK), as oEnemy draws them: the snake's
; sSnakeWalkL at its image_index (EANH, snk_anim), mirrored facing right; the bat's
; sBatHang hanging (ESPR 0), else sBatLeft or sBatRight (EFACE) at its image_index ----
an_look:
    LDX EK
    LDA ETYP,X
    CMP #ET_BAT
    BEQ anl_bat
    LDA EANH,X
    AND #3
    LDY EFACE,X
    BEQ anl_s
    ORA #4
anl_s:
    TAY
    JMP anl_set
anl_bat:
    LDY #14
    LDA ESPR,X
    BEQ anl_set
    LDA EANH,X
    LDY EFACE,X
    BEQ anl_bl
    CLC
    ADC #3
anl_bl:
    CLC
    ADC #8
    TAY
anl_set:
    LDA ANGLO,Y
    STA EN0GLO,X
    LDA ANPW,Y
    STA EN0PW,X
    LDA ANPG,Y
    STA EN0PG,X
    RTS

; ==========================================================================
; The explosion's helpers (from src/mines.asm through area2)
; ==========================================================================
xm_build:                       ; the masks from GSOL (the level's start); the loose checks
    LDA #0                      ;   look at the whole level
    STA BRX0
    STA BRY0
    LDA #$FF
    STA BRX1
    STA BRY1
    LDX #XMKL-XRML
    LDA #0
xmb_z:
    DEX
    STA XRML,X
    BNE xmb_z
    LDA #<GSOL
    STA PTR2
    LDA #>GSOL
    STA PTR2+1
    LDA GNSOL
    STA MT2
    LDA GNSOLH
    STA MT3
    LDA #1
    STA XBL
    LDA #0
    STA XBH
    LDA #64
    STA XMT
xmb_l:
    LDA MT2
    ORA MT3
    BNE xmb_one
    RTS
xmb_one:
    LDY #0
    LDA (PTR2),Y
    CMP #XGW
    BCS xmb_n                   ; (destroyed: $FF)
    TAX
    LDA XCML,X
    ORA XBL
    STA XCML,X
    LDA XCMH,X
    ORA XBH
    STA XCMH,X
    INY
    LDA (PTR2),Y
    LSR A
    TAX
    LDA XRML,X
    ORA XBL
    STA XRML,X
    LDA XRMH,X
    ORA XBH
    STA XRMH,X
xmb_n:
    LDA PTR2
    CLC
    ADC #2
    STA PTR2
    BCC xmb_c
    INC PTR2+1
xmb_c:
    LDA MT2
    BNE xmb_c1
    DEC MT3
xmb_c1:
    DEC MT2
    DEC XMT
    BNE xmb_l
    LDA #64
    STA XMT
    ASL XBL
    ROL XBH
    JMP xmb_l

; ---- the things near slot EK's explosion (its box x .. x + 47, y + 2 .. y + 45): those
; whose cell is within 2 of the box's cells, and the moved ones; XNN of them (XNLL/XNLH
; the entry, XNLI its number), $FF if more than 16 ----
ex_near:
    LDX EK
    LDA EXL,X
    LDY EXH,X
    JSR xn_cell
    SEC
    SBC #2
    BCS xnr_x0
    LDA #0
xnr_x0:
    STA XCOL
    LDX EK
    LDA EXL,X
    CLC
    ADC #47
    PHA
    LDA EXH,X
    ADC #0
    TAY
    PLA
    JSR xn_cell
    CLC
    ADC #2
    STA XCOH
    LDX EK
    LDA EYL,X
    CLC
    ADC #2
    PHA
    LDA EYH,X
    ADC #0
    TAY
    PLA
    JSR xn_cell
    SEC
    SBC #2
    BCS xnr_y0
    LDA #0
xnr_y0:
    STA XMT
    LDX EK
    LDA EYL,X
    CLC
    ADC #45
    PHA
    LDA EYH,X
    ADC #0
    TAY
    PLA
    JSR xn_cell
    CLC
    ADC #2
    STA XMC
    LDA #0
    STA XNN
    STA XNI
    LDA #<GOFF
    STA PTR2
    LDA #>GOFF
    STA PTR2+1
xnr_l:
    LDA XNI
    CMP GNOFF
    BCS xnr_r
    LDY #0
    LDA (PTR2),Y
    BEQ xnr_n                   ; (gone)
    BMI xnr_add                 ; (moved: its slot)
    LDY #2
    LDA (PTR2),Y
    CMP XCOL
    BCC xnr_n
    CMP XCOH
    BEQ xnr_y
    BCS xnr_n
xnr_y:
    INY
    LDA (PTR2),Y
    CMP XMT
    BCC xnr_n
    CMP XMC
    BEQ xnr_add
    BCS xnr_n
xnr_add:
    LDX XNN
    CPX #16
    BCS xnr_over
    LDA PTR2
    STA XNLL,X
    LDA PTR2+1
    STA XNLH,X
    LDA XNI
    STA XNLI,X
    INC XNN
xnr_n:
    LDA PTR2
    CLC
    ADC #6
    STA PTR2
    BCC xnr_c
    INC PTR2+1
xnr_c:
    INC XNI
    JMP xnr_l
xnr_over:
    LDA #$FF
    STA XNN
xnr_r:
    RTS
xn_cell:                        ; (Y:A) / 16 -> A (Y < 16)
    STA XBL
    TYA
    ASL A
    ASL A
    ASL A
    ASL A
    STA XBH
    LDA XBL
    LSR A
    LSR A
    LSR A
    LSR A
    ORA XBH
    RTS

; ---- a cell a blast destroyed (X, Y): the loose checks' rectangle takes it, 2 round ----
br_add:
    TXA
    SEC
    SBC #2
    BCS bra_x0
    LDA #0
bra_x0:
    CMP BRX0
    BCS bra_x1
    STA BRX0
bra_x1:
    TXA
    CLC
    ADC #2
    CMP BRX1
    BCC bra_y0
    STA BRX1
bra_y0:
    TYA
    SEC
    SBC #2
    BCS bra_y1
    LDA #0
bra_y1:
    CMP BRY0
    BCS bra_y2
    STA BRY0
bra_y2:
    TYA
    CLC
    ADC #2
    CMP BRY1
    BCC bra_r
    STA BRY1
bra_r:
    RTS

; ---- the ropes drawn (before the player: behind everything). Each: its top (sRopeTop
; at x + 4, y - 4: oRopeTop's x is the rope's + 8, origin 4, 4), then its segments
; (sRope at x - 4, y + 8i - 4) two to a 16-line part ----
rope_draw:
    LDX #0
rdr_l:
    CPX RCNT
    BCC rdr_one
    RTS
rdr_one:
    STX RDI
    LDA RPXL,X
    CLC
    ADC #4
    STA MT0
    LDA RPXH,X
    ADC #0
    LSR A
    STA SXH
    LDA MT0
    ROR A
    STA SXL
    LDA RPYL,X
    SEC
    SBC #4
    STA SYL
    LDA RPYH,X
    SBC #0
    STA SYH
    LDY #0
    JSR rdr_emit
    LDX RDI                     ; the segments: x - 4
    LDA RPXL,X
    SEC
    SBC #4
    STA MT0
    LDA RPXH,X
    SBC #0
    LSR A
    STA SXH
    LDA MT0
    ROR A
    STA SXL
    LDA RPYL,X                  ; the first at y + 4
    CLC
    ADC #4
    STA SYL
    LDA RPYH,X
    ADC #0
    STA SYH
    LDA #0
    STA RDJ
rdr_seg:
    LDX RDI
    LDA RPN,X
    SEC
    SBC RDJ
    BEQ rdr_next
    BCC rdr_next
    LDY #2                      ; two left or more: sRope2, else sRope
    CMP #2
    BCS rdr_2
    DEY
rdr_2:
    JSR rdr_emit
    LDA SYL
    CLC
    ADC #16
    STA SYL
    BCC rdr_3
    INC SYH
rdr_3:
    INC RDJ
    INC RDJ
    JMP rdr_seg
rdr_next:
    LDX RDI
    INX
    JMP rdr_l
rdr_emit:                       ; part Y (0 top, 1 a segment, 2 two) at SX, SY
    LDA RPGLO,Y
    STA SGLO
    LDA RPPW,Y
    STA SPW
    LDA RPPG,Y
    STA SPG
    LDA SXL                     ; (spr_emit may move SX, SY: kept)
    PHA
    LDA SXH
    PHA
    LDA SYL
    PHA
    LDA SYH
    PHA
    JSR spr_emit
    PLA
    STA SYH
    PLA
    STA SYL
    PLA
    STA SXH
    PLA
    STA SXL
    RTS

; ==========================================================================
; The bat. HANG until the player is within 90 and more than 16 below, or the
; ceiling is gone; then ATTACK: within 160 fly at the player (walls turn it
; straight up, down, left or right), beyond it go back up to a ceiling and hang.
; Its speeds are moveTo divisors (en_steps): EVXL/EVYL = N, EVXH/EVYH = sign.
; ==========================================================================
BT_HANG    = 0
BT_ATTACK  = 1
BDXL       = $1FD0            ; the player from the bat's centre: dx, dy
BDXH       = $1FD1
BDYL       = $1FD2
BDYH       = $1FD3
BAX        = $1FD4            ; |dx|, |dy| (under 160 when BFAR is 0)
BAY        = $1FD5
BSL        = $1FD6            ; dx^2 + dy^2
BSH        = $1FD7
BFAR       = $1FD8            ; 1: 160 or more away
BKL        = $1FD9            ; isqrt(4 S), and the division's work
BKH        = $1FDA
BREM       = $1FDB
BV0        = $1FDC            ; isqrt's operand (24 bits) and its work
BV1        = $1FDD
BV2        = $1FDE
BRL        = $1FDF
BRH        = $1FE0
BTL        = $1FE1
BTH        = $1FE2
BRML       = $1FE3
BRMH       = $1FE4

bat_step:
    JSR en_inview
    BCS bat_go
    RTS
bat_go:
    JSR en_moveto
    LDA #8                      ; inside a solid: dead
    LDY #8
    JSR ept_solid
    BEQ bat_hp
    LDX EK                      ; inside a solid: hp 0
    LDA #0
    STA EHP,X
bat_hp:
    LDX EK                      ; hp < 1: dead (a stomp too)
    LDA EHP,X
    BMI bat_die
    BNE bat_alive
bat_die:
    LDA #ET_NONE
    STA ETYP,X
    RTS
bat_alive:
    LDA ESPR,X                  ; its image_index (EANH, halves in EANL's bit 7): sBatLeft
    BNE bat_an                  ;   or sBatRight's 3 frames at 0.5 a step while flying,
    STA EANL,X                  ;   from 0 when it takes off (sBatHang: one frame)
    STA EANH,X
    BEQ bat_an2
bat_an:
    LDA EANL,X
    EOR #$80
    STA EANL,X
    BMI bat_an2
    INC EANH,X
    LDA EANH,X
    CMP #3
    BCC bat_an2
    LDA #0
    STA EANH,X
bat_an2:
    JSR bat_delta
    LDX EK
    LDA ESTAT,X
    BNE bat_att
    LDA #0                      ; (sBatHang: its box)
    STA ESPR,X
    LDA DEAD                    ; (a dead player wakes no bat)
    BNE bat_hdone
    LDA BFAR                    ; HANG: within 90 and the player below y + 16
    BNE bat_h2
    LDA BSH
    CMP #>8100
    BCC bat_h1
    BNE bat_h2
    LDA BSL
    CMP #<8100
    BCS bat_h2
bat_h1:
    LDA EYCL                    ; player y > y + 16
    CLC
    ADC #16
    STA MT0
    LDA EYCH
    ADC #0
    STA MT1
    LDA MT0
    CMP PYL
    LDA MT1
    SBC PYH
    BCC bat_wake                ; y + 16 < player y
bat_h2:
    LDA #8                      ; or no ceiling at (x + 8, y - 1)
    LDY #$FF
    JSR ept_solid
    BNE bat_hdone
bat_wake:
    LDX EK
    LDA #BT_ATTACK
    STA ESTAT,X
bat_hdone:
    RTS

bat_att:
    LDA DEAD                    ; the player dead: back to a ceiling, or up; the sprite
    BEQ bat_alv                 ;   stays
    LDA #8
    LDY #$FF
    JSR ept_solid
    BEQ bat_dup
    LDX EK
    LDA #BT_HANG
    STA ESTAT,X
    RTS
bat_dup:
    JMP bat_n90
bat_alv:
    LDA BFAR                    ; within 160?
    BNE bat_far
    LDA BSH
    CMP #>25600
    BCS bat_far
    JSR bat_dir                 ; the general direction's divisors
    JSR ecol_right              ; a wall to the right, the player beyond it
    BEQ bat_w1
    LDA BDXH                    ; player x > x + 8: dx > 0
    BMI bat_w1
    ORA BDXL
    BEQ bat_w1
    JSR bat_vert
bat_w1:
    JSR ecol_left               ; a wall to the left, the player beyond it
    BEQ bat_w2
    LDA BDXH                    ; dx < 0
    BPL bat_w2
    JSR bat_vert
bat_w2:
    JSR ecol_top                ; a ceiling, the player above, |px - x| > 8
    BEQ bat_w3
    LDA BDYH                    ; dy < 0
    BPL bat_w3
    JSR bat_away8
    BCC bat_w3
    JSR bat_horiz
bat_w3:
    JSR ecol_bot                ; a floor, the player below, |px - x| > 8
    BEQ bat_face
    LDA BDYH                    ; dy > 0
    BMI bat_face
    ORA BDYL
    BEQ bat_face
    JSR bat_away8
    BCC bat_face
    JSR bat_horiz
    JMP bat_face
bat_far:
    LDA #8                      ; a ceiling: hang; none: up
    LDY #$FF
    JSR ept_solid
    BEQ bat_up
    LDX EK
    LDA #BT_HANG
    STA ESTAT,X
    JMP bat_face
bat_up:
    JSR bat_n90
bat_face:
    LDX EK                      ; facing: left if the player x < x + 8 (dx < 0)
    LDA #1                      ; (sBatLeft / sBatRight: their box)
    STA ESPR,X
    LDA BDXH
    BMI bat_fl
    LDA #1
    STA EFACE,X
    RTS
bat_fl:
    LDA #0
    STA EFACE,X
    RTS

bat_vert:                       ; dir 90 if the player is above y + 8 (dy < 0), else 270
    LDA BDYH
    BMI bat_n90
    LDX EK                      ; 270: down 1
    LDA #0
    STA EVXL,X
    STA EVXH,X
    STA EVYH,X
    LDA #1
    STA EVYL,X
    RTS
bat_n90:
    LDX EK                      ; 90: up 1
    LDA #0
    STA EVXL,X
    STA EVXH,X
    LDA #1
    STA EVYL,X
    LDA #$FF
    STA EVYH,X
    RTS
bat_horiz:                      ; dir 180 if the player x < x + 8 (dx < 0), else 0
    LDX EK
    LDA #0
    STA EVYL,X
    STA EVYH,X
    LDA #1
    STA EVXL,X
    LDA BDXH
    BMI bat_hl
    LDA #0
    STA EVXH,X
    RTS
bat_hl:
    LDA #$FF
    STA EVXH,X
    RTS

bat_away8:                      ; carry set if |player x - x| > 8 (dx + 8 from the centre)
    LDA BDXL
    CLC
    ADC #8
    STA MT0
    LDA BDXH
    ADC #0
    STA MT1
    JSR abs_mt
    LDA MT1
    BNE ba8_yes
    LDA MT0
    CMP #9                      ; 9 or more
    RTS
ba8_yes:
    SEC
    RTS

; ---- dx, dy from the bat's centre (x + 8, y + 8) to the player; |dx|, |dy|; S ----
bat_delta:
    LDA EXCL
    CLC
    ADC #8
    STA MT0
    LDA EXCH
    ADC #0
    STA MT1
    LDA PXL
    SEC
    SBC MT0
    STA BDXL
    LDA PXH
    SBC MT1
    STA BDXH
    LDA EYCL
    CLC
    ADC #8
    STA MT0
    LDA EYCH
    ADC #0
    STA MT1
    LDA PYL
    SEC
    SBC MT0
    STA BDYL
    LDA PYH
    SBC MT1
    STA BDYH
    LDA #1
    STA BFAR
    LDA BDXL                    ; |dx|
    STA MT0
    LDA BDXH
    STA MT1
    JSR abs_mt
    LDA MT1
    BNE bd_done
    LDA MT0
    CMP #160
    BCS bd_done
    STA BAX
    LDA BDYL                    ; |dy|
    STA MT0
    LDA BDYH
    STA MT1
    JSR abs_mt
    LDA MT1
    BNE bd_done
    LDA MT0
    CMP #160
    BCS bd_done
    STA BAY
    LDX BAX                     ; S = dx^2 + dy^2
    LDY BAY
    LDA SQL,X
    CLC
    ADC SQL,Y
    STA BSL
    LDA SQH,X
    ADC SQH,Y
    STA BSH
    LDA #0
    STA BFAR
bd_done:
    RTS

; ---- the divisors from dx, dy: N = (floor(K / |d|) + 1) >> 1, K = isqrt(4 S) ----
bat_dir:
    LDA BSL                     ; on the player's point: point_direction is 0, so xVel 1
    ORA BSH
    BNE bdq_go
    LDX EK
    LDA #1
    STA EVXL,X
    LDA #0
    STA EVXH,X
    STA EVYL,X
    STA EVYH,X
    RTS
bdq_go:
    LDA BSL                     ; V = 4 S << 6 = S << 8: the top pair at bits 23, 22
    STA BV1                     ;   (4 S < 2^18)
    LDA BSH
    STA BV2
    LDA #0
    STA BV0
    STA BRL
    STA BRH
    STA BRML
    STA BRMH
    LDX #9
bdq_l:
    ASL BV0                     ; REM = REM << 2 | V's top pair
    ROL BV1
    ROL BV2
    ROL BRML
    ROL BRMH
    ASL BV0
    ROL BV1
    ROL BV2
    ROL BRML
    ROL BRMH
    LDA BRL                     ; T = R << 2 | 1
    ASL A
    STA BTL
    LDA BRH
    ROL A
    STA BTH
    ASL BTL
    ROL BTH
    LDA BTL
    ORA #1
    STA BTL
    ASL BRL                     ; R <<= 1
    ROL BRH
    LDA BRML                    ; REM >= T: REM -= T, R |= 1
    SEC
    SBC BTL
    TAY
    LDA BRMH
    SBC BTH
    BCC bdq_n
    STA BRMH
    STY BRML
    INC BRL
bdq_n:
    DEX
    BNE bdq_l
    LDX EK
    LDA BAX                     ; x: N from |dx| (0: no move), the sign of dx
    JSR bat_n
    STA EVXL,X
    LDA BDXH
    AND #$80
    BEQ bdq_x
    LDA #$FF
bdq_x:
    STA EVXH,X
    LDA BAY
    JSR bat_n
    STA EVYL,X
    LDA BDYH
    AND #$80
    BEQ bdq_y
    LDA #$FF
bdq_y:
    STA EVYH,X
    RTS

bat_n:                          ; A = |d| -> A = (floor(R / |d|) + 1) >> 1, 0 for d = 0
    BEQ bn_done
    STA BREM                    ;   (R = isqrt(4 S) < 512; X kept)
    LDA BRH                     ; BKH:BKL = R << 7: its 9 bits at the top
    LSR A
    LDA BRL
    ROR A
    STA BKH
    LDA #0
    ROR A
    STA BKL
    LDA #0                      ; 9 steps: the quotient into BKH:BKL's low bits
    LDY #9
bn_l:
    ASL BKL
    ROL BKH
    ROL A
    BCS bn_sub
    CMP BREM
    BCC bn_n
bn_sub:
    SBC BREM
    INC BKL
bn_n:
    DEY
    BNE bn_l
    LDA BKL                     ; (q + 1) >> 1, q in BKH:BKL (9 bits)
    CLC
    ADC #1
    STA BKL
    LDA BKH
    ADC #0
    LSR A
    LDA BKL
    ROR A
bn_done:
    RTS
