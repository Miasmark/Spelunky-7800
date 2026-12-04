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
    JMP dz_step                 ; 45: the particles' step (DZ_STEP)
    JMP dz_draw                 ; 48: ... drawn (DZ_DRAW)
    JMP dz_spawn                ; 51: ... made (DZ_SPAWN)
    JMP lv_step                 ; 54: oLevel's step: the shake, the activation (en_step)
    JMP nb_edge                 ; 57: the neighbourhood's cells outside the region empty
    JMP tt_build                ; 60: the arrow traps' boxes (the level's first step)
    JMP en_burn                 ; 63: an enemy burning (en_step, before its own step)
    JMP sk_pay                  ; 66: the pay key (bank 2's im_use: carry set, used up)
    JMP sk_anger                ; 69: scrShopkeeperAnger (A: why, for the message later)
    JMP sk_theft                ; 72: goods held out of the shop (bank 2: carry set, gone)
    JMP sk_goods                ; 75: goods for sale, their own step (bank 1's hv_step)
    JMP sk_sqrt                 ; 78: sqrt(dist^2) in 8.8 (bank 3's FOLLOW)
    JMP msg_show                ; 81: a message (X: its number, M_*)
    JMP msg_anger               ; 84: the anger's message (X: why: 0 thief, 1 vandal,
                                ;   2 terrorist, 4 only I; a murderer: his crimes)
    JMP kz_near                 ; 87: the pay key with no goods (bank 2's im_keys: carry
                                ;   set, the parlour's)
    JMP kz_look                 ; 90: her kiss's look (bank 3's dm_look: slot X, kept)
    JMP kz_step                 ; 93: her step's parlour part (bank 3's dm_step: slot EK)
    JMP kz_hsale                ; 96: carry set: something for sale held (bank 3)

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
    JMP dz_gsbleed              ; gone, its blood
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
    JMP dz_gsbleed              ; gone, its blood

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
    CMP #ET_SPIDER
    BNE anl_snk
    LDA EANH,X                  ; the dropped spider: flip 14-22 (ESPR 0), walk 23-26
    LDY ESPR,X
    BEQ anl_sp
    CLC
    ADC #9
anl_sp:
    CLC
    ADC #14
    TAY
    JMP anl_set
anl_snk:
    LDA EANH,X
    AND #3
    LDY EFACE,X
    BEQ anl_s
    ORA #4
anl_s:
    TAY
    JMP anl_set
anl_bat:
    LDY #27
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
    JSR kz_art                  ;   look at the whole level (the parlour's frames to
    JSR dz_clear                ;   MARIA's RAM; the particles: none)
    LDA #0                      ; GEXT's play-time bytes (src/game.asm): no shake, the
    STA SHAKE                   ;   original view's border 96 (oLevel's create:
    STA SHVB                    ;   global.shake 0); the shopkeeper not angered nor
    STA SKANG                   ;   welcomed, no bullets
    STA SKBUL
    STA SKWEL
    LDA #96
    STA OVB
    LDA #145
    STA OVD
    LDA #144
    STA OVS
    JSR lv_all                  ; (every cell active until the first step)
    LDA #0                      ; the feelings: dark or the snake pit, in 10 steps
    STA FEELT1
    LDA GDARK
    AND #1
    ORA GSNAKE
    BEQ xmb_nf
    LDA #10
xmb_nf:
    STA FEELT
    LDA SKCRIME                 ; a murderer or a thief: the exit's shopkeeper
    BEQ xmb_nc
    JSR sk_exitman
xmb_nc:
    LDA #0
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
    JMP dz_bleed                ; gone, its blood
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

; ==========================================================================
; The particles (oBlood, oFlame, oSmokePuff, oBurn): cosmetic, a pool of 8 outside the
; slots (src/enemies.asm's DZ*). Nothing reads them back and they draw only from their
; own random numbers, so the comparisons can't see them. Simplified from oDetritus:
; - blood, flames: life 60; x, y by xVel, yVel, stopped at a map cell's edge (one point
;   a side, the collision bounds -4 .. 4: x - 5, x + 4, y - 5, y + 4; push blocks are
;   not looked at); then yVel += grav below 6, a ceiling's bounce * 0.8 (0.8125 here),
;   a wall's * -0.5, a floor's -0.5 over 1 (else 0) and life 20 at most; yVel past 6:
;   gone. A flame gone is a smoke puff. No trails (oBloodTrail, oFlameTrail), no view
;   test (the draw leaves out what's off screen), no lava or water.
; - smoke puffs, burning's flames: up 0.1 a step, image_speed 0.4 (6/16 here), gone at
;   their animation's end; a burning flame inside a solid is gone too.
; ==========================================================================
dz_clear:                       ; a level's start: none (the generator used this RAM)
    LDA #0
    LDX #7
dzc_l:
    STA DZK,X
    DEX
    BPL dzc_l
    STA DZNX
    STA DZN
    LDA DZR0                    ; (the random numbers: never 0)
    ORA DZR1
    BNE dzc_r
    LDA #$E1
    STA DZR0
    LDA #$AC
    STA DZR1
dzc_r:
    RTS

dz_rand:                        ; A = 8 new bits of the LFSR (X kept; Y 0)
    LDY #8
dzr_l:
    LSR DZR1
    ROR DZR0
    BCC dzr_n
    LDA DZR1
    EOR #$B4
    STA DZR1
dzr_n:
    DEY
    BNE dzr_l
    LDA DZR0
    RTS

; ---- the enemy being run (slot EK, its place in EXC/EYC) is dead: gone, and its blood:
; 3 at (x + 8, y + 8), a giant spider's 4 at (x + 16, y + 24). X: EK after ----
dz_gsbleed:
    LDA #4
    STA DZSN
    LDA #16
    LDY #24
    BNE dz_bl
dz_bleed:
    LDA #3
    STA DZSN
    LDA #8
    TAY
dz_bl:
    PHA
    LDX EK
    LDA #ET_NONE
    STA ETYP,X
    LDA #DZ_BLOOD
    STA DZSK
    PLA
    CLC
    ADC EXCL
    STA DZSXL
    LDA EXCH
    ADC #0
    STA DZSXH
    TYA
    CLC
    ADC EYCL
    STA DZSYL
    LDA EYCH
    ADC #0
    STA DZSYH
    JSR dz_spawn
    LDX EK
    RTS

; ---- DZSN of kind DZSK at (DZSX, DZSY): each in a free one from the next in turn, or
; the next in turn (the oldest made) ----
dz_spawn:
    LDA DZSN
    BNE dzs_1
    RTS
dzs_1:
    STA DZN                     ; (in use)
dzs_l:
    LDX DZNX
    LDY #8
dzs_f:
    LDA DZK,X
    BEQ dzs_got
    INX
    TXA
    AND #7
    TAX
    DEY
    BNE dzs_f
    LDX DZNX
dzs_got:
    TXA
    CLC
    ADC #1
    AND #7
    STA DZNX
    LDA DZSK
    STA DZK,X
    LDA DZSXL
    STA DZXL,X
    LDA DZSXH
    STA DZXH,X
    LDA DZSYL
    STA DZYL,X
    LDA DZSYH
    STA DZYH,X
    LDA #0
    STA DZXF,X
    STA DZYF,X
    STA DZAN,X
    LDA #30                     ; (the heart's alarm 30)
    STA DZLF,X
    LDA DZSK
    CMP #DZ_SMOKE
    BCS dzs_next                ; smoke, burning's flames, the heart: nothing more
    LDA #60                     ; blood, flames: life 60
    STA DZLF,X
    JSR dz_rand                 ; xVel = random(4) - random(4): (r1 - r2) * 4 / 256
    STA DZT0
    JSR dz_rand
    STA DZT1
    LDA DZT0
    SEC
    SBC DZT1
    STA DZT0
    LDA #0
    SBC #0
    ASL DZT0
    ROL A
    ASL DZT0
    ROL A
    STA DZVXH,X
    LDA DZT0
    STA DZVXL,X
    JSR dz_rand                 ; yVel = -1 - random(2): -(256 + 2 r) / 256
    ASL A
    STA DZT0
    LDA #1
    ADC #0
    STA DZT1
    LDA #0
    SEC
    SBC DZT0
    STA DZVYL,X
    LDA #0
    SBC DZT1
    STA DZVYH,X
dzs_g:
    JSR dz_rand                 ; grav = rand(1,6) * 0.1
    AND #7
    CMP #6
    BCS dzs_g
    TAY
    LDA DZGRAV,Y
    STA DZGR,X
dzs_next:
    DEC DZSN
    BEQ dzs_r
    JMP dzs_l
dzs_r:
    RTS

DZGRAV:
    .byte 26,51,77,102,128,154

; ---- the step: each one ----
dz_step:
    LDA #80                    ;@PROF
    STA MARK                  ;@PROF
    LDA #0                      ; DZN: any left after
    STA DZN
    LDX #7
dzp_l:
    LDA DZK,X
    BEQ dzp_n
    STA DZN
    STX DZI
    CMP #DZ_SMOKE
    BCS dzp_rise
    JSR dz_det
    JMP dzp_n1
dzp_rise:
    JSR dz_rise
dzp_n1:
    LDX DZI
dzp_n:
    DEX
    BPL dzp_l
    LDA #37                    ;@PROF
    STA MARK                  ;@PROF
    RTS

dz_kill:                        ; gone (X: DZI)
    LDX DZI
    LDA #0
    STA DZK,X
    RTS

; ---- smoke, burning's flames: y - 0.1; image_index + 6/16; gone past the last frame;
; a burning flame in a solid: gone ----
dz_rise:
    LDA DZK,X                   ; (the shotgun's flash: still, 0.8 a step)
    CMP #DZ_HEART
    BEQ dz_heart
    CMP #DZ_BLASTL
    BCC dzi_up
    LDA #13
    BNE dzi_an
dzi_up:
    LDA DZYF,X
    SEC
    SBC #26
    STA DZYF,X
    BCS dzi_a
    LDA DZYL,X
    BNE dzi_d
    DEC DZYH,X
dzi_d:
    DEC DZYL,X
dzi_a:
    LDA #6
dzi_an:
    CLC
    ADC DZAN,X
    STA DZAN,X
    LSR A
    LSR A
    LSR A
    LSR A
    LDY DZK,X
    CMP DZNF,Y
    BCS dz_kill
    CPY #DZ_BURN
    BNE dzi_r
    LDA #0
    TAY
    JSR dz_pt
    BNE dz_kill
dzi_r:
    RTS

; ---- the heart (oHeart): y - 1 a step, its two frames in turn (image_speed 1), gone
; when its alarm (30) ends ----
dz_heart:
    DEC DZLF,X
    BEQ dzh_k
    LDA DZYL,X
    BNE dzh_d
    DEC DZYH,X
dzh_d:
    DEC DZYL,X
    LDA DZAN,X
    EOR #16
    STA DZAN,X
    RTS
dzh_k:
    JMP dz_kill

; ---- blood, flames (oDetritus, oBlood, oFlame) ----
dz_det:
    LDA DZLF,X                  ; life
    BNE dzd_live
    JMP dz_die
dzd_live:
    DEC DZLF,X
    LDA DZK,X                   ; blood's image_index: 0.3 a step (5/16), 3 frames
    CMP #DZ_BLOOD
    BNE dzd_mx
    LDA DZAN,X
    CLC
    ADC #5
    CMP #48
    BCC dzd_an
    SBC #48
dzd_an:
    STA DZAN,X
dzd_mx:
    LDA #0                      ; DZU0: what the moves met (1 a wall, 2 the floor, 4 a
    STA DZU0                    ;   ceiling)
    LDY #0                      ; x += xVel
    LDA DZVXH,X
    BPL dzd_x0
    DEY
dzd_x0:
    STY DZT0
    LDA DZXF,X
    CLC
    ADC DZVXL,X
    STA DZXF,X
    LDA DZXL,X
    ADC DZVXH,X
    STA DZXL,X
    LDA DZXH,X
    ADC DZT0
    STA DZXH,X
    LDA DZVXH,X                 ; the side it moves to: in a solid, back to where moveTo
    BMI dzd_xl                  ;   stops (that side's point just inside the wall)
    LDA #4
    LDY #0
    JSR dz_pt
    BEQ dzd_my
    LDA DZTXL                   ; x + 4 at the cell's left edge
    AND #$F0
    SEC
    SBC #4
    STA DZXL,X
    LDA DZTXH
    SBC #0
    JMP dzd_xs
dzd_xl:
    LDA #$FB
    LDY #0
    JSR dz_pt
    BEQ dzd_my
    LDA DZTXL                   ; x - 5 at the cell's right edge
    AND #$F0
    CLC
    ADC #20
    STA DZXL,X
    LDA DZTXH
    ADC #0
dzd_xs:
    STA DZXH,X
    LDA #0
    STA DZXF,X
    LDA #1
    STA DZU0
dzd_my:
    LDY #0                      ; y += yVel
    LDA DZVYH,X
    BPL dzd_y0
    DEY
dzd_y0:
    STY DZT0
    LDA DZYF,X
    CLC
    ADC DZVYL,X
    STA DZYF,X
    LDA DZYL,X
    ADC DZVYH,X
    STA DZYL,X
    LDA DZYH,X
    ADC DZT0
    STA DZYH,X
    LDA DZVYH,X
    BMI dzd_yu
    LDA #0
    LDY #4
    JSR dz_pt
    BEQ dzd_b
    LDA DZTYL                   ; y + 4 at the cell's top
    AND #$F0
    SEC
    SBC #4
    STA DZYL,X
    LDA DZTYH
    SBC #0
    LDY #2
    JMP dzd_ys
dzd_yu:
    LDA #0
    LDY #$FB
    JSR dz_pt
    BEQ dzd_b
    LDA DZTYL                   ; y - 5 at the cell's bottom
    AND #$F0
    CLC
    ADC #20
    STA DZYL,X
    LDA DZTYH
    ADC #0
    LDY #4
dzd_ys:
    STA DZYH,X
    LDA #0
    STA DZYF,X
    TYA
    ORA DZU0
    STA DZU0
dzd_b:
    LDA DZVYH,X                 ; yVel < 6: + grav
    BMI dzd_g
    CMP #6
    BCS dzd_top
dzd_g:
    LDA DZVYL,X
    CLC
    ADC DZGR,X
    STA DZVYL,X
    LDA DZVYH,X
    ADC #0
    STA DZVYH,X
dzd_top:
    LDA DZVYH,X                 ; a ceiling (met going up), rising: yVel = -yVel * 0.8
    BPL dzd_side
    LDA DZU0
    AND #4
    BEQ dzd_side
    LDA #0                      ; v = -yVel; v - v / 4 + v / 16
    SEC
    SBC DZVYL,X
    STA DZT0
    LDA #0
    SBC DZVYH,X
    STA DZT1
    LSR A
    STA DZU1
    LDA DZT0
    ROR A
    STA DZU2
    LSR DZU1
    ROR DZU2
    LDA DZT0
    SEC
    SBC DZU2
    STA DZT0
    LDA DZT1
    SBC DZU1
    STA DZT1
    LSR DZU1
    ROR DZU2
    LSR DZU1
    ROR DZU2
    LDA DZT0
    CLC
    ADC DZU2
    STA DZVYL,X
    LDA DZT1
    ADC DZU1
    STA DZVYH,X
dzd_side:
    LDA DZU0                    ; a wall (met): xVel = -xVel * 0.5
    LSR A
    BCC dzd_bot
    LDA DZVXH,X
    CMP #$80
    ROR A
    STA DZT1
    LDA DZVXL,X
    ROR A
    EOR #$FF
    CLC
    ADC #1
    STA DZVXL,X
    LDA DZT1
    EOR #$FF
    ADC #0
    STA DZVXH,X
dzd_bot:
    LDA DZU0                    ; the floor (met): life 20 at most; yVel over 1: -yVel *
    AND #2                      ;   0.5, else 0
    BEQ dzd_fast
    LDA DZLF,X
    CMP #21
    BCC dzd_l20
    LDA #20
    STA DZLF,X
dzd_l20:
    LDA DZVYH,X
    BMI dzd_y00
    CMP #2
    BCS dzd_yb
    CMP #1
    BNE dzd_y00
    LDA DZVYL,X
    BEQ dzd_y00
dzd_yb:
    LDA DZVYH,X
    LSR A
    STA DZT1
    LDA DZVYL,X
    ROR A
    EOR #$FF
    CLC
    ADC #1
    STA DZVYL,X
    LDA DZT1
    EOR #$FF
    ADC #0
    STA DZVYH,X
    JMP dzd_fast
dzd_y00:
    LDA #0
    STA DZVYL,X
    STA DZVYH,X
dzd_fast:
    LDA DZVYH,X                 ; yVel > 6: gone
    BMI dzd_r
    CMP #6
    BCC dzd_r
    BNE dz_die
    LDA DZVYL,X
    BNE dz_die
dzd_r:
    RTS
dz_die:                         ; gone; a flame leaves a smoke puff where it was
    LDX DZI
    LDA DZK,X
    CMP #DZ_FLAME
    BNE dzd_gone
    LDA #DZ_SMOKE
    STA DZK,X
    LDA #0
    STA DZAN,X
    STA DZYF,X
    RTS
dzd_gone:
    LDA #0
    STA DZK,X
    RTS

; ---- the point (x + A, y + Y) of particle DZI (A, Y signed) into DZTX, DZTY: in a solid
; map cell, or off the map? (Z clear: yes). X: DZI after ----
dz_pt:
    LDX DZI
    STA DZT1
    CLC
    ADC DZXL,X
    STA DZTXL
    LDA DZT1
    BMI dzt_xn
    LDA DZXH,X
    ADC #0
    JMP dzt_xs
dzt_xn:
    LDA DZXH,X
    ADC #$FF
dzt_xs:
    STA DZTXH
    STY DZT1
    TYA
    CLC
    ADC DZYL,X
    STA DZTYL
    LDA DZT1
    BMI dzt_yn
    LDA DZYH,X
    ADC #0
    JMP dzt_ys
dzt_yn:
    LDA DZYH,X
    ADC #$FF
dzt_ys:
    STA DZTYH
    CMP #3                      ; the row: y >> 4 (off the map: solid)
    BCS dzt_out
    STA DZT1
    LDA DZTYL
    LSR DZT1
    ROR A
    LSR DZT1
    ROR A
    LSR A
    LSR A
    CMP #DZMH
    BCS dzt_out
    TAY
    LDA DZTXH                   ; the column: x >> 4
    CMP #3
    BCS dzt_out
    STA DZT1
    LDA DZTXL
    LSR DZT1
    ROR A
    LSR DZT1
    ROR A
    LSR A
    LSR A
    CMP #DZMW
    BCS dzt_out
    STA DZT1
    LDA LMROWLO,Y
    STA PTR3
    LDA LMROWHI,Y
    STA PTR3+1
    LDY DZT1
    LDA (PTR3),Y
    AND #1
    LDX DZI
    TAY
    RTS
dzt_out:
    LDX DZI
    LDA #1
    RTS

; ---- the draw: each at ((x - 4) / 2, y - 4), its kind's frame ----
dz_draw:
    LDA #81                    ;@PROF
    STA MARK                  ;@PROF
    LDX #7
dzw_l:
    LDA DZK,X
    BEQ dzw_n
    STX DZI
    TAY
    LDA DZAN,X
    LSR A
    LSR A
    LSR A
    LSR A
    CLC
    ADC DZBASE,Y
    TAY
    LDA DZGLO,Y
    STA SGLO
    LDA DZPW,Y
    STA SPW
    LDA DZPG,Y
    STA SPG
    LDY DZK,X                   ; (its origin: 4, 4; the flash's 8, 8)
    LDA DZXL,X
    SEC
    SBC DZORG,Y
    STA SXL
    LDA DZXH,X
    SBC #0
    LSR A
    STA SXH
    ROR SXL
    LDA DZYL,X
    SEC
    SBC DZORG,Y
    STA SYL
    LDA DZYH,X
    SBC #0
    STA SYH
    JSR spr_emit
    LDX DZI
dzw_n:
    DEX
    BPL dzw_l
    LDA #4                    ;@PROF
    STA MARK                  ;@PROF
    RTS

DZBASE:                         ; by kind: the first frame (DZGLO's), the frames, the
    .byte 0,0,3,4,12,21,31,41   ;   origin (the shotgun's flash, left and right: 5, 6;
DZNF:                           ;   the heart 7)
    .byte 0,3,1,8,9,10,10,2
DZORG:
    .byte 4,4,4,4,4,8,8,8

; ==========================================================================
; oLevel's step, its shake (en_step: before the activation, so it moves the view the
; activation and the view tests use). global.shake (SHAKE) > 0: the view's border 0 with
; the player within 96 of the room's top or foot (y < 96 or y > 448), else 96; the view
; (OVY, and the screen's camera CY with it) + 3 with the toggle or at the room's top
; (toggle off), else - 3 (toggle on); the count down. The step after the count reaches
; 0: the border back to 96 (SHVB). The follow at the step's end (camera) uses the border;
; it and the room's edges clamp the view as GM8's does.
; ==========================================================================
lv_shake:
    LDA SHAKE
    BNE lvs_go
    LDA #96                     ; (no shake: the border 96)
    LDX #145
    LDY #144
    JMP lvs_bs
lvs_go:
    LDA PYH                     ; y < 96 or y > 448 ($1C0): border 0
    BNE lvs_hi
    LDA PYL
    CMP #96
    BCC lvs_b0
    BCS lvs_bn
lvs_hi:
    CMP #2
    BCS lvs_b0
    LDA PYL
    CMP #$C1
    BCS lvs_b0
lvs_bn:
    LDA #96
    LDX #145
    LDY #144
    BNE lvs_bs
lvs_b0:
    LDA #0
    LDX #241
    LDY #240
lvs_bs:
    STA OVB
    STX OVD
    STY OVS
    EOR #96                     ; (SHVB: non-zero with the border 0)
    STA SHVB
    LDA SHAKE
    BEQ lvs_r
    LDA SHTOG                   ; the toggle, or the view at the room's top: + 3
    BNE lvs_up
    LDA OVYH
    BMI lvs_up
    ORA OVYL
    BEQ lvs_up
    LDA OVYL                    ; else - 3, the toggle on
    SEC
    SBC #3
    STA OVYL
    BCS lvs_d1
    DEC OVYH
lvs_d1:
    LDA CYL
    SEC
    SBC #3
    STA CYL
    BCS lvs_d2
    DEC CYH
lvs_d2:
    LDA #1
    STA SHTOG
    DEC SHAKE
lvs_r:
    RTS
lvs_up:
    LDA OVYL
    CLC
    ADC #3
    STA OVYL
    BCC lvs_u1
    INC OVYH
lvs_u1:
    LDA CYL
    CLC
    ADC #3
    STA CYL
    BCC lvs_u2
    INC CYH
lvs_u2:
    LDA #0
    STA SHTOG
    DEC SHAKE
    RTS

; ==========================================================================
; oLevel's step (en_step, after the player's): the shake (lv_shake), then
; instance_deactivate_region / instance_activate_region with the view +-96: a slot is
; active if its box meets VX-96 .. VX+416 by OVY-96 .. OVY+336, the box GM's (the
; sprite's bounding box: ETAX/ETAY its left and top from the slot's x, y, which keep the
; sprite's corner; ETAR/ETAB its right and bottom, exclusive). Skulls, jars and the damsel
; take the level's first step wherever they are (made before oLevel). Then the region's
; cells (ACLO..ARHI: a cell meets the region) for the neighbourhoods (nb_edge), which are
; made again (NBCX $FF); the view test's bounds (VX-19, OVY-19).
; ==========================================================================
lv_step:
    JSR lv_feel
    JSR lv_shake
    LDA VXL                     ; the region's corner: VX - 96, OVY - 96
    SEC
    SBC #96
    STA AXBL
    LDA VXH
    SBC #0
    STA AXBH
    LDA OVYL
    SEC
    SBC #96
    STA AYBL
    LDA OVYH
    SBC #0
    STA AYBH
    LDA VXL                     ; the view test's: VX - 19, OVY - 19
    SEC
    SBC #19
    STA IVXL
    LDA VXH
    SBC #0
    STA IVXH
    LDA OVYL
    SEC
    SBC #19
    STA IVYL
    LDA OVYH
    SBC #0
    STA IVYH
    LDA LSTEPL                  ; the level's first step: every cell (the original's
    ORA LSTEPH                  ;   things made before oLevel step before its first
    BNE lvs_ft                  ;   deactivation); the next sets the region's
    JSR lv_all
    LDA OVYL
    EOR #$FF
    STA LVOY
    JMP lvs_nb
lvs_ft:
    LDA OVYL                    ; the view unmoved: the region's cells as they were
    CMP LVOY
    BNE lvs_mv
    LDA VXL
    CMP LVX
    BNE lvs_mv
    JMP lvs_act
lvs_mv:
    LDA VXL
    STA LVX
    LDA AXBL                    ; the cells: columns (VX-96) >> 4 .. (VX-96+511) >> 4,
    LDY AXBH                    ;   rows (OVY-96) >> 4 .. (OVY-96+431) >> 4 (0 at least)
    JSR lv_cell
    STA ACLO
    LDA AXBL
    CLC
    ADC #<511
    TAX
    LDA AXBH
    ADC #>511
    TAY
    TXA
    JSR lv_cell
    STA ACHI
    LDA AYBL
    LDY AYBH
    JSR lv_cell
    STA ARLO
    LDA AYBL
    CLC
    ADC #<431
    TAX
    LDA AYBH
    ADC #>431
    TAY
    TXA
    JSR lv_cell
    STA ARHI
    LDA OVYL                    ; the view's y moved: the row above the region's foot
    CMP LVOY                    ;   into the loose re-check (a thing there may have
    BEQ lvs_tr                  ;   its floor outside the region: it falls); a blast's
    LDX BRX0                    ;   cells waiting: the next step (not one rectangle
    INX                         ;   over both)
    BNE lvs_tr
    STA LVOY
    LDA ACLO
    CMP BRX0
    BCS lvf_1
    STA BRX0
lvf_1:
    LDA ACHI
    CMP BRX1
    BCC lvf_2
    STA BRX1
lvf_2:
    LDA ARHI
    CMP BRY0
    BCS lvf_3
    STA BRY0
lvf_3:
    LDA ARHI
    CMP BRY1
    BCC lvf_4
    STA BRY1
lvf_4:
    LDA #1
    STA TRCHK
lvs_tr:
    JSR lv_traps
lvs_nb:
    LDA #$FF                    ; (the neighbourhoods made again in the new region)
    STA NBCX
lvs_act:
    LDA #0                      ; the push block candidates: on demand
    STA VBV
    LDX #0
    JMP lva_l
lva_skip:
    INX
lva_l:
    CPX NEN
    BCC lva_one
    RTS
lva_one:
    LDA #0
    STA EACT,X
    LDY ETYP,X
    BEQ lva_skip
    CPY #ET_OTHER
    BEQ lva_skip
    CPY #ET_DAMSEL              ; a skull, a jar or the damsel on the level's first step:
    BEQ lva_s0                  ;   active wherever it is
    CPY #ET_SKULL
    BCC lva_reg
    CPY #ET_JAR+1
    BCS lva_reg
lva_s0:
    LDA LSTEPL
    ORA LSTEPH
    BEQ lva_on
lva_reg:
    LDA EXL,X                   ; D = x - (VX - 96): 0 .. 255 in; 256 .. 511 in if
    SEC                         ;   D + left < 512; -256 .. -1 in if D + right > 0
    SBC AXBL
    STA ET0
    LDA EXH,X
    SBC AXBH
    BEQ lva_y
    CMP #1
    BNE lva_xn
    LDA ET0
    CLC
    ADC ETAX,Y
    BCC lva_y
    BCS lva_skip
lva_xn:
    CMP #$FF
    BNE lva_skip
    LDA ET0
    CLC
    ADC ETAR,Y
    BCC lva_skip
    BEQ lva_skip
lva_y:
    LDA EYL,X                   ; D = y - (OVY - 96): 0 .. 255 in; 256 .. 431 in if
    SEC                         ;   D + top < 432; -256 .. -1 in if D + bottom > 0
    SBC AYBL
    STA ET0
    LDA EYH,X
    SBC AYBH
    BEQ lva_on
    CMP #1
    BNE lva_yn
    LDA ET0
    CLC
    ADC ETAY,Y
    BCS lva_yo
    CMP #$B0
    BCS lva_yo
    BCC lva_on
lva_yn:
    CMP #$FF
    BNE lva_yo
    LDA ET0
    CLC
    ADC ETAB,Y
    BCC lva_yo
    BEQ lva_yo
lva_on:
    LDA #1
    STA EACT,X
lva_yo:
    JMP lva_skip

lv_all:                         ; every cell active (a level's start, its first step)
    LDA #0
    STA ACLO
    STA ARLO
    LDA #$FF
    STA ACHI
    STA ARHI
    RTS

lv_cell:                        ; (A, Y: a signed 16-bit coordinate) its cell, 0 if below 0
    CPY #$80
    BCS lvc_0
    STA ET0
    TYA
    ASL A
    ASL A
    ASL A
    ASL A
    STA ET1
    LDA ET0
    LSR A
    LSR A
    LSR A
    LSR A
    ORA ET1
    RTS
lvc_0:
    LDA #0
    RTS

; ---- the neighbourhood (ebase's NB: rows ECY0-1 .. +1, columns ECX0-1 .. +1) on the
; region's edge: a cell outside ACLO..ACHI, ARLO..ARHI reads empty (its solid, web,
; spikes, ladder deactivated) ----
nb_edge:
    LDX #0
    LDY ECY0
    DEY
    STY NBT0
nbe_r:
    LDY ECX0
    DEY
    LDA NBT0
    CMP ARLO
    BCC nbe_z3
    LDA ARHI
    CMP NBT0
    BCC nbe_z3
    JSR nbe_c
    JSR nbe_c
    JSR nbe_c
    JMP nbe_n
nbe_z3:
    LDA #0
    STA NB,X
    STA NB+1,X
    STA NB+2,X
    INX
    INX
    INX
nbe_n:
    INC NBT0
    CPX #9
    BCC nbe_r
    RTS
nbe_c:
    CPY ACLO
    BCC nbe_cz
    TYA
    CMP ACHI
    BEQ nbe_cn
    BCC nbe_cn
nbe_cz:
    LDA #0
    STA NB,X
nbe_cn:
    INX
    INY
    RTS

; the types' activation boxes (the sprite each moves with most: tools' build/harness/
; actbox.py): left, top, right and bottom (exclusive) from the slot's x, y
ETAX:
    .byte 0,0,3,0,0,0,1,1,1,2,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,0,3,3,2,1,2,2,2,1,2,0,2,2
ETAY:
    .byte 0,3,0,0,5,0,0,0,2,1,0,0,0,0,0,0,1,2,0,3,0,0,6,3,1,1,5,6,8,6,4,0,1,5,0,0,2,1
ETAR:
    .byte 0,16,14,16,16,16,31,31,14,14,0,0,0,0,0,0,8,48,8,8,4,8,16,8,8,8,13,15,14,15,14,14,14,15,14,16,6,15
ETAB:
    .byte 0,16,12,10,16,16,16,32,13,16,0,0,0,0,0,0,8,46,8,8,4,8,16,8,8,8,14,16,16,16,12,12,10,16,16,16,6,8

; ---- the arrow traps' boxes and traps (src/mines.asm's tables) against the region: TTF
; bit 3 the trap's cell outside it, bit 4 the box (x0 .. x1 inclusive, rows y+1 .. y+14)
; outside it ----
TTX0L      = $4EA0
TTX0H      = $4EAC
TTX1L      = $4EB8
TTX1H      = $4EC4
TTYL       = $4ED0
TTYH       = $4EDC
TTF        = $4EE8
TTC        = $4EF4
TTR        = $4F00
lv_traps:
    LDX TTN
lvt_l:
    DEX
    BPL lvt_1
    RTS
lvt_1:
    LDA TTF,X
    AND #$E7
    STA TTF,X
    LDA TTC,X                   ; the trap: its cell
    CMP ACLO
    BCC lvt_t
    LDA ACHI
    CMP TTC,X
    BCC lvt_t
    LDA TTR,X
    CMP ARLO
    BCC lvt_t
    LDA ARHI
    CMP TTR,X
    BCS lvt_b
lvt_t:
    LDA TTF,X
    ORA #8
    STA TTF,X
lvt_b:
    LDA TTX1L,X                 ; the box: x1 - (VX - 96) >= 0
    SEC
    SBC AXBL
    LDA TTX1H,X
    SBC AXBH
    BMI lvt_o
    LDA TTX0L,X                 ; x0 - (VX - 96) < 512
    SEC
    SBC AXBL
    LDA TTX0H,X
    SBC AXBH
    BMI lvt_y
    CMP #2
    BCS lvt_o
lvt_y:
    LDA TTYL,X                  ; y + 14 - (OVY - 96) >= 0
    CLC
    ADC #14
    STA ET0
    LDA TTYH,X
    ADC #0
    STA ET1
    LDA ET0
    SEC
    SBC AYBL
    LDA ET1
    SBC AYBH
    BMI lvt_o
    LDA TTYL,X                  ; y + 1 - (OVY - 96) < 432 ($1B0)
    CLC
    ADC #1
    STA ET0
    LDA TTYH,X
    ADC #0
    STA ET1
    LDA ET0
    SEC
    SBC AYBL
    STA ET0
    LDA ET1
    SBC AYBH
    BMI lvt_n
    BEQ lvt_n
    CMP #1
    BNE lvt_o
    LDA ET0
    CMP #$B0
    BCC lvt_n
lvt_o:
    LDA TTF,X
    ORA #$10
    STA TTF,X
lvt_n:
    JMP lvt_l

; ==========================================================================
; The arrow traps' trigger boxes, made on the level's first step (bank 1's traps_coll;
; moved here from src/mines.asm, which keeps the boxes' collisions and the firing).
; The tables TTX0L .. TTR are above (lv_traps).
; ==========================================================================
TTMAX      = 12
TTI        = $4E8F
TBX        = $4E92            ; tt_build's cell, kind, step, count
TBY        = $4E93
TBK        = $4E94
TBN        = $4E95
TBCL       = $4E96
TBCH       = $4E97
tt_build:                       ; the traps among the solids, in the order made (GSOL)
    LDA #0
    STA TTN
    LDA #<GSOL
    STA PTR2
    LDA #>GSOL
    STA PTR2+1
    LDA GNSOL
    STA TBCL
    LDA GNSOLH
    STA TBCH
ttb_l:
    LDA TBCL
    ORA TBCH
    BNE ttb_one
    RTS
ttb_one:
    LDY #0
    LDA (PTR2),Y
    CMP #$FF
    BEQ ttb_n
    STA TBX
    INY
    LDA (PTR2),Y
    STA TBY
    TAX
    LDA MGRL,X
    STA PTR
    LDA MGRH,X
    STA PTR+1
    LDY TBX
    LDA (PTR),Y
    AND #31
    CMP #GK_ARROWL
    BEQ ttb_add
    CMP #GK_ARROWR
    BNE ttb_n
ttb_add:
    JSR tt_add
ttb_n:
    LDA PTR2
    CLC
    ADC #2
    STA PTR2
    BCC ttb_c
    INC PTR2+1
ttb_c:
    LDA TBCL
    BNE ttb_c1
    DEC TBCH
ttb_c1:
    DEC TBCL
    JMP ttb_l

tt_add:                         ; a trap of kind A at (TBX, TBY): its box
    LDX TTN
    CPX #TTMAX
    BCC tta_go
    RTS
tta_go:
    STA TBK
    LDA TBX
    STA TTC,X
    LDA TBY
    STA TTR,X
    STA MT0                     ; y = row * 16
    LSR A                       ; (its row pair: WRP bit 1)
    STX TTI
    TAX
    LDA WRP,X
    ORA #2
    STA WRP,X
    LDX TTI
    LDA #0
    STA MT1
    JSR tt_x16
    LDA MT0
    STA TTYL,X
    LDA MT1
    STA TTYH,X
    LDA TBX                     ; x = column * 16 (MT, kept for the box)
    STA MT0
    LDA #0
    STA MT1
    JSR tt_x16
    LDA #1                      ; k: the first solid cell along the row
    STA TBN
tta_k:
    LDA TBK
    CMP #GK_ARROWR
    BEQ tta_kr
    LDA TBX
    SEC
    SBC TBN
    BCC tta_kn
    JMP tta_kt
tta_kr:
    LDA TBX
    CLC
    ADC TBN
    CMP #LW
    BCS tta_kn
tta_kt:
    TAY
    JSR tt_solid
    BNE tta_kd
    INC TBN
    LDA TBN
    CMP #7
    BCC tta_k
tta_kn:
    LDA #7                      ; none
    STA TBN
tta_kd:
    LDX TTN
    LDA TBK
    CMP #GK_ARROWR
    BEQ tta_r
    LDA #0                      ; left
    STA TTF,X
    LDA TBN
    CMP #1
    BNE tta_l2
    LDA #$F0                    ; k 1: x - 16 .. x - 1
    JSR tt_x0
    LDA #$FF
    JMP tt_x1
tta_l2:
    LDA TBN                     ; x - 16k + 15 .. x - 2
    ASL A
    ASL A
    ASL A
    ASL A
    EOR #$FF
    CLC
    ADC #16                     ; (-16k + 15, as a byte)
    JSR tt_x0
    LDA #$FE
    JMP tt_x1
tta_r:
    LDA #1                      ; right
    STA TTF,X
    LDA #16
    JSR tt_x0
    LDA TBN
    CMP #7
    BCC tta_r6
    LDA #6
tta_r6:
    CMP #1
    BNE tta_r2
    LDA #2                      ; k 1: .. x + 31
tta_r2:
    ASL A                       ; x + 16k - 1
    ASL A
    ASL A
    ASL A
    SEC
    SBC #1
    JSR tt_x1u
    RTS

tt_x16:                         ; MT *= 16
    ASL MT0
    ROL MT1
    ASL MT0
    ROL MT1
    ASL MT0
    ROL MT1
    ASL MT0
    ROL MT1
    RTS
tt_x0:                          ; box X's x0 = MT + A (signed)
    LDY #0
    CMP #$80
    BCC ttx0_p
    DEY
ttx0_p:
    CLC
    ADC MT0
    STA TTX0L,X
    TYA
    ADC MT1
    STA TTX0H,X
    RTS
tt_x1:                          ; box X's x1 = MT + A (signed); the box made
    LDY #0
    CMP #$80
    BCC ttx1_p
    DEY
ttx1_p:
    CLC
    ADC MT0
    STA TTX1L,X
    TYA
    ADC MT1
    STA TTX1H,X
    INC TTN
    RTS
tt_x1u:                         ; box X's x1 = MT + A (0 .. 255); the box made
    CLC
    ADC MT0
    STA TTX1L,X
    LDA MT1
    ADC #0
    STA TTX1H,X
    INC TTN
    RTS

tt_solid:                       ; cell (Y, TBY) solid (a solid, or a push block): Z clear
    LDX TBY
    LDA LMROWLO,X
    STA PTR3
    LDA LMROWHI,X
    STA PTR3+1
    LDA (PTR3),Y
    AND #1
    BNE tts_r
    LDA MGRL,X
    STA PTR3
    LDA MGRH,X
    STA PTR3+1
    LDA (PTR3),Y
    AND #31
    CMP #GK_PUSH
    BEQ tts_y
    LDA #0
tts_r:
    RTS
tts_y:
    LDA #1
    RTS


; ==========================================================================
; An enemy burning (oEnemy's step, line 120, inside its view test; en_step calls it
; before the type's own step while EBURN > 0; slot EK, its x, y in EXC, EYC): in view,
; rand(1,5) == 1: a flame at (x + rand(0, sprite_width), y + rand(0, sprite_height)),
; all from its own stream; burning - 1 ----
; ==========================================================================
en_burn:
    JSR en_inview
    BCC enbu_r
    LDA #5
    JSR en_rand
    BNE enbu_d
    LDX EK
    LDY ETYP,X
    LDA ENBW,Y
    JSR en_rand
    CLC
    ADC EXCL
    STA DZSXL
    LDA EXCH
    ADC #0
    STA DZSXH
    LDX EK
    LDY ETYP,X
    LDA ENBH,Y
    JSR en_rand
    CLC
    ADC EYCL
    STA DZSYL
    LDA EYCH
    ADC #0
    STA DZSYH
    LDA #DZ_BURN
    STA DZSK
    LDA #1
    STA DZSN
    JSR dz_spawn
enbu_d:
    LDX EK
    DEC EBURN,X
enbu_r:
    LDX EK
    RTS
ENBW:                           ; sprite_width + 1, sprite_height + 1 by type (0-9)
    .byte 0,17,17,17,17,17,33,33,17,17
ENBH:
    .byte 0,17,17,17,17,17,17,33,17,17

; ==========================================================================
; The shop's selling (moved from bank 3, which is full): the pay key.
; ==========================================================================
SKROOM     = EN0RL            ; (the shopkeeper's shop room: src/shopkeeper.asm)
SKT3       = $4F0F            ; (the goods' number 0-3: as src/shopkeeper.asm's)
lv_rcx:                         ; (A, Y: x) its room column: x < 176: 0, else (x - 16) / 160,
    SEC                         ;   at most 3 (scrGetRoomX)
    SBC #16
    STA MT0
    TYA
    SBC #0
    BCC lvrx_0
    TAY
    LDX #0
lvrx_l:
    LDA MT0
    CMP #160
    TYA
    SBC #0
    BCC lvrx_r
    LDA MT0
    SBC #160
    STA MT0
    TYA
    SBC #0
    TAY
    INX
    CPX #3
    BCC lvrx_l
lvrx_r:
    TXA
    RTS
lvrx_0:
    LDA #0
    RTS
lv_rcy:                         ; (A, Y: y) its room row: y < 144: 0, else (y - 16) / 128,
    SEC                         ;   at most 4 (scrGetRoomY)
    SBC #16
    STA MT0
    TYA
    SBC #0
    BCC lvrx_0
    STA MT1
    LDA MT0
    ASL A
    ROL MT1
    LDA MT1
    CMP #4
    BCC lvry_r
    LDA #4
lvry_r:
    RTS

; ---- the pay key (oPlayer1 line 1632; bank 2's im_use, entry 66: carry set, the goods
; used up, for im_use to take away): not dead or stunned, in the
; shop's room, a shopkeeper about, holding goods for sale: their cost (BCD: the base, +
; a tenth of it for each level past 2) over the money: let go; else paid, and
; scrStealItem: a bomb bag 3 bombs, a box 12, a rope pile 3 ropes (gone); the shotgun
; no longer for sale (still held) ----
SKC0       = $4F0C            ; (the cost, BCD: SKT0 .. SKT2's bytes)
SKC1       = $4F0D
SKC2       = $4F0E
sk_pay:
    LDA DEAD
    ORA STUNNED
    BNE skpy_r
    LDX HOLD
    BEQ skpy_kz
    LDA EFACE-1,X
    BMI skpy_gd
skpy_kz:
    JMP kz_pay                  ; (no goods held: the kissing parlour's)
skpy_gd:
    LDY #0                      ; the shopkeeper: his room the shop's
skpy_k:
    CPY NEN
    BCS skpy_r
    LDA ETYP,Y
    CMP #ET_SHOP
    BEQ skpy_g
    INY
    JMP skpy_k
skpy_r:
    CLC
    RTS
skpy_g:
    STY SKT3
    LDA PXL                     ; the player's room
    LDY PXH
    JSR lv_rcx
    STA MT2
    LDA PYL
    LDY PYH
    JSR lv_rcy
    ASL A
    ASL A
    ORA MT2
    LDY SKT3
    CMP SKROOM,Y
    BNE skpy_r
    JSR sk_gnum                 ; its cost: by type (31 bag, 32 pile, 33 box, 37 shotgun)
    JMP skpy_c
sk_gnum:                        ; the held goods' number (0 bag, 1 pile, 2 box, 3 shotgun)
    LDX HOLD
    DEX
    LDA ETYP,X
    LDY #0
    CMP #ET_BBAG
    BEQ skgn_r
    INY
    CMP #ET_RPILE
    BEQ skgn_r
    INY
    CMP #ET_BBOX
    BEQ skgn_r
    INY
skgn_r:
    RTS
skpy_c:
    STY SKT3                    ; (its number 0-3)
    JSR sk_cost
    LDA MONEY0                  ; money - cost (BCD): short of it, let go
    SEC
    SED
    SBC SKC0
    STA MT0
    LDA MONEY1
    SBC SKC1
    STA MT1
    LDA MONEY2
    SBC SKC2
    CLD
    BCS skpy_pay
    LDX #M_POOR                 ; YOU HAVEN'T GOT ENOUGH MONEY!: let go
    JSR msg_show
    LDA #0
    STA HOLD
    CLC
    RTS
skpy_pay:
    STA MONEY2
    LDA MT1
    STA MONEY1
    LDA MT0
    STA MONEY0
    JSR sk_stealit              ; (a purchase: its message 80 steps)
    PHP
    LDA #80
    STA MSGT
    PLP
    RTS
sk_cost:                        ; goods SKT3's cost (BCD, SKC0..2): the base, + its tenth
    LDY SKT3                    ;   for each level past 2
    LDA SKCB0,Y
    STA SKC0
    LDA SKCB1,Y
    STA SKC1
    LDA SKCB2,Y
    STA SKC2
    LDA GLV
    SEC
    SBC #2
    BEQ skco_r
    BCC skco_r
    TAX
    SED
skco_l:
    LDY SKT3
    CLC
    LDA SKC0
    ADC SKCI0,Y
    STA SKC0
    LDA SKC1
    ADC SKCI1,Y
    STA SKC1
    LDA SKC2
    ADC SKCI2,Y
    STA SKC2
    DEX
    BNE skco_l
    CLD
skco_r:
    RTS
sk_stealit:                     ; scrStealItem (goods number SKT3): YOU GOT ..., the sound;
    LDA SKT3                    ;   the shotgun no longer for sale (carry clear); the rest
    CLC                         ;   used up
    ADC #M_GOTBAG
    TAX
    JSR msg_show
    LDA #SN_PICKUP
    JSR sfx_req
    LDX HOLD
    DEX
    LDA SKT3
    CMP #3
    BNE skpy_b
    LDA EFACE,X                 ; the shotgun: its cost 0, still held
    AND #$7F
    STA EFACE,X
    CLC
    RTS
skpy_b:
    SED                         ; a bag 3 bombs, a box 12, a pile 3 ropes
    CLC
    LDY SKT3
    CPY #1
    BEQ skpy_rp
    LDA BOMBS
    ADC SKGOT,Y
    STA BOMBS
    JMP skpy_g2
skpy_rp:
    LDA ROPES
    ADC #3
    STA ROPES
skpy_g2:
    CLD
    SEC                         ; (gone: bank 2's im_use takes it away)
    RTS
SKCB0:                          ; the bases (BCD, low to high): 2500, 2500, 10000, 15000
    .byte $00,$00,$00,$00
SKCB1:
    .byte $25,$25,$00,$50
SKCB2:
    .byte $00,$00,$01,$01
SKCI0:                          ; their tenths: 250, 250, 1000, 1500
    .byte $50,$50,$00,$00
SKCI1:
    .byte $02,$02,$10,$15
SKCI2:
    .byte $00,$00,$00,$00
SKGOT:                          ; bombs got: a bag 3, (a pile), a box 12 (BCD)
    .byte $03,$00,$12

; ==========================================================================
; Theft and anger (step 3b).
; ==========================================================================
SK_ATTACK  = 2
SKF_DEAD   = 2

; ---- scrShopkeeperAnger (A: why: 0 a thief, 1 a vandal, 2 a terrorist; the message is
; later): the shopkeeper (the first: one a level so far) not dead and not angered:
; ATTACK, thiefLevel + 2 (+ 3 a thief already) ----
sk_anger:
    STX SKWHY                   ; (X: why)
    LDY #0
skan_l:
    CPY NEN
    BCS skan_r
    LDA ETYP,Y
    CMP #ET_SHOP
    BEQ skan_k
    INY
    JMP skan_l
skan_k:
    LDA ECFL,Y
    AND #SKF_DEAD
    ORA SKANG
    BNE skan_r
    LDA #SK_ATTACK
    STA ESTAT,Y
    LDA SKCRIME
    AND #$7F
    CLC
    ADC #2
    CMP #3
    BCC skan_t
    ADC #0                      ; (a thief already: + 3; carry set here)
skan_t:
    STA MT2
    LDA SKCRIME
    AND #$80
    STA MT3
    ORA MT2
    STA SKCRIME
    LDX SKWHY                   ; (a murderer as he was: his crimes)
    LDA MT3
    BEQ skan_m
    LDX #3
skan_m:
    JSR msg_anger2
skan_r:
    RTS

; ---- the shop's room: SKT2 (the first shopkeeper's), carry set if there is one ----
sk_shoproom:
    LDY #0
sksr_l:
    CPY NEN
    BCS sksr_n
    LDA ETYP,Y
    CMP #ET_SHOP
    BEQ sksr_k
    INY
    JMP sksr_l
sksr_k:
    LDA SKROOM,Y
    STA SKT2
    SEC
    RTS
sksr_n:
    CLC
    RTS

; ---- the room of (A, Y: x; MT2, MT3: y): A (column + row * 4) ----
sk_roomof:
    JSR lv_rcx
    PHA
    LDA MT2
    LDY MT3
    JSR lv_rcy
    ASL A
    ASL A
    STA MT2
    PLA
    ORA MT2
    RTS

; ---- oPlayer1 line 816 (bank 2's im_use, first): holding goods for sale, the player's
; room not the shop's: scrStealItem, and the shopkeeper's anger (a thief). Carry set:
; the goods used up (im_use takes them away) ----
sk_theft:
    JSR kz_hsale                ; (goods or her for sale)
    BCC skth_n
    JSR sk_shoproom
    BCC skth_n
    LDA PYL
    STA MT2
    LDA PYH
    STA MT3
    LDA PXL
    LDY PXH
    JSR sk_roomof
    CMP SKT2
    BEQ skth_n
    LDX HOLD                    ; scrStealItem, then the anger (its message last)
    LDA ETYP-1,X
    CMP #ET_DAMSEL
    BNE skth_g
    JSR kz_love                 ; (her: YOU MUST BE IN LOVE!)
    JMP skth_a
skth_g:
    JSR sk_gnum
    STY SKT3
    JSR sk_stealit
skth_a:
    PHP
    LDX #0                      ; (COME BACK HERE, THIEF!)
    JSR sk_anger
    PLP
    RTS
skth_n:
    CLC
    RTS

; ---- oItem line 63 (bank 1's hv_step, goods for sale, in view; slot EK, its x, y in
; EXC, EYC): the shop not dealing (no shopkeeper, a thief, a murderer; angered): free;
; else out of the shop's room (its x, y: the slot + 8, + its origin's y): the anger (a
; thief), free ----
SKGOY:                          ; the goods' origin y: a bag, a pile, a box (31-33)
    .byte 6,5,8
sk_goods:
    LDA SKANG
    ORA SKCRIME
    BNE skgo_f
    JSR sk_shoproom
    BCC skgo_f
    LDX EK
    LDA ETYP,X
    LDY #4                      ; (the shotgun's origin y)
    CMP #ET_GUN
    BEQ skgo_y
    LDY #8                      ; (the damsel's)
    CMP #ET_DAMSEL
    BEQ skgo_y
    SEC
    SBC #ET_BBAG
    TAY
    LDA SKGOY,Y
    TAY
skgo_y:
    TYA
    CLC
    ADC EYCL
    STA MT2
    LDA EYCH
    ADC #0
    STA MT3
    LDA EXCL
    CLC
    ADC #8
    PHA
    LDA EXCH
    ADC #0
    TAY
    PLA
    JSR sk_roomof
    CMP SKT2
    BEQ skgo_r
    LDX #0                      ; (stolen: COME BACK HERE, THIEF!)
    JSR sk_anger
skgo_f:
    LDX EK
    LDA EFACE,X
    AND #$7F
    STA EFACE,X
    LDA ETYP,X                  ; (the damsel: cost 0, KZF_SALE)
    CMP #ET_DAMSEL
    BNE skgo_r
    LDA ECFL,X
    AND #$FF-KZF_SALE
    STA ECFL,X
skgo_r:
    LDX EK
    RTS

; ==========================================================================
; The kissing parlour (step 5a; the original's "Kissing" shop): oPlayer1 lines 1632-1730
; (the pay key), oDamsel's KISS (image_index 7: a heart and sndKiss; the animation's
; end: SLAVE, bank 3), oItem's step for her while for sale (sk_goods), oHeart (a
; particle, DZ_HEART). Her for sale: ECFL bit 5 (KZF_SALE: the original's cost > 0 and
; forSale), set at her create in the shop (bank 3's dm_init). A kiss costs
; getKissValue() = 10000 + 5000 * (level - 2) = 5000 * level; she costs three.
; ==========================================================================
KZ_SLAVE   = 5
KZ_KISS    = 6
KZ_DSKISS  = 12               ; (her kiss's sprite: bank 3's DS_KISS)
KZF_SALE   = 32
KZD        = $4F10            ; (her slot; the giant spider's GSCB, never at once)

; ---- a level's start: the parlour's frames (KZART) to MARIA's RAM block $40, columns
; KZC0 on in each page (the CPU writes her RAM through $C000-$FFFF) ----
kz_art:
    LDA #<KZART
    STA PTR2
    LDA #>KZART
    STA PTR2+1
    LDA #KZC0
    STA PTR
    LDA #$C0
    STA PTR+1
    LDX #16
kza_p:
    LDY #0
kza_c:
    LDA (PTR2),Y
    STA (PTR),Y
    INY
    CPY #KZN
    BCC kza_c
    LDA PTR2
    CLC
    ADC #KZN
    STA PTR2
    BCC kza_n
    INC PTR2+1
kza_n:
    INC PTR+1
    DEX
    BNE kza_p
    RTS

; ---- SKC0..2 (BCD) = a kiss's price (kz_kval: 5000 * level) or hers (kz_dval: three) ----
kz_dval:
    LDA GLV
    ASL A
    CLC
    ADC GLV
    JMP kz_v
kz_kval:
    LDA GLV
kz_v:
    TAX
    LDA #0
    STA SKC0
    STA SKC1
    STA SKC2
    TXA
    BEQ kzv_r
    SED
kzv_l:
    CLC
    LDA SKC1
    ADC #$50
    STA SKC1
    LDA SKC2
    ADC #0
    STA SKC2
    DEX
    BNE kzv_l
    CLD
kzv_r:
    RTS

; ---- money - SKC (BCD): carry set, paid; clear, short of it (unchanged) ----
kz_paid:
    LDA MONEY0
    SEC
    SED
    SBC SKC0
    STA MT0
    LDA MONEY1
    SBC SKC1
    STA MT1
    LDA MONEY2
    SBC SKC2
    CLD
    BCC kzpd_r
    STA MONEY2
    LDA MT1
    STA MONEY1
    LDA MT0
    STA MONEY0
kzpd_r:
    RTS

; ---- carry set: the player holds something for sale (goods: EFACE bit 7; the damsel:
; KZF_SALE) ----
kz_hsale:
    LDX HOLD
    BEQ kzh_n
    LDA EFACE-1,X
    BMI kzh_y
    LDA ETYP-1,X
    CMP #ET_DAMSEL
    BNE kzh_n
    LDA ECFL-1,X
    AND #KZF_SALE
    BEQ kzh_n
kzh_y:
    SEC
    RTS
kzh_n:
    CLC
    RTS

; ---- the damsel for sale: KZD her slot, carry set (the first; one a level) ----
kz_dfind:
    LDX #0
kzf_l:
    CPX NEN
    BCS kzh_n
    LDA ETYP,X
    CMP #ET_DAMSEL
    BNE kzf_x
    LDA ECFL,X
    AND #KZF_SALE
    BNE kzf_y
kzf_x:
    INX
    BNE kzf_l
kzf_y:
    STX KZD
    SEC
    RTS

; ---- (entry 87, and the pay) the parlour's pay key: not dead or stunned, no crime, the
; damsel for sale, the player in the shopkeeper's room, a kissing parlour (its sign);
; holding her, or holding nothing and within 16 of her (distance_to_object: the gap
; between the player's box and her sDamselLeft box, x - 6 .. x + 5 by y - 8 .. y + 7).
; Carry set: it's the parlour's ----
kz_near:
    LDA DEAD
    ORA STUNNED
    ORA SKCRIME
    BNE kzh_n
    JSR kz_dfind
    BCC kzn_r
    LDA HOLD
    BEQ kzn_f
    SEC
    SBC #1
    CMP KZD
    BNE kzh_n
    BEQ kzn_rm
kzn_f:
    JSR kz_dist16
    BCC kzn_r
kzn_rm:
    JSR sk_shoproom
    BCC kzn_r
    LDA PYL
    STA MT2
    LDA PYH
    STA MT3
    LDA PXL
    LDY PXH
    JSR sk_roomof
    CMP SKT2
    BNE kzh_n
    JSR msh_sign
    CPY #6
    BNE kzh_n
    SEC
kzn_r:
    RTS

; ---- carry set: the player's box within 16 of hers (dx^2 + dy^2 < 256) ----
kz_dist16:
    JSR ecl_pbox                ; CPL .. CPB (inclusive)
    LDX KZD
    LDA EXL,X                   ; her left (slot + 2) - the player's right
    CLC
    ADC #2
    STA MT0
    LDA EXH,X
    ADC #0
    STA MT1
    LDA MT0
    SEC
    SBC CPRL
    STA MT0
    LDA MT1
    SBC CPRH
    STA MT1
    JSR kz_d16
    BCS kzd_far
    STA MT2
    LDX KZD
    LDA EXL,X                   ; the player's left - her right (slot + 13)
    CLC
    ADC #13
    STA MT3
    LDA EXH,X
    ADC #0
    STA MT1
    LDA CPLL
    SEC
    SBC MT3
    STA MT0
    LDA CPLH
    SBC MT1
    STA MT1
    JSR kz_d16
    BCS kzd_far
    ORA MT2                     ; (one side's at most: dx)
    STA MT2
    LDX KZD
    LDA EYL,X                   ; her top (slot) - the player's bottom
    SEC
    SBC CPBL
    STA MT0
    LDA EYH,X
    SBC CPBH
    STA MT1
    JSR kz_d16
    BCS kzd_far
    STA MT3
    LDX KZD
    LDA EYL,X                   ; the player's top - her bottom (slot + 15)
    CLC
    ADC #15
    STA MT0
    LDA EYH,X
    ADC #0
    STA MT1
    LDA CPTL
    SEC
    SBC MT0
    STA MT0
    LDA CPTH
    SBC MT1
    STA MT1
    JSR kz_d16
    BCS kzd_far
    ORA MT3                     ; dy
    TAY
    LDA KZSQ,Y
    LDY MT2
    CLC
    ADC KZSQ,Y
    BCS kzd_far                 ; (256 or more)
    SEC
    RTS
kzd_far:
    CLC
    RTS
kz_d16:                         ; MT1:MT0 (signed): 0 or less: A 0; 1-15: A; else carry set
    LDA MT1
    BMI kz16_0
    BNE kz16_f
    LDA MT0
    CMP #16
    RTS
kz16_0:
    LDA #0
    CLC
    RTS
kz16_f:
    SEC
    RTS
KZSQ:
    .byte 0,1,4,9,16,25,36,49,64,81,100,121,144,169,196,225

; ---- (sk_pay's, no goods held: oPlayer1 lines 1636-1729) holding her: her price paid
; (scrStealItem: YOU MUST BE IN LOVE!, the message 80 steps), or let go and "YOU NEED
; $...!"; holding nothing: the kiss (money - its price, a life, her KISS, "NOW AIN'T SHE
; SWEET!") or "YOU NEED $...!". Carry clear (nothing used up) ----
kz_pay:
    JSR kz_near
    BCC kzp_r
    LDA HOLD
    BEQ kzp_kiss
    JSR kz_dval
    JSR kz_paid
    BCS kzp_love
    LDA #0                      ; (too poor: let go; the parlour's message over his)
    STA HOLD
    LDX #M_NEEDD
    JSR msg_show
    CLC
    RTS
kzp_love:
    JSR kz_love
    LDA #80
    STA MSGT
    CLC
    RTS
kzp_kiss:
    JSR kz_kval
    JSR kz_paid
    BCS kzp_k
    LDX #M_NEEDK
    JSR msg_show
    CLC
    RTS
kzp_k:
    LDX KZD                     ; her KISS (sDamselKissL; image_index as it was)
    LDA #KZ_KISS
    STA ESTAT,X
    LDA #KZ_DSKISS
    STA EAL1,X
    INC PLIFE
    LDX #M_SWEET
    JSR msg_show
kzp_r:
    CLC
    RTS

; ---- scrStealItem for her (held): no longer for sale, "YOU MUST BE IN LOVE!",
; sndPickup. Carry clear ----
kz_love:
    LDX HOLD
    LDA ECFL-1,X
    AND #$FF-KZF_SALE
    STA ECFL-1,X
    LDX #M_LOVE
    JSR msg_show
    LDA #SN_PICKUP
    JSR sfx_req
    CLC
    RTS

; ---- (entry 90) her kiss's look (slot X, kept): floor(image_index), facing right 10 on ----
kz_look:
    LDA EANL,X
    LDY #0
kzl_t:
    CMP #10
    BCC kzl_m
    SBC #10
    INY
    BNE kzl_t
kzl_m:
    TYA
    LDY EFACE,X
    BEQ kzl_h
    CLC
    ADC #10
kzl_h:
    TAY
    LDA KZGLO,Y
    STA EN0GLO,X
    LDA KZPW,Y
    STA EN0PW,X
    LDA KZPG,Y
    STA EN0PG,X
    RTS

; ---- (entry 93, her step's start: slot EK) KISS at image_index 7: a heart at (x - 8 or,
; facing right, x + 8, y - 8) and sndKiss; for sale with hp 0 or less: the shopkeeper's
; anger (oDamsel line 104: "HEY, ONLY I CAN DO THAT!") ----
kz_step:
    LDX EK
    LDA ESTAT,X
    CMP #KZ_KISS
    BNE kzs_s
    LDA EANL,X
    CMP #70
    BNE kzs_s
    LDA #0
    LDY EFACE,X
    BEQ kzs_x
    LDA #16
kzs_x:
    CLC
    ADC EXL,X
    STA DZSXL
    LDA EXH,X
    ADC #0
    STA DZSXH
    LDA EYL,X
    STA DZSYL
    LDA EYH,X
    STA DZSYH
    LDA #DZ_HEART
    STA DZSK
    LDA #1
    STA DZSN
    JSR dz_spawn
    LDA #SN_KISS
    JSR sfx_req
kzs_s:
    LDX EK
    LDA ECFL,X
    AND #KZF_SALE
    BEQ kzs_r
    LDA EHP,X
    BMI kzs_a
    BNE kzs_r
kzs_a:
    LDX #4
    JSR sk_anger
kzs_r:
    LDX EK
    RTS

; ---- (bank 3's FOLLOW, entry 78) sqrt(dist^2) in 8.8 (dist^2 in SKDL/SKDH, under 1024): SKT1.SKT0 = isqrt(dist^2
; * 65536), bit by bit (16 rounds) ----
sk_sqrt:
    LDA #0
    STA SQN0
    STA SQN1
    STA SQR0
    STA SQR1
    STA SQR2
    STA SKT0
    STA SKT1
    LDA SKDL
    STA SQN2
    LDA SKDH
    STA SQN3
    LDY #16
sqt_l:
    LDX #2                      ; R = R * 4 + N's top two bits; N * 4
sqt_s:
    ASL SQN0
    ROL SQN1
    ROL SQN2
    ROL SQN3
    ROL SQR0
    ROL SQR1
    ROL SQR2
    DEX
    BNE sqt_s
    ASL SKT0                    ; Q * 2; T = Q * 2 + 1 (in SKT2, SKT3, SQT2)
    ROL SKT1
    LDA SKT0
    ASL A
    STA SKT2
    LDA SKT1
    ROL A
    STA SKT3
    LDA #0
    ROL A
    STA SQT2
    LDA SKT2
    ORA #1
    STA SKT2
    LDA SQR0                    ; R >= T: R - T, Q + 1
    CMP SKT2
    LDA SQR1
    SBC SKT3
    LDA SQR2
    SBC SQT2
    BCC sqt_n
    LDA SQR0
    SBC SKT2
    STA SQR0
    LDA SQR1
    SBC SKT3
    STA SQR1
    LDA SQR2
    SBC SQT2
    STA SQR2
    INC SKT0
sqt_n:
    DEY
    BNE sqt_l
    RTS

SKT0       = $4F0C            ; (src/shopkeeper.asm's temporaries)
SKT1       = $4F0D
SKT2       = $4F0E
SKDL       = $4F10
SKDH       = $4F11
SQN0       = $4F14
SQN1       = $4F15
SQN2       = $4F16
SQN3       = $4F17
SQR0       = $4F18
SQR1       = $4F19
SQR2       = $4F1A
SQT2       = $4F1B

; ==========================================================================
; scrInitLevel: a murderer or a thief: a shopkeeper at the exit (x, y of its cell),
; status PATROL, made after the level's enemies (his stream lfsr_seed(his slot): (slot +
; 1) * $9E37); sk_init (bank 3, en_einit's pass) makes the rest of him; his room is no
; shop ($FF, after it). The exit: the logic map's bit 8.
; ==========================================================================
sk_exitman:
    LDY #0                      ; the exit's cell
skx_r:
    LDA LMROWLO,Y
    STA PTR3
    LDA LMROWHI,Y
    STA PTR3+1
    STY MT3
    LDY #0
skx_c:
    LDA (PTR3),Y
    AND #8
    BNE skx_f
    INY
    CPY #LW
    BCC skx_c
    LDY MT3
    INY
    CPY #LH
    BCC skx_r
    RTS
skx_f:
    STY MT2                     ; column MT2, row MT3
    JSR en_new
    BCS skx_n
    LDA #ET_SHOP
    STA ETYP,X
    LDA #4                      ; PATROL
    STA ESTAT,X
    LDA #1
    STA EACT,X
    LDA MT2                     ; x = column * 16, y = row * 16
    STA EXL,X
    LDA #0
    STA EXH,X
    LDY #4
skx_x:
    ASL EXL,X
    ROL EXH,X
    DEY
    BNE skx_x
    LDA MT3
    STA EYL,X
    LDA #0
    STA EYH,X
    LDY #4
skx_y:
    ASL EYL,X
    ROL EYH,X
    DEY
    BNE skx_y
    LDA #0                      ; his stream: (slot + 1) * $9E37
    STA ERNL,X
    STA ERNH,X
    INX
    STX MT2
    DEX
skx_m:
    LDA ERNL,X
    CLC
    ADC #$37
    STA ERNL,X
    LDA ERNH,X
    ADC #$9E
    STA ERNH,X
    DEC MT2
    BNE skx_m
    LDA #$FF                    ; (ESTRT: a new run for en_grav)
    STA ESTRT,X
skx_n:
    RTS

; ==========================================================================
; Messages (step 4): global.message, global.message2 in the HUD row (the fixed bank's
; DLIs and DLL). A message's stream (stbuild.MESSAGES) to the two lines' glyph codes
; (MSGB1, MSGB2), centred as the original's (x = 160 - 4 n in 320 pixels: 80 - 2 n in
; the list's), each line one or two headers (20 a header) in MSGL1 / MSGL2. PTR, PTR2,
; PTR3 are kept (a blast's pass may be the caller).
; ==========================================================================
SKWHY      = $7F86            ; (the anger's why: the bullet box's bytes, free here)
MSGD       = $7F87            ; (msg_show: a digit put yet)
GSNAKE     = $7E67            ; (the generator's: snakePit; darkLevel bit 0)
GDARK      = $7EC0
GK_SIGN    = 15               ; (the grid's kind for oSign; its sprite in bits 5-7)
msg_anger:                      ; (entry 84: X why) his crimes for a murderer
    LDA SKCRIME
    BPL msg_anger2
    LDX #3
msg_anger2:
    CPX #4                      ; (4: HEY, ONLY I CAN DO THAT!)
    BNE mag_t
    LDX #M_ONLYI
    BNE msg_show
mag_t:
    TXA
    CLC
    ADC #M_THIEF
    TAX
msg_show:
    LDA PTR                     ; (kept)
    PHA
    LDA PTR+1
    PHA
    LDA PTR2
    PHA
    LDA PTR2+1
    PHA
    LDA PTR3
    PHA
    LDA PTR3+1
    PHA
    CPX #M_WELCOME              ; the kissing parlour's welcome (its price, the pay key)
    BNE msh_b
    JSR msh_sign
    LDX #M_WELCOME
    CPY #6
    BNE msh_x
    LDX #M_KISSWEL
    BNE msh_x
msh_b:
    CPX #M_BUY                  ; the damsel's price when she's held
    BNE msh_x
    LDY HOLD
    BEQ msh_x
    LDA ETYP-1,Y
    CMP #ET_DAMSEL
    BNE msh_x
    LDX #M_DMBUY
msh_x:
    LDA MSGMT,X
    STA MSGT
    LDA MSGML,X
    STA PTR2
    LDA MSGMH,X
    STA PTR2+1
    LDA #<MSGB1
    STA PTR3
    LDA #>MSGB1
    STA PTR3+1
    LDA #0
    STA MSGC
msh_l:
    JSR msh_get
    CMP #$FF
    BEQ msh_e
    CMP #$FE
    BEQ msh_2
    CMP #$F0
    BCS msh_sp
    JSR msh_put
    JMP msh_l
msh_2:
    JSR msh_line                ; line 1 done: its list; line 2 next
    LDA #<MSGB2
    STA PTR3
    LDA #>MSGB2
    STA PTR3+1
    LDA #0
    STA MSGC
    JMP msh_l
msh_e:
    JSR msh_line
    PLA
    STA PTR3+1
    PLA
    STA PTR3
    PLA
    STA PTR2+1
    PLA
    STA PTR2
    PLA
    STA PTR+1
    PLA
    STA PTR
    RTS
msh_sp:                         ; a part: the name, the shop, the goods, the cost, a
    CMP #$F4                    ;   kiss's price, the damsel's
    BCC msh_s0
    BNE msh_f5
    JSR kz_kval
    JMP msh_skc
msh_f5:
    JSR kz_dval
    JMP msh_skc
msh_s0:
    CMP #$F3
    BEQ msh_cost
    TAX
    LDA PTR2                    ; (the stream kept)
    PHA
    LDA PTR2+1
    PHA
    CPX #$F0
    BNE msh_s1
    LDY SKWEL                   ; his name (SKWEL: 1-32)
    DEY
    LDA MSGNL,Y
    LDX MSGNH,Y
    JMP msh_sub
msh_s1:
    CPX #$F1
    BNE msh_s2
    JSR msh_sign                ; the shop's type (its sign)
    LDA MSGSL,Y
    LDX MSGSH,Y
    JMP msh_sub
msh_s2:
    JSR sk_gnum                 ; the goods held: its text by the level (past 2: the other)
    TYA
    ASL A
    TAY
    LDA GLV
    CMP #3
    BCC msh_g2
    INY
msh_g2:
    LDA MSGGL,Y
    LDX MSGGH,Y
msh_sub:
    STA PTR2
    STX PTR2+1
msh_sl:
    JSR msh_get
    CMP #$FF
    BEQ msh_se
    JSR msh_put
    JMP msh_sl
msh_se:
    PLA
    STA PTR2+1
    PLA
    STA PTR2
    JMP msh_l
msh_cost:                       ; the held goods' cost, its digits (no leading zeros)
    JSR sk_gnum
    STY SKT3
    JSR sk_cost
msh_skc:
    LDA #0
    STA MSGD
    LDA SKC2
    JSR msh_bcd
    LDA SKC1
    JSR msh_bcd
    LDA SKC0
    JSR msh_bcd
    JMP msh_l
msh_bcd:
    PHA
    LSR A
    LSR A
    LSR A
    LSR A
    JSR msh_dig
    PLA
    AND #15
msh_dig:
    BNE msh_d1
    LDX MSGD
    BEQ msh_dr
msh_d1:
    INC MSGD
    CLC
    ADC #16                     ; ("0" is 48: code 16)
    JMP msh_put
msh_dr:
    RTS
msh_get:
    LDY #0
    LDA (PTR2),Y
    INC PTR2
    BNE msh_gr
    INC PTR2+1
msh_gr:
    RTS
msh_put:
    LDY MSGC
    CPY #40
    BCS msh_pr
    STA (PTR3),Y
    INC MSGC
msh_pr:
    RTS
msh_line:                       ; the line just made (PTR3, MSGC chars): its list (line 1:
    LDA PTR3                    ;   MSGL1, palette 6; line 2: MSGL2, palette 7)
    CMP #<MSGB1
    BNE msl_2
    LDA #<MSGL1
    STA PTR
    LDA #>MSGL1
    STA PTR+1
    LDA #$C0
    BNE msl_go
msl_2:
    LDA #<MSGL2
    STA PTR
    LDA #>MSGL2
    STA PTR+1
    LDA #$E0
msl_go:
    STA MT3                     ; (the palette's bits)
    LDA MSGC                    ; x = 80 - 2 n
    ASL A
    STA MT2
    LDA #80
    SEC
    SBC MT2
    STA MT2
    LDY #0
    LDA MSGC
    BEQ msl_end
    CMP #21
    BCC msl_one
    LDA #20                     ; two headers: 20, then the rest at x + 80
    JSR msl_hdr
    LDA PTR3
    CLC
    ADC #20
    STA PTR3
    LDA MT2
    CLC
    ADC #80
    STA MT2
    LDA MSGC
    SEC
    SBC #20
msl_one:
    JSR msl_hdr
msl_end:
    LDA #0                      ; the list's end
    STA (PTR),Y
    INY
    STA (PTR),Y
    RTS
msl_hdr:                        ; a header of A chars at PTR3, x MT2 (Y: its place)
    STA MT1
    LDA PTR3
    STA (PTR),Y
    INY
    LDA #$60                    ; (indirect; 320A's write mode 0)
    STA (PTR),Y
    INY
    LDA PTR3+1
    STA (PTR),Y
    INY
    LDA #32
    SEC
    SBC MT1
    AND #31
    ORA MT3
    STA (PTR),Y
    INY
    LDA MT2
    STA (PTR),Y
    INY
    RTS

; ---- the shop's type (Y): its sign's sprite in the generator's grid (GK_SIGN, bits 5-7:
; levelbuild.SIGN_SPR's order); PTR used (msg_show keeps it) ----
msh_sign:
    LDY #0
mss_r:
    LDA MGRL,Y
    STA PTR
    LDA MGRH,Y
    STA PTR+1
    STY MT3
    LDY #0
mss_c:
    LDA (PTR),Y
    AND #31
    CMP #GK_SIGN
    BEQ mss_f
    INY
    CPY #LW
    BCC mss_c
    LDY MT3
    INY
    CPY #LH
    BCC mss_r
    LDY #0
    RTS
mss_f:
    LDA (PTR),Y
    LSR A
    LSR A
    LSR A
    LSR A
    LSR A
    TAY
    RTS

; ---- the feelings (oPlayer1's alarms 0 and 1, set by scrInitLevel: 10 steps on with a
; feature): dark: "I CAN'T SEE A THING!" (and alarm 1 in 210: the snake pit's then);
; else the snake pit's ----
lv_feel:
    LDA FEELT
    BEQ lvf1
    DEC FEELT
    BNE lvf1
    LDA GDARK
    AND #1
    BEQ lvf_s
    LDX #M_DARK
    JSR msg_show
    LDA #210
    STA FEELT1
    RTS
lvf1:
    LDA FEELT1
    BEQ lvf_r
    DEC FEELT1
    BNE lvf_r
lvf_s:
    LDA GSNAKE
    BEQ lvf_r
    LDX #M_SNAKES
    JMP msg_show
lvf_r:
    RTS
