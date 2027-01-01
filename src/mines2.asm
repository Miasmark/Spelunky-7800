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
    JMP en_dist90               ; 66: distance_to_object(oCharacter) < 90: carry (bank 1's spiders)
    JMP en_init                 ; 69: the enemies' slots at a level's start (the fixed bank's level_new)
    JMP ex_solids               ; 72: an explosion's solids (bank 1's ex_one)
    JMP en_einit                ; 75: the level's start: the area's enemies' own state
    JMP pl_burnf                ; 78: burning's flame (AREA_PBURN)
    JMP bomb_blow               ; 81: a bomb goes (bank 1's bomb_alarms)
    JMP ex_player               ; 84: the player in an explosion (AREA_BLAST)
    JMP bl_col                  ; 87: the boulder's collision with solids (the main loop;
                                ;   its other parts: bank 0, src/boulder.asm)
    JMP mt_dig                  ; 90: the mattock digs (bank 0's mt_end)
    JMP fd_scale                ; 93: the music's fade (bank 2's fd_tick: FD_SCALE)
    JMP dz_got                  ; 96: what sk_got gives: its sign (DZ_GOT)
    JMP dz_get                  ; 99: a sign or the coin at slot X (DZ_GET)
    JMP exal_f                  ; 102: the altar's half at (EXQ, EXR) destroyed (bank 5's
                                ;   ka_step)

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
    JSR s4_hp0                ; slot EK's life 0
gh_hp:
    LDX EK
    LDA EHP,X
    BEQ gh_die
    BPL gh_live
gh_die:
    JMP s4_gsdie              ; (counted: countsAsKill) gone, its blood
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
    JSR s4_vx0                ; slot X's xVel 0 (A 0)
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
    JSR en_store                ; (the slot too: gs_pmid, gs_dist and her web ball read it)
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
    JSR s4_hp0                ; slot EK's life 0
gl_hp:
    LDX EK
    LDA EHP,X
    BEQ gl_die
    BPL gl_live
gl_die:
    JMP s4_gsdie              ; its gems, its paste (counted: countsAsKill) gone, its blood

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
    STA ESPR,X                  ;   ball, squirtTimer = rand(100,1000)
    LDA EANL,X
    CMP #50
    BCS m2fb_002
    JMP gl_top
m2fb_002:
    LDA ECYL,X
    ORA ECYH,X
    BNE gl_top
    LDA #147                    ;   (bank 0's wf_spit)
    JSR b0_call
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
    JSR s4_exl                ; A = slot EK's x (low), C clear
    ADC #16
    JSR s4_mtx                ; MT = A and slot X's x's high byte
    LDA #0
    STA GSPL
    LDA PXL
    JSR s4_mtm                ; MT0 = A - MT0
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
    JSR s4_exl                ; in 1 .. 271: carry set
    ADC #32
    JSR s4_mtx                ; MT = A and slot X's x's high byte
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
    BNE giv_y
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
    JSR s4_mty                ; MT = A and slot X's y's high byte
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
    JSR s4_mtx                ; MT = A and slot X's x's high byte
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
    JSR s4_mtx                ; MT = A and slot X's x's high byte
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
    JSR s4_mty                ; MT = A and slot X's y's high byte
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
    JSR s4_mty                ; MT = A and slot X's y's high byte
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
    JSR s4_mty                ; MT = A and slot X's y's high byte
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
    JSR st_spk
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
    LDY #SX_EGS                 ; life - 2, if any left
    LDA #2
    JMP pl_off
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
    JSR s4_scr                ; slot EK's x / 2 to SX, A its y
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
    JSR s4_scr                ; slot EK's x / 2 to SX, A its y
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
    JSR s4_cnt                ; slot EK's count 10 .. 30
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
    JSR s4_scv                ; SCV = A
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
    BEQ scm_y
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
    JSR s4_mtm                ; MT0 = A - MT0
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
    JSR s4_scv                ; SCV = A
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
    JSR s4_scq                ; SCQ x 2 and the carry
    DEY
    BNE scf_dl
    LDY #4                      ; isqrt(Q), Q < 2^36: its top bits to bit 39 first
scf_al:
    ASL SCQ0
    JSR s4_scq                ; SCQ x 2 and the carry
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
    JSR s4_scq                ; SCQ x 2 and the carry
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
    LDA #KC_SCARABS             ; (global.scarabs + 1)
    JSR kc_inc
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
    BNE anl_t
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
    BNE anl_t
anl_snk:
    LDA EANH,X
    AND #3
    LDY EFACE,X
    BEQ anl_t
    ORA #4
anl_t:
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
    LDA #99
    JSR dm_call                  ;   look at the whole level (the parlour's frames to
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
    LDA #102
    JSR dm_call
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
    JSR s4_gsol               ; PTR2 = the solids, A their count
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
    JSR s4_exl                ; A = slot EK's x (low), C clear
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
    JSR s4_goff               ; PTR2 = the things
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
    LDA DKSD                    ; (a dark level's parts one by one: dp_go)
    BEQ rdf_go
    JMP rdr_seg
rdf_go:
    LDA SXL                     ; as spr_emit, once for the rope: in the view across?
    SEC
    SBC CX
    STA HPOS
    LDA SXH
    SBC #0
    BEQ rdf_x0
    CMP #$FF
    BNE rdf_out
    LDA HPOS
    CMP #$E0
    BCS rdf_y
rdf_out:
    JMP rdr_next
rdf_x0:
    LDA HPOS
    CMP #160
    BCS rdf_out
rdf_y:                          ; its first part's D = SY - the view's top + 16 (T0 its low
    LDA SYL                     ;   byte), the zone D >> 4 (signed)
    SEC
    SBC CYTL
    STA T0
    LDA SYH
    SBC CYTH
    STA TMP
    LDA T0
    CLC
    ADC #16
    STA T0
    LDA TMP
    ADC #0
    ASL A
    ASL A
    ASL A
    ASL A
    STA TMP
    LDA T0
    LSR A
    LSR A
    LSR A
    LSR A
    ORA TMP
    STA RDZ
    LDX RDI
    LDA RPN,X
    STA RDN
    LDY #2
    JSR rdr_set
rdf_l:                          ; a part of two segments (the last of one) a zone down
    LDA RDN
    BEQ rdf_out
    CMP #1
    BNE rdf_2
    LDY #1
    JSR rdr_set
    INC RDN
rdf_2:
    LDA RDZ
    BMI rdf_n                   ; above
    CMP ZLIM
    BCS rdf_out                 ; below: so are the others
    JSR sp_in
rdf_n:
    INC RDZ
    DEC RDN
    DEC RDN
    JMP rdf_l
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
rdr_set:                        ; part Y's art (0 top, 1 a segment, 2 two)
    LDA RPGLO,Y
    STA SGLO
    LDA RPPW,Y
    STA SPW
    LDA RPPG,Y
    STA SPG
    RTS
rdr_emit:                       ; part Y at SX, SY
    JSR rdr_set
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
    JSR s4_hp0                ; inside a solid: hp 0
bat_hp:
    LDX EK                      ; hp < 1: dead (a stomp too)
    LDA EHP,X
    BMI bat_die
    BNE bat_alive
bat_die:
    LDA #KC_BATS                ; (counted: countsAsKill)
    JSR kc_kill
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
    JSR s4_myc                ; MT = A and EYC's high byte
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
    JSR s4_vx0                ; slot X's xVel 0 (A 0)
    STA EVYH,X
    LDA #1
    STA EVYL,X
    RTS
bat_n90:
    LDX EK                      ; 90: up 1
    JSR s4_vx0                ; slot X's xVel 0 (A 0)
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
    JSR s4_myc                ; MT = A and EYC's high byte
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
    ASL BV0                   ; REM = REM << 2 | V's top pair
    ROL BV1
    ROL BV2
    ROL BRML
    ROL BRMH
    ASL BV0                   ; BV, BRM x 2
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
; The particles (oBlood, oFlame, oBone, oSmokePuff, oBurn, oRubble): cosmetic, a pool of 8 outside the
; slots (src/enemies.asm's DZ*). Nothing reads them back and they draw only from their
; own random numbers, so the comparisons can't see them. Simplified from oDetritus:
; - blood, flames: life 60; x, y by xVel, yVel, stopped at a map cell's edge (one point
;   a side, the collision bounds -4 .. 4: x - 5, x + 4, y - 5, y + 4; push blocks are
;   not looked at); then yVel += grav below 6, a ceiling's bounce * 0.8 (0.8125 here),
;   a wall's * -0.5, a floor's -0.5 over 1 (else 0) and life 20 at most; yVel past 6:
;   gone. A flame gone is a smoke puff. No trails (oBloodTrail, oFlameTrail), no view
;   test (the draw leaves out what's off screen), no lava or water.
; - a bone: as they fly; its first floor turns it into a smoke puff, from the frame its
;   turning had reached (the original's: sprite_index changed, image_index not).
; - rubble: falls, 0.6 a step more each step; gone when its point is in a solid.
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

dz_rand:                        ; A = 8 new bits of the LFSR (X kept; Y 0): eight shifts
    LDA DZR0                    ;   at once, (s >> 8) ^ F(the low byte), by table (R2:
    LSR A                       ;   96 bytes, not 512; 25 cycles more a number)
    LSR A
    TAY
    LDA DZRTH,Y
    EOR DZR0
    PHA
    LDA DZR0
    AND #$1F
    TAY
    LDA DZR1
    EOR DZRTL,Y
    STA DZR0
    PLA
    STA DZR1
    LDY #0
    LDA DZR0
    RTS
DZRTL:                          ; (it repeats every 32)
    .byte $00,$68,$D0,$B8,$A0,$C8,$70,$18,$40,$28,$90,$F8,$E0,$88,$30,$58
    .byte $80,$E8,$50,$38,$20,$48,$F0,$98,$C0,$A8,$10,$78,$60,$08,$B0,$D8
DZRTH:                          ; (the byte itself EOR one of 64, by its high six bits)
    .byte $00,$01,$03,$02,$06,$07,$05,$04,$0D,$0C,$0E,$0F,$0B,$0A,$08,$09
    .byte $1A,$1B,$19,$18,$1C,$1D,$1F,$1E,$17,$16,$14,$15,$11,$10,$12,$13
    .byte $34,$35,$37,$36,$32,$33,$31,$30,$39,$38,$3A,$3B,$3F,$3E,$3C,$3D
    .byte $2E,$2F,$2D,$2C,$28,$29,$2B,$2A,$23,$22,$20,$21,$25,$24,$26,$27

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
    JSR s4_dzx                ; the particle's x = EXC + A
    TYA
    JSR s4_dzy                ; the particle's y = EYC + A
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
    LDA #41                     ; (a sign's 40 and this step's own; the heart's ends at 11)
    STA DZLF,X
    LDA DZSK
    CMP #DZ_SMOKE
    BCS dzs_next                ; smoke, burning's flames, the heart: nothing more
    LDA #60                     ; blood, flames, bones: life 60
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

; ---- a pick-up's sign (oItemsGet: its y - 0.1, then ceil: it stays where it is): its two
; colours in turn, image_speed 0.8 (13/16), 40 steps; the idol's coin (oBigCollect) moves as
; the heart does ----
dzr_gt:
    CMP #DZ_COIN
    BNE dzg_0
    JMP dz_heart
dzg_0:
    CMP #DZ_GITEM
    BCC dz_rub
    DEC DZLF,X                  ; (alarm[0] 40, and the step it's made in)
    BEQ dz_kill
    LDA DZAN,X
    CLC
    ADC #13
    AND #31
    STA DZAN,X
    RTS

; ---- rubble (oRubblePiece): x + xVel, y + yVel, yVel + 0.6; gone in a solid ----
dz_rub:
    JSR dz_mvx
    JSR dz_mvy
    LDA DZVYL,X
    CLC
    ADC #154
    STA DZVYL,X
    BCC dzu_1
    INC DZVYH,X
dzu_1:
    LDA #0
    TAY
    JSR dz_pt
    BNE dz_kill
    LDY BLS                     ; the boulder (a solid: its slot .. + 31) takes it too
    BEQ dzu_r
    DEY
    LDA DZTXL
    SEC
    SBC EXL,Y
    STA DZT0
    LDA DZTXH
    SBC EXH,Y
    BNE dzu_r
    LDA DZTYL
    SEC
    SBC EYL,Y
    STA DZT1
    LDA DZTYH
    SBC EYH,Y
    BNE dzu_r
    LDA DZT0
    ORA DZT1
    CMP #32
    BCC dz_kill
dzu_r:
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
    CMP #DZ_SPARK
    BEQ dz_spark
    BCS dzr_gt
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

; ---- the jetpack's spark (oFlareSpark): y + yVel (1-3); gone in a solid or past its last
; frame ----
dz_spark:
    LDA DZYL,X
    CLC
    ADC DZVYH,X
    STA DZYL,X
    BCC dzk_1
    INC DZYH,X
dzk_1:
    LDA #0
    TAY
    JSR dz_pt
    BNE dzh_k
    LDX DZI
    LDA #6
    BNE dzi_an

; ---- the heart (oHeart): y - 1 a step, its two frames in turn (image_speed 1), gone
; when its alarm (30) ends ----
dz_heart:
    DEC DZLF,X
    LDA DZLF,X
    CMP #11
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

; ---- the Kapala's: a drop taken; the ninth is a life, its entry the heart (at x, y - 8) ----
dz_kapala:
    INC BLOODL
    LDA BLOODL
    CMP #9
    BCC dzh_k
    LDA #0
    STA BLOODL
    STA DZAN,X
    INC PLIFE
    LDA #DZ_HEART
    STA DZK,X
    LDA #41
    STA DZLF,X
    LDA PXL
    STA DZXL,X
    LDA PXH
    STA DZXH,X
    LDA PYL
    SEC
    SBC #8
    STA DZYL,X
    LDA PYH
    SBC #0
    STA DZYH,X
    LDA #SN_KISS
    JMP sfx_req

; ---- blood, flames, bones (oDetritus, oBlood, oFlame, oBone) ----
dz_det:
    LDA DZLF,X                  ; life
    BNE dzd_live
    JMP dz_die
dzd_live:
    DEC DZLF,X
    LDA DZK,X                   ; blood's image_index: 0.3 a step (5/16), 3 frames
    CMP #DZ_BLOOD
    BNE dzd_bn
    LDA DZAN,X
    CLC
    ADC #5
    CMP #48
    BCC dzd_an
    SBC #48
dzd_an:
    STA DZAN,X
    LDA EQF2                    ; the Kapala (oPlayer1's collision with oBlood): blood 5
    AND #8                      ;   steps old at him (its box -3 .. 2, -3 .. 1; his -6 .. 5,
    BEQ dzd_mx                  ;   -8 .. 7) is his
    LDA DEAD
    BNE dzd_mx
    LDA DZLF,X
    CMP #56
    BCS dzd_mx
    LDA DZXL,X                  ; x - his, + 8: 0-16
    CLC
    ADC #8
    STA DZT0
    LDA DZXH,X
    ADC #0
    STA DZT1
    LDA DZT0
    SEC
    SBC PXL
    STA DZT0
    LDA DZT1
    SBC PXH
    BNE dzd_mx
    LDA DZT0
    CMP #17
    BCS dzd_mx
    LDA DZYL,X                  ; y - his, + 9: 0-19
    CLC
    ADC #9
    STA DZT0
    LDA DZYH,X
    ADC #0
    STA DZT1
    LDA DZT0
    SEC
    SBC PYL
    STA DZT0
    LDA DZT1
    SBC PYH
    BNE dzd_mx
    LDA DZT0
    CMP #20
    BCS dzd_mx
    JMP dz_kapala
dzd_bn:
    CMP #DZ_BONE                ; a bone's: 0.3 a step (5/16), 8 frames
    BNE dzd_mx
    LDA DZAN,X
    CLC
    ADC #5
    AND #127
    STA DZAN,X
dzd_mx:
    LDA #0                      ; DZU0: what the moves met (1 a wall, 2 the floor, 4 a
    STA DZU0                    ;   ceiling)
    JSR dz_mvx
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
    JSR dz_mvy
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
    BNE dzd_ys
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
    LDA DZK,X                   ; (a bone: a smoke puff)
    CMP #DZ_BONE
    BNE dzd_fl
    LDA #DZ_SMOKE
    STA DZK,X
    RTS
dzd_fl:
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

; ---- the moves (dz_det's, dz_rub's) ----
dz_mvx:                         ; x += xVel (X kept)
    LDY #0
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
    RTS
dz_mvy:                         ; y += yVel
    LDY #0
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

; ---- one made: bank 3's sk_got's for the held thing (by its action SKGA: 1, 3 bombs, 2
; ropes, 4 a weapon: none, else an item); kind Y's at slot X (its middle at x + 8, its foot
; at y - 10: over his head; the original's 24 pixels from x - 4 have their middle there);
; the coin at (x, y - 8). (An idol's y is 12 past its slot's, the others' mostly 6) ----
SKGA       = $4F11            ; (src/shopkeeper.asm's)
dz_got:
    LDX HOLD
    DEX
    LDY #DZ_GROPE
    LDA SKGA
    CMP #2
    BEQ dz_get
    DEY
    BCC dz_get
    CMP #4
    BEQ dzg_r
    BCC dz_get
    DEY
dz_get:
    STY DZSK
    LDA #37                     ; (DZORG 29: x + 8, y - 23 its corner)
    CPY #DZ_COIN
    BCC dzg_o
    LDA #16                     ; (16: x - 8, y - 16)
dzg_o:
    LDY #12
    JSR dz_at
    JMP dz_one1
dzg_r:
    RTS
dz_at:                          ; DZSX, DZSY = slot X's x + A, y + Y
    CLC
    ADC EXL,X
    STA DZSXL
    LDA EXH,X
    ADC #0
    STA DZSXH
    TYA
    CLC
    ADC EYL,X
    STA DZSYL
    LDA EYH,X
    ADC #0
    STA DZSYH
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
    .byte 0,0,3,46,4,12,21,31,54,41,56,60,62,64,66 ; origin (the kinds: src/enemies.asm)
DZNF:
    .byte 0,3,1,8,8,9,10,10,2,5
DZORG:
    .byte 4,4,4,4,4,4,8,8,8,2,4,29,29,29,16

; ==========================================================================
; The music's fade (src/sound.asm has the rule): the player's three dividers scaled in its
; shadow, X the voice's place in it. After the slide a note is worked once and kept (FDC):
; the ghost's scenes are the slowest there are.
; ==========================================================================
MU_AUDF    = $2132            ; (src/music.asm's)
fd_scale:
    LDX #4
fd_l:
    LDA MU_AUDF,X
    LDY MUFD
    CPY #100
    BCC fd_new
    CMP FDC,X                   ; (its last step's m is the end's: 75)
    BEQ fd_kept
fd_new:
    STA FDC,X
    STA PTR2
    INC PTR2                    ; (its period: AUDF + 1)
    TYA                         ; m = n - n / 4 (2 .. 75), bit 7 to end on
    LSR A
    LSR A
    EOR #$FF
    SEC
    ADC MUFD
    ORA #$80
    STA PTR2+1
    LDA #0                      ; (AUDF + 1) * m / 128 ...
    BEQ fd_s
fd_m:
    BCC fd_n
    CLC
    ADC PTR2
fd_n:
    ROR A
fd_s:
    LSR PTR2+1
    BNE fd_m
    LSR A                       ; ... / 256, rounded, on to AUDF
    DEC PTR2
    ADC PTR2
    BCC fd_k
    ROR A                       ; (past 255: an octave up)
fd_k:
    CPX #4                      ; the bass: AUDF + 1 prime to 15
    BNE fd_o
    STA PTR2
    SEC
fd_15:
    SBC #15
    BCS fd_15
    TAY                         ; ($F1 .. $FF: AUDF mod 15)
    LDA PTR2
    ADC FDSNAP-$F1,Y
fd_o:
    STA FDC+1,X
fd_kept:
    LDA FDC+1,X
    STA MU_AUDF,X
    DEX
    DEX
    BPL fd_l
    RTS
FDSNAP:                         ; (AUDF mod 15: what makes AUDF + 1 prime to 15)
    .byte 0,0,$FF,0,$FF,1,0,0,$FF,1,0,$FF,0,0,$FF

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
    BNE lvs_bs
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
    LDA KALTC                   ; the sacrificial altar's step (bank 5)
    BEQ lvs_na
    LDA #27
    JSR b5_call
lvs_na:
    JSR lv_preg                 ; oLevel's player region (x-16 .. 2x by y-16 .. 2y)
    LDA LVF1                    ; the level's first step: every cell (the original's
    BEQ lvs_ft                  ;   things made before oLevel step before its first
                                ;   deactivation); the next sets the region's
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
    LDA LVPC                    ; the view unmoved, the player's region's cells moved: the
    BEQ lvs_a0                  ;   traps, the push blocks and the neighbourhoods again
    JSR lv_traps                ;   (not the push block candidates: the view's)
    JSR lv_bkact
    LDA #$FF
    STA NBCX
    JMP lvs_act
lvs_a0:
    LDA LVPM                    ; only the player moved: the traps' boxes (by pixels) and
    AND LVPF                    ;   the push blocks off the grid, against his region
    BEQ lvs_a1
    JSR lv_traps
    JSR lv_bkoff
lvs_a1:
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
    JSR lv_bkac                 ; (the push blocks again if the cells changed; off the grid:
    JSR lv_bkoff                ;   by pixels, every time the view moves)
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
    LDA ENVG                    ; the push block candidates made again (VBV = ENVG is
    STA VBV                     ;   never ENVG + 1, even at $FF)
lvs_act:
    LDA BLS                     ; a boulder: the traps against its region (it moves)
    BEQ lvs_act0
    JSR lv_traps
lvs_act0:
    JSR lv_pfoot
    JSR fl_act
    LDX #0
    STX EXPF
    BEQ lva_l
lva_skip:
    INX
lva_l:
    CPX NEN
    BCC lva_one
    LDA #0                      ; (the level's first step done)
    STA LVF1
    LDA FLAL                    ; the flare crate moved: active as its slot is; gone: no
    BEQ lva_r                   ;   alarm
    LDA DKCP+1
    BEQ lva_r
    STA PTR2+1
    LDA DKCP
    STA PTR2
    LDY #0
    LDA (PTR2),Y
    BEQ lva_fg
    BPL lva_r
    INY
    LDA (PTR2),Y
    TAX
    LDA EACT,X
    STA FLACT
lva_r:
    RTS
lva_fg:
    STA FLAL
    RTS
lva_one:
    LDA #0
    STA EACT,X
    LDY ETYP,X
    BEQ lva_skip
    CPY #ET_EXPL
    BCC lva_reg                 ; (an enemy, a bomb)
    CPY #ET_TRS
    BCC lva_t17
    CPY #ET_SKULL
    BCC lva_reg                 ; (treasure, a rock)
    CPY #ET_JAR+1               ; a skull, a jar or the damsel on the level's first step:
    BCC lva_s0                  ;   active wherever it is
    CPY #ET_DAMSEL
    BEQ lva_s0
    CPY #ET_FWEB                ; (and ET_OTHER)
    BCS lva_skip
    CPY #ET_BOULDER             ; (oLevel activates the boulder every step)
    BNE lva_reg
    BEQ lva_ex
lva_t17:                        ; an explosion, a thrown rope: always (oLevel activates
    CPY #ET_ARROW               ;   oExplosion and the ropes every step)
    BEQ lva_reg
    STY EXPF                    ; (a rope too: looked for in vain, while it flies)
    BNE lva_ex
lva_s0:
    LDA LVF1
    BEQ lva_reg
lva_ex:
    JMP lva_on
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
    BCS lva_pl
lva_xn:                         ; (left of the view's region: not in the player's either;
    BPL lva_pl                  ;   right of it: maybe)
    CMP #$FF
    BNE lva_sk
lva_xm:
    LDA ET0
    CLC
    ADC ETAR,Y
    BCC lva_sk
    BEQ lva_sk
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
lva_yn:                         ; (above: not in the player's either; below: maybe)
    BPL lva_yo
    CMP #$FF
    BNE lva_sk
lva_ym:
    LDA ET0
    CLC
    ADC ETAB,Y
    BCC lva_sk
    BEQ lva_sk
lva_on:
    LDA #1
    STA EACT,X
lva_sk:
    JMP lva_skip                ; (on: the next slot; lva_on fell into lva_yo before)
lva_yo:
lva_pl:                         ; outside the view's region: the player's (LVPF: past it)
    LDA LVPF
    BEQ lva_pn
    LDA EXL,X                   ; left (x + ETAX) < 2 PX
    CLC
    ADC ETAX,Y
    STA ET0
    LDA EXH,X
    ADC #0
    CMP PX1H
    BCC lva_p1
    BNE lva_pn
    LDA ET0
    CMP PX1L
    BCS lva_pn
lva_p1:
    LDA EXL,X                   ; PX - 16 < right (x + ETAR)
    CLC
    ADC ETAR,Y
    STA ET0
    LDA EXH,X
    ADC #0
    CMP PX0H
    BCC lva_pn
    BNE lva_p2
    LDA PX0L
    CMP ET0
    BCS lva_pn
lva_p2:
    LDA EYL,X                   ; top (y + ETAY) < 2 PY
    CLC
    ADC ETAY,Y
    STA ET0
    LDA EYH,X
    ADC #0
    CMP PY1H
    BCC lva_p3
    BNE lva_pn
    LDA ET0
    CMP PY1L
    BCS lva_pn
lva_p3:
    LDA EYL,X                   ; PY - 16 < bottom (y + ETAB)
    CLC
    ADC ETAB,Y
    STA ET0
    LDA EYH,X
    ADC #0
    CMP PY0H
    BCC lva_pn
    BNE lva_p4
    LDA PY0L
    CMP ET0
    BCS lva_pn
lva_p4:
    JMP lva_on
lva_pn:
    LDA BLS                     ; outside both: the boulder's region (x - 32, y - 32, 64,
    BEQ lva_pn0                 ;   64), if there is one
    JSR lva_bl
    BCS lva_p4
lva_pn0:
    JMP lva_skip

; ---- carry set: slot X's activation box (type Y's ETA) meets the boulder's region: its
; slot's x - 16 .. x + 48 (exclusive), y alike. X, Y kept ----
lva_bl:
    STX MT3
    STY BLQ
    LDA EXL,X                   ; its left, right: MT0/MT1, MT2/ET1
    CLC
    ADC ETAX,Y
    JSR s4_mtx                ; MT = A and slot X's x's high byte
    LDA EXL,X
    CLC
    ADC ETAR,Y
    STA MT2
    LDA EXH,X
    ADC #0
    STA ET1
    LDX BLS
    DEX
    LDA EXL,X                   ; left < its x + 48
    CLC
    ADC #48
    STA BLQ1
    LDA EXH,X
    JSR s4_blm                ; MT against BLQ
    BPL lvb_no
    LDA EXL,X                   ; its x - 16 < right
    SEC
    SBC #16
    STA BLQ1
    LDA EXH,X
    JSR s4_blq                ; BLQ against MT2, ET1
    BMI lvb_y
lvb_no:                         ; (here: the branches before and after reach it)
    LDX MT3
    LDY BLQ
    CLC
    RTS
lvb_y:
    LDX MT3                     ; the same for y
    LDA EYL,X
    CLC
    ADC ETAY,Y
    JSR s4_mty                ; MT = A and slot X's y's high byte
    LDA EYL,X
    CLC
    ADC ETAB,Y
    STA MT2
    LDA EYH,X
    ADC #0
    STA ET1
    LDX BLS
    DEX
    LDA EYL,X
    CLC
    ADC #48
    STA BLQ1
    LDA EYH,X
    JSR s4_blm                ; MT against BLQ
    BPL lvb_no
    LDA EYL,X
    SEC
    SBC #16
    STA BLQ1
    LDA EYH,X
    JSR s4_blq                ; BLQ against MT2, ET1
    BPL lvb_no
    LDX MT3
    LDY BLQ
    SEC
    RTS
BLR0       = $4F0C            ; (temporaries: the giant spider's GSDX .. ; never at once)
BLQ        = $4F0D
BLQ1       = $4F0E
BLQ2       = $4F0F

; ---- the flare crate (W1): active for the next step's alarm phase if its box meets the
; region, as a slot's would (left < VX-96+512, left + 14 > VX-96; the same with 432), or
; oLevel's player region (x-16 .. 2x by y-16 .. 2y: instance_activate_region's width and
; height given as a corner; FINDINGS "G0: the gun, the murder, the flare crate") ----
fl_act:
    LDA FLAL
    BEQ fla_r
    LDY #0
    LDA FLXL                    ; D = left - (VX - 96)
    SEC
    SBC AXBL
    STA FLT0
    LDA FLXH
    SBC AXBH
    BMI fla_xn
    CMP #2                      ; 512 or more: out
    BCS fla_pl
    BCC fla_y
fla_xn:
    CMP #$FF                    ; below 0: in from -13 (D + 14 > 0)
    BNE fla_pl
    LDA FLT0
    CMP #$F3
    BCC fla_pl
fla_y:
    LDA FLYL                    ; E = top - (OVY - 96)
    SEC
    SBC AYBL
    STA FLT0
    LDA FLYH
    SBC AYBH
    BMI fla_yn
    BEQ fla_in
    CMP #1                      ; 256 .. 431: in
    BNE fla_pl
    LDA FLT0
    CMP #$B0
    BCS fla_pl
    BCC fla_in
fla_yn:
    CMP #$FF
    BNE fla_pl
    LDA FLT0
    CMP #$F3
    BCC fla_pl
fla_in:
    INY
fla_o:
    STY FLACT
fla_r:
    RTS
fla_pl:                         ; the player's region: left < 2 PX and PX - 16 < left + 14
    LDA PXL                     ;   (PX < left + 30); the same with PY and top
    ASL A
    STA FLT0
    LDA PXH
    ROL A
    STA FLT1
    LDA FLXL
    CMP FLT0
    LDA FLXH
    SBC FLT1
    BCS fla_o
    LDA FLXL
    ADC #30
    STA FLT0
    LDA FLXH
    ADC #0
    STA FLT1
    LDA PXL
    CMP FLT0
    LDA PXH
    SBC FLT1
    BCS fla_o
    LDA PYL
    ASL A
    STA FLT0
    LDA PYH
    ROL A
    STA FLT1
    LDA FLYL
    CMP FLT0
    LDA FLYH
    SBC FLT1
    BCS fla_o
    LDA FLYL
    ADC #30
    STA FLT0
    LDA FLYH
    ADC #0
    STA FLT1
    LDA PYL
    CMP FLT0
    LDA PYH
    SBC FLT1
    BCS fla_o
    BCC fla_in

; ---- a level's start: the flare crate (one, by the entrance, on a dark level): its
; alarm[0] 1 (oFlareCrate's create event), active (made before oLevel), its box's corner
; (x - 7, y - 6); none: FLAL 0 ----
fl_init:
    LDA #1                      ; (lv_step: the level's first step to come)
    STA LVF1
    LDA #0
    STA FLAL
    STA NBOFF
    STA SGNONE                  ; (bank 3's sk_sgs: still shotguns to look for)
    LDA #1
    STA FLACT
    JSR w4_first
    BEQ fli_r
fli_l:
    LDY #0
    LDA (PTR2),Y
    CMP #GO_FLARECRATE
    BEQ fli_f
    JSR w4_next
    BNE fli_l
fli_r:
    RTS
fli_f:
    LDY #2                      ; x = 16 cx + dx, less 7
    LDA #$F9
    JSR fl_pix
    STA FLXL
    STY FLXH
    LDY #3                      ; y = 16 cy + dy, less 6
    LDA #$FA
    JSR fl_pix
    STA FLYL
    STY FLYH
    LDA #1
    STA FLAL
    RTS
fl_pix:                         ; 16 (PTR2),Y + (PTR2),Y+2 + A (both signed): A low, Y high
    PHA
    LDA (PTR2),Y
    STA FLT0
    LDA #0
    STA FLT1
    LDX #4
flp_s:
    ASL FLT0
    ROL FLT1
    DEX
    BNE flp_s
    INY
    INY
    LDA (PTR2),Y
    JSR flp_add
    PLA
    JSR flp_add
    LDA FLT0
    LDY FLT1
    RTS
flp_add:                        ; FLT += A (signed)
    LDX #0
    ORA #0
    BPL flpa_p
    DEX
flpa_p:
    CLC
    ADC FLT0
    STA FLT0
    TXA
    ADC FLT1
    STA FLT1
    RTS

; ---- oLevel's player region: PX0 = PX - 16, PX1 = 2 PX (and y); LVPF set if it reaches
; past the view's (2 PX > VX - 96 + 512 or 2 PY > OVY - 96 + 432: its left and top are
; inside, the player being on the screen); its cells (a cell meets it: PX0 >> 4 ..
; (PX1 - 1) >> 4) when the player moved or LVPF changed, and not while it lies inside the
; view's region; LVPC set if its right or bottom cells or LVPF changed ----
lv_preg:
    LDA LVPF                    ; (the last step's, for a moment)
    STA LVPC
    LDA PXL
    SEC
    SBC #16
    TAY
    EOR PX0L
    STA ET1                     ; (ET1: the player moved)
    STY PX0L
    LDA PXH
    SBC #0
    TAY
    EOR PX0H
    ORA ET1
    STA ET1
    STY PX0H
    LDA PYL
    SEC
    SBC #16
    TAY
    EOR PY0L
    ORA ET1
    STA ET1
    STY PY0L
    LDA PYH
    SBC #0
    TAY
    EOR PY0H
    ORA ET1
    STA ET1
    STY PY0H
    LDA ET1                     ; (LVPM: 0 or 1)
    BEQ lvp_m0
    LDA #1
lvp_m0:
    STA LVPM
    LDA PXL
    ASL A
    STA PX1L
    LDA PXH
    ROL A
    STA PX1H
    LDA PYL
    ASL A
    STA PY1L
    LDA PYH
    ROL A
    STA PY1H
    LDY #0                      ; LVPF: 2 PX - (VX - 96) > 512, or 2 PY - (OVY - 96) > 432
    LDA PX1L
    SEC
    SBC AXBL
    STA ET0
    LDA PX1H
    SBC AXBH
    CMP #2
    BCC lvp_y
    BNE lvp_on
    LDA ET0
    BNE lvp_on
lvp_y:
    LDA PY1L
    SEC
    SBC AYBL
    STA ET0
    LDA PY1H
    SBC AYBH
    CMP #1
    BCC lvp_f
    BNE lvp_on
    LDA ET0
    CMP #$B1
    BCC lvp_f
lvp_on:
    INY
lvp_f:
    STY LVPF
    TYA                         ; inside the view's region now and before: nothing to do
    ORA LVPC
    BNE lvp_nz
    JMP lvp_0
lvp_nz:
    TYA
    EOR LVPC
    STA LVPC                    ; (LVPC: LVPF changed; then its foot's whole row)
    BEQ lvp_m
    JSR s4_lvpe               ; LVPE's bit 0 set
    BNE lvp_c
lvp_m:
    LDA ET1                     ; the player unmoved: as it was
    BNE lvp_c
    JMP lvp_4
lvp_c:
    LDA PX0L
    LDY PX0H
    JSR lv_cell
    CMP PCLO
    BEQ lvp_c1
    STA PCLO
    INC LVPC
lvp_c1:
    LDY PX1H                    ; (2 PX - 1)
    LDA PX1L
    SEC
    SBC #1
    BCS lvp_1b
    DEY
lvp_1b:
    JSR lv_cell
    CMP PCHI
    BEQ lvp_2
    BCC lvp_1s                  ; (grew: its foot's new columns, from the first old one)
    PHA
    LDA LVPE
    AND #2
    BNE lvp_1k
    LDA PCHI
    STA LPCO
    LDA LVPE
    ORA #2
    STA LVPE
lvp_1k:
    PLA
lvp_1s:
    STA PCHI
    INC LVPC
lvp_2:
    LDA PY0L
    LDY PY0H
    JSR lv_cell
    CMP PRLO
    BEQ lvp_c2
    STA PRLO
    INC LVPC
    JSR s4_lvpe
                              ; (its top row moved: a row's floor may have gone, re-check its
                              ;   foot's whole row: cheap and exact enough)
lvp_c2:
    LDY PY1H
    LDA PY1L
    SEC
    SBC #1
    BCS lvp_3b
    DEY
lvp_3b:
    JSR lv_cell
    CMP PRHI
    BEQ lvp_4
    STA PRHI
    INC LVPC
    JSR s4_lvpe               ; (the foot row moved: its whole row)
    JMP lvp_4
lvp_0:
    STA LVPC
lvp_4:
    LDA LVPC                    ; (its foot: lv_pfoot, at the step's activation)
    ORA LVPP
    STA LVPP
    RTS

; ---- the player's region's foot (row PRHI, columns PCLO .. PCHI) into the loose re-check
; when its cells changed (LVPP), past the view's foot: a jar there may have its floor
; asleep (it falls). After the view's foot (lvs_mv), which goes first as before; not on
; the level's first step (every cell active: the re-check would find the floor); a
; blast's or the view's cells waiting: the next step ----
lv_pfoot:
    LDA LVPP
    BEQ lvp_r
    LDA LVF1                    ; (not on the level's first step: every cell is active)
    BNE lvp_r
    LDX BRX0                    ; (a blast's or the view's cells waiting: the next step)
    INX
    BNE lvp_r
    STX LVPP
    LDA LVPF
    BNE lvpf_1
    LDA LVPE                    ; inside the view's region now: if it just drew back (bit 0),
    LSR A                       ;   row ARHI over PCLO .. PCHI (their floor below may have
    BCC lvpf_d                  ;   gone to sleep)
    LDA ARHI
    BCS lvpf_row
lvpf_1:
    LDA LVPE                    ; the whole row, the new columns, or nothing
    LSR A
    BCS lvpf_w
    LSR A
    BCC lvpf_d
    LDX LPCO
    INX
    STX BRX0
    BCS lvpf_r
lvpf_w:
    LDA PRHI
lvpf_row:
    STA BRY0
    STA BRY1
    LDA PCLO
    STA BRX0
    JMP lvpf_s
lvpf_r:
    LDA PRHI
    STA BRY0
    STA BRY1
lvpf_s:
    LDA PCHI
    STA BRX1
    LDA #1
    STA TRCHK
lvpf_d:
    LDA #0
    STA LVPE
lvp_r:
    RTS

; ---- the push blocks: BKV bit 7 set if the block meets neither region. A block at rest
; is on the grid, and its box (x .. x+16 by y .. y+16) meets a region exactly when its cell
; is in the region's cells (ACLO .. ARHI; PCLO .. PRHI with LVPF); off the grid it is
; moving, so in the view: awake. The level's first step: all awake. lv_bkac: only if the
; view's cells changed since (LAC0 .. LAC3) ----
lv_bkac:
    LDA LVPC                    ; (or the player's region's cells changed)
    BNE lvbc_1
    LDA ACLO
    CMP LAC0
    BNE lvbc_1
    LDA ACHI
    CMP LAC1
    BNE lvbc_1
    LDA ARLO
    CMP LAC2
    BNE lvbc_1
    LDA ARHI
    CMP LAC3
    BNE lvbc_1
    RTS
lvbc_1:
    LDA ACLO
    STA LAC0
    LDA ACHI
    STA LAC1
    LDA ARLO
    STA LAC2
    LDA ARHI
    STA LAC3
lv_bkact:
    INC RGV                     ; (the activity changed: resting jars and skulls step again)
    LDA #0                      ; (NBOFF: the blocks off the grid, counted now)
    STA NBOFF
    LDA ENVG
    STA LENVG
    LDX NBK
lvb_l:
    DEX
    BPL lvb_1
    RTS
lvb_1:
    LDA BKV,X
    AND #$7F
    STA BKV,X
    LDA LVF1
    BNE lvb_l
    JSR s4_bk15               ; off the grid: by pixels (lvb_px)
    BEQ lvb_g
    INC NBOFF
    JSR lvb_px
    JMP lvb_l
lvb_g:
    LDA BKXH,X                  ; its cell: column ET0, row ET1
    STA ET1
    LDA BKXL,X
    JSR s4_et8                ; A:ET1 / 8
    LSR ET1
    ROR A
    STA ET0
    LDA BKYH,X
    STA ET1
    LDA BKYL,X
    JSR s4_et8                ; A:ET1 / 8
    LSR ET1
    ROR A
    STA ET1
    CMP ARLO                    ; the view's cells
    BCC lvb_p
    LDA ARHI
    CMP ET1
    BCC lvb_p
    LDA ET0
    CMP ACLO
    BCC lvb_p
    LDA ACHI
    CMP ET0
    BCS lvb_in
lvb_p:
    LDA LVPF                    ; the player's
    BEQ lvb_off
    LDA ET1
    CMP PRLO
    BCC lvb_off
    LDA PRHI
    CMP ET1
    BCC lvb_off
    LDA ET0
    CMP PCLO
    BCC lvb_off
    LDA PCHI
    CMP ET0
    BCS lvb_in
lvb_off:
    LDA BKV,X
    ORA #$80
    STA BKV,X
    JMP lvb_l
lvb_in:
    JMP lvb_l

; ---- the push blocks off the grid again (by pixels), when the view or the player moved:
; only while there are any (NBOFF, counted again when ENVG changed: a block moved) ----
lv_bkoff:
    LDA LVF1
    BNE lvbo_r
    LDA ENVG
    CMP LENVG
    BEQ lvbo_c
    STA LENVG
    LDA #0
    STA NBOFF
    LDX NBK
lvbo_n:
    DEX
    BMI lvbo_c
    JSR s4_bk15               ; push block X on a cell? (Z)
    BEQ lvbo_n
    INC NBOFF
    JMP lvbo_n
lvbo_c:
    LDA NBOFF
    BEQ lvbo_r
    INC RGV
    LDX NBK
lvbo_l:
    DEX
    BMI lvbo_r
    JSR s4_bk15               ; push block X on a cell? (Z)
    BEQ lvbo_l
    JSR lvb_px
    JMP lvbo_l
lvbo_r:
    RTS

; ---- block X's BKV bit 7 by pixels: its box (x .. x+16 by y .. y+16) against the view's
; region (VX-96 .. +512 by OVY-96 .. +432) and the player's (PX0 .. PX1 by PY0 .. PY1) ----
lvb_px:
    LDA BKV,X
    AND #$7F
    STA BKV,X
    LDA BKXL,X                  ; the view's: D = x - (VX - 96) in -15 .. 511
    SEC
    SBC AXBL
    STA ET0
    LDA BKXH,X
    SBC AXBH
    BMI lvx_xn
    CMP #2
    BCS lvx_p
    BCC lvx_y
lvx_xn:
    CMP #$FF
    BNE lvx_p
    LDA ET0
    CMP #$F1
    BCC lvx_p
lvx_y:
    LDA BKYL,X                  ; E = y - (OVY - 96) in -15 .. 431
    SEC
    SBC AYBL
    STA ET0
    LDA BKYH,X
    SBC AYBH
    BMI lvx_yn
    BEQ lvx_in
    CMP #1
    BNE lvx_p
    LDA ET0
    CMP #$B0
    BCC lvx_in
    BCS lvx_p
lvx_yn:
    CMP #$FF
    BNE lvx_p
    LDA ET0
    CMP #$F1
    BCS lvx_in
lvx_p:
    LDA LVPF                    ; the player's: x < PX1, PX0 < x + 16, y < PY1, PY0 < y + 16
    BEQ lvx_off
    LDA BKXL,X
    CMP PX1L
    LDA BKXH,X
    SBC PX1H
    BCS lvx_off
    LDA BKXL,X
    ADC #16
    STA ET0
    LDA BKXH,X
    ADC #0
    STA ET1
    LDA PX0L
    CMP ET0
    LDA PX0H
    SBC ET1
    BCS lvx_off
    LDA BKYL,X
    CMP PY1L
    LDA BKYH,X
    SBC PY1H
    BCS lvx_off
    LDA BKYL,X
    ADC #16
    STA ET0
    LDA BKYH,X
    ADC #0
    STA ET1
    LDA PY0L
    CMP ET0
    LDA PY0H
    SBC ET1
    BCC lvx_in
lvx_off:
    LDA BKV,X
    ORA #$80
    STA BKV,X
lvx_in:
    RTS

lv_all:                         ; every cell active (a level's start, its first step)
    INC RGV
    LDA #$FE                    ; (lv_bkac: the next step's cells read changed)
    STA LAC0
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
    JSR nbe_c
    JSR nbe_c
    JSR nbe_c
    INC NBT0
    CPX #9
    BCC nbe_r
    RTS
nbe_c:                          ; the cell (Y, NBT0): in the view's region's cells or the
    LDA NBT0                    ;   player's (LVPF), else empty
    CMP ARLO
    BCC nbe_p
    LDA ARHI
    CMP NBT0
    BCC nbe_p
    CPY ACLO
    BCC nbe_p
    TYA
    CMP ACHI
    BEQ nbe_cn
    BCC nbe_cn
nbe_p:
    LDA LVPF
    BEQ nbe_cz
    LDA NBT0
    CMP PRLO
    BCC nbe_cz
    LDA PRHI
    CMP NBT0
    BCC nbe_cz
    CPY PCLO
    BCC nbe_cz
    TYA
    CMP PCHI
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
    .byte 0,0,3,0,0,0,1,1,1,2,1,0,0,0,0,0,1,0,0,0,0,0,0,0,1,0,3,3,2,1,2,2,2,1,2,0,2,2,1,2,1,2,0,0,3,3,1,2,1,1,0,1,2,2,0,2,3,2,0,1,0,1,1,2,3
ETAY:
    .byte 0,3,0,0,5,0,0,0,2,1,0,0,0,0,0,0,1,2,0,3,0,0,6,3,1,1,5,6,8,6,4,0,1,5,0,0,2,1,0,3,1,1,1,4,0,1,2,0,0,0,4,2,0,0,1,2,6,1,0,2,0,0,0,2,6
ETAR:
    .byte 0,16,14,16,16,16,31,31,14,14,13,0,0,0,0,0,8,48,8,8,4,8,16,8,8,8,13,15,14,15,14,14,14,15,14,16,6,15,15,14,15,13,16,16,16,12,15,14,15,15,16,13,14,15,16,15,15,14,32,15,8,15,15,14,13
ETAB:
    .byte 0,16,12,10,16,16,16,32,13,16,16,0,0,0,0,0,8,46,8,8,4,8,16,8,8,8,14,16,16,16,12,12,10,16,16,16,6,8,12,16,16,16,16,12,7,7,16,12,12,12,9,13,12,12,12,16,16,16,32,16,8,16,16,8,16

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
    JSR lvt_pc                  ; (the player's region's cells: carry set if in them)
    BCS lvt_b
    JSR lvt_bc                  ; (the boulder's region: carry set if the cell meets it)
    BCS lvt_b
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
    JSR s4_ttyh               ; ET = A and the trigger's y's high byte
    LDA ET0
    SEC
    SBC AYBL
    LDA ET1
    SBC AYBH
    BMI lvt_o
    JSR s4_tty1
                              ; y + 1 - (OVY - 96) < 432 ($1B0) ET = A and the trigger's y's high
                              ;   byte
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
    JSR lvt_pb                  ; (the player's region: carry set if the box meets it)
    BCS lvt_n
    JSR lvt_bb                  ; (the boulder's region: carry set if the box meets it)
    BCS lvt_n
    LDA TTF,X
    ORA #$10
    STA TTF,X
lvt_n:
    JMP lvt_l
lvt_pc:                         ; the trap's cell (TTC, TTR) in PCLO .. PCHI by PRLO .. PRHI
    LDA LVPF
    BEQ lvtp_n
    LDA TTC,X
    CMP PCLO
    BCC lvtp_n
    LDA PCHI
    CMP TTC,X
    BCC lvtp_n
    LDA TTR,X
    CMP PRLO
    BCC lvtp_n
    LDA PRHI
    CMP TTR,X
    BCC lvtp_n
    RTS
lvtp_n:
    CLC
    RTS
lvt_pb:                         ; the box (x0 .. x1 inclusive, rows y+1 .. y+14) meets the
    LDA LVPF                    ;   player's region: x0 < PX1, PX0 <= x1, y+1 < PY1,
    BEQ lvtp_n                  ;   PY0 < y+15
    LDA TTX0L,X
    CMP PX1L
    LDA TTX0H,X
    SBC PX1H
    BCS lvtp_n
    LDA TTX1L,X
    CMP PX0L
    LDA TTX1H,X
    SBC PX0H
    BCC lvtp_n
    JSR s4_tty1               ; ET = A and the trigger's y's high byte
    LDA ET0
    CMP PY1L
    LDA ET1
    SBC PY1H
    BCS lvtp_n
    LDA TTYL,X
    ADC #15
    JSR s4_ttyh               ; ET = A and the trigger's y's high byte
    LDA PY0L
    CMP ET0
    LDA PY0H
    SBC ET1
    BCS lvtp_n
    SEC
    RTS

lvt_bc:                         ; trap X's cell (TTC, TTR: 16 by 16) meets the boulder's
    LDA BLS                     ;   region: carry set. X kept
    BEQ lvbc_n
    LDA TTC,X
    LDY #0
    JSR lvb_cell
    BCC lvbc_r
    LDA TTR,X
    LDY #1
    BNE lvb_cell
lvbc_n:
    CLC
lvbc_r:
    RTS
lvt_bb:                         ; trap X's box (x0 .. x1, rows y+1 .. y+14) meets the
    LDA BLS                     ;   boulder's region: carry set. X kept
    BEQ lvbc_n
    LDA TTX0L,X
    STA ET0
    LDA TTX0H,X
    STA ET1
    LDA TTX1L,X
    STA BLQ1
    LDA TTX1H,X
    STA BLQ2
    LDY #0
    JSR lvb_sp
    BCC lvbc_r
    JSR s4_tty1               ; ET = A and the trigger's y's high byte
    LDA TTYL,X
    CLC
    ADC #14
    STA BLQ1
    LDA TTYH,X
    ADC #0
    STA BLQ2
    LDY #1
    BNE lvb_sp
lvb_cell:                       ; cell A's pixels 16A .. 16A + 15 on axis Y (0 x, 1 y)
    STA ET0
    LDA #0
    STA ET1
    JSR s4_et4                ; ET x 4
    JSR s4_et4                ; ET x 4
    LDA ET0
    ORA #15
    STA BLQ1
    LDA ET1
    STA BLQ2
lvb_sp:                         ; a (ET0/ET1) .. b (BLQ1/BLQ2), inclusive, on axis Y (0 x,
    TXA                         ;   1 y) meets the boulder's slot's s - 16 .. s + 48
    PHA                         ;   (exclusive): a - (s - 16) < 64, b - (s - 16) >= 0;
    LDX BLS                     ;   carry set. X kept
    DEX
    TYA
    BNE lvbs_y
    LDA EXL,X
    SEC
    SBC #16
    STA BLR0
    LDA EXH,X
    JMP lvbs_c
lvbs_y:
    LDA EYL,X
    SEC
    SBC #16
    STA BLR0
    LDA EYH,X
lvbs_c:
    SBC #0
    STA BLQ
    PLA
    TAX
    LDA ET0                     ; a - (s - 16) < 64 (signed)
    SEC
    SBC BLR0
    STA ET0
    LDA ET1
    SBC BLQ
    BMI lvbs_b
    BNE lvbs_n
    LDA ET0
    CMP #64
    BCS lvbs_n
lvbs_b:
    LDA BLQ1                    ; b - (s - 16) >= 0
    SEC
    SBC BLR0
    LDA BLQ2
    SBC BLQ
    BMI lvbs_n
    SEC
    RTS
lvbs_n:
    CLC
    RTS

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
    JSR s4_gsol               ; PTR2 = the solids, A their count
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
    BCS tta_kt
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
    BNE tt_x1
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
    BNE tt_x1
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
    JMP tt_x1u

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
    JSR s4_dzx                ; the particle's x = EXC + A
    LDX EK
    LDY ETYP,X
    LDA ENBH,Y
    JSR en_rand
    JSR s4_dzy                ; the particle's y = EYC + A
    LDA #DZ_BURN
    JSR dz_one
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

; (the shop block's equates: the block moved to bank 3, O9)
SKROOM     = EN0RL            ; (the shopkeeper's shop room: src/shopkeeper.asm)
SKT3       = $4F0F            ; (the goods' number: as src/shopkeeper.asm's)
SKC0       = $4F0C            ; (the cost, BCD: SKT0 .. SKT2's bytes)
SKC1       = $4F0D
SKC2       = $4F0E
SK_ATTACK  = 2
SKF_DEAD   = 2
KZ_SLAVE   = 5
KZ_KISS    = 6
KZ_DSKISS  = 12               ; (her kiss's sprite: bank 3's DS_KISS)
KZF_SALE   = 32
KZD        = $4F10            ; (her slot; the giant spider's GSCB, never at once)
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
SKWHY      = $7F86            ; (the anger's why: the bullet box's bytes, free here)
MSGD       = $7F87            ; (msg_show: a digit put yet)
GSNAKE     = $7E67            ; (the generator's: snakePit; darkLevel bit 0)
GDARK      = $7EC0
GK_SIGN    = 15               ; (the grid's kind for oSign; its sprite in bits 5-7)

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
    LDA #81
    JSR dm_call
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
    LDA #81
    JMP dm_call
lvf_r:
    RTS


; ---- distance_to_object(oCharacter) < 90 (from the fixed bank: the spiders') ----
en_dist90:
    LDX EK
    LDA #9                      ; the enemy's box: top, bottom offsets
    STA ET1
    LDA #0
    STA ET0
    LDA ETYP,X
    CMP #ET_SPIDER
    BNE edd_box
    LDA #15
    STA ET1
    LDA ESPR,X
    BEQ edd_box
    LDA #5
    STA ET0
edd_box:
    JSR pl_bx                   ; BXL/BXR: the player's box (X = PSPR)
edd_x:
    LDA BXL                     ; dx: (ex - pR) if positive, or (pL - (ex + 15))
    JSR x_plus                  ;   MT = px + BXL (pL)
    LDA MT0
    STA QX1L
    LDA MT1
    STA QX1H
    LDA BXR
    JSR x_plus                  ; pR
    LDA EXCL                    ; ex - pR
    JSR s4_mtm                ; MT0 = A - MT0
    LDA EXCH
    SBC MT1
    STA MT1
    BMI edd_x2
    JMP s4_edx                ; (90 or more: returns from en_dist90, carry clear) dx
edd_x2:
    LDA EXCL                    ; pL - (ex + 15)
    CLC
    ADC #15
    STA ET1
    LDA EXCH
    ADC #0
    STA MP0
    LDA QX1L
    SEC
    SBC ET1
    STA MT0
    LDA QX1H
    SBC MP0
    STA MT1
    BMI edd_x0
    JMP s4_edx                ; (90 or more: returns from en_dist90, carry clear)
edd_x0:
    LDA #0
    STA QY1L
edd_y:
    LDX EK                      ; (the enemy's box rows again: ET1 was used)
    LDA #9
    STA ET1
    LDA ETYP,X
    CMP #ET_SPIDER
    BNE edd_y0
    LDA #15
    STA ET1
edd_y0:
    LDX PSPR                    ; dy: (ey + top - pB) or (pT - (ey + bottom))
    LDA PBB,X
    CLC
    ADC PYL
    STA MP0
    LDA PBB,X
    BMI edd_yb
    LDA PYH
    ADC #0
    JMP edd_yc
edd_yb:
    LDA PYH
    ADC #$FF
edd_yc:
    STA MP1                     ; pB
    LDA EYCL
    CLC
    ADC ET0
    JSR s4_myc                ; MT = A and EYC's high byte
    LDA MT0
    SEC
    SBC MP0
    STA MT0
    LDA MT1
    SBC MP1
    STA MT1
    BMI edd_y2
    JSR edd_small               ; (90 or more: returns from en_dist90, carry clear)
    JMP edd_sq
edd_y2:
    LDX PSPR                    ; pT - (ey + bottom)
    LDA PBT,X
    CLC
    ADC PYL
    STA MP0
    LDA PBT,X
    BMI edd_yt
    LDA PYH
    ADC #0
    JMP edd_yd
edd_yt:
    LDA PYH
    ADC #$FF
edd_yd:
    STA MP1
    LDA EYCL
    CLC
    ADC ET1
    JSR s4_myc                ; MT = A and EYC's high byte
    LDA MP0
    JSR s4_mtm                ; MT0 = A - MT0
    LDA MP1
    SBC MT1
    STA MT1
    BMI edd_y0b
    JSR edd_small               ; (90 or more: returns from en_dist90, carry clear)
    JMP edd_sq
edd_y0b:
    LDA #0
edd_sq:
    TAY                         ; dx^2 + dy^2 < 8100
    LDX QY1L
    LDA SQL,X
    CLC
    ADC SQL,Y
    STA MT0
    LDA SQH,X
    ADC SQH,Y
    CMP #>8100
    BCC edd_yes
    BNE edd_no
    LDA MT0
    CMP #<8100
    BCC edd_yes
edd_no:
    CLC
    RTS
edd_yes:
    SEC
    RTS
edd_small:                      ; MT (>= 0): carry set and A = MT if under 90
    LDA MT1
    BNE eds_no
    LDA MT0
    CMP #90
    BCS eds_no
    SEC
    RTS
eds_no:
    PLA                         ; out of en_dist90 too
    PLA
    CLC
    RTS

; ---- the enemies at a level's start (en_init's body, from the fixed bank) ----
en_init:
    LDX LVNEN
    STX NEN
    DEX
    BMI eni_done
eni_l:
    LDA EN0T,X
    STA ETYP,X
    LDA EN0XL,X
    STA EXL,X
    LDA EN0XH,X
    STA EXH,X
    LDA EN0YL,X
    STA EYL,X
    LDA EN0YH,X
    STA EYH,X
    LDA EN0VXL,X
    STA EVXL,X
    LDA EN0VXH,X
    STA EVXH,X
    LDA #0
    STA EN0VXL,X                ; (read: now src/kali.asm's sacCount, KSAC)
    STA EN0T,X                  ; (read: now the "not a kill" byte, G3-9)
    STA EVYL,X
    STA EVYH,X
    STA ESTAT,X
    STA ECNT,X
    STA EANL,X
    STA EANH,X
    STA EACT,X
    STA EAL0,X
    STA EAL1,X
    STA NSPID
    STA ESPR,X
    LDA EN0F,X
    STA EFACE,X
    LDA #$FF                    ; (ebase's cache: no x or y is $FFxx)
    STA ECKXH
    STA ECKYH
    STA NBCX
    STA ESTRT,X                 ; (a new run for en_grav)
    LDA #1
    STA EHP,X
    LDA EN0RL,X
    STA ERNL,X
    LDA EN0RH,X
    STA ERNH,X
    DEX
    BPL eni_l
eni_done:
    RTS

; ==== the explosion's terrain part (from bank 1, O12; ar_new and ex_meet copied) ====
EXA0L      = $4E2B            ; the box: x0, x1, y0, y1 (inclusive)
EXA0H      = $4E2C
EXA1L      = $4E2D
EXA1H      = $4E2E
EYA0L      = $4E2F
EYA0H      = $4E30
EYA1L      = $4E31
EYA1H      = $4E32
EXCX0      = $4E33            ; its cells: columns, rows (inclusive)
EXCX1      = $4E34
EXCY0      = $4E35
EXCY1      = $4E36
EXT        = $4E37            ; a thing's offset in GOFF; the solids left
EXN        = $4E38
EXSL       = $4E39            ; GSOL's pointer
EXSH       = $4E3A
EXCHG      = $4E3B            ; the terrain changed
OB0L       = $4E3C            ; another box (inclusive): x0, x1, y0, y1
OB0H       = $4E3D
OB1L       = $4E3E
OB1H       = $4E3F
OC0L       = $4E40
OC0H       = $4E41
OC1L       = $4E42
OC1H       = $4E43
EXQ        = $4E44            ; a cell's column, row
EXR        = $4E45
EXI        = $4E46            ; the slot looked at
ARI        = $4E99
TK_CHUNK   = 5
TK_NUGGET  = 6
; ---- solids in it (anywhere in the level), in the order made ----
ex_solids:
    ; (anywhere: the original's test is isLevel("rTutorial") or in the view +-16, and
    ;   isLevel takes no argument: true in every level)
exs_go:
    JSR ex_cells                ; its cells
    LDX EK                      ; once a solid could be met: its first step, or one left
    LDA ESTAT,X
    AND #1
    BEQ exs_scan
    JSR ex_destroyable
    BCC exs_blocks
exs_scan:
    LDX EK
    LDA ESTAT,X
    ORA #1
    STA ESTAT,X
    JSR ex_gsol
exs_blocks:
    LDA #95                    ;@PROF
    STA MARK                  ;@PROF
    JMP ex_pblocks
exs_r:
    RTS

ex_cells:                       ; EXCX0..1, EXCY0..1 from the box (0 at least)
    LDA EXA0H
    BMI exc_x0
    LDA EXA0L
    STA MT0
    LDA EXA0H
    JSR ex_div16
    JMP exc_x1
exc_x0:
    LDA #0
exc_x1:
    STA EXCX0
    LDA EXA1L
    STA MT0
    LDA EXA1H
    JSR ex_div16
    STA EXCX1
    LDA EYA0H
    BMI exc_y0
    LDA EYA0L
    STA MT0
    LDA EYA0H
    JSR ex_div16
    JMP exc_y1
exc_y0:
    LDA #0
exc_y1:
    STA EXCY0
    LDA EYA1L
    STA MT0
    LDA EYA1H
    JSR ex_div16
    STA EXCY1
    RTS
ex_div16:                       ; (A:MT0) / 16
    ASL A
    ASL A
    ASL A
    ASL A
    STA MT1
    LDA MT0
    LSR A
    LSR A
    LSR A
    LSR A
    ORA MT1
    RTS

ex_destroyable:                 ; carry set if a cell in range is solid and not invincible
    LDA EXCY0
    STA EXR
exd_r:
    LDA EXR
    CMP #LH
    BCS exd_no
    TAX
    JSR s4_lmr                ; PTR = the map's row X
    LDA MGRL,X
    STA PTR2
    LDA MGRH,X
    CLC
    ADC #$0A
    STA PTR2+1
    LDY EXCX0
exd_c:
    CPY #LW
    BCS exd_nr
    LDA (PTR),Y
    AND #1
    BEQ exd_nc
    LDA (PTR2),Y
    AND #1
    BEQ exd_yes
exd_nc:
    INY
    CPY EXCX1
    BEQ exd_c
    BCC exd_c
exd_nr:
    INC EXR
    LDA EXR
    CMP EXCY1
    BEQ exd_r
    BCC exd_r
exd_no:
    CLC
    RTS
exd_yes:
    SEC
    RTS

exg_r0:
    RTS

ex_gsol:                        ; GSOL in order: each solid in the box (not a push block);
    LDA EXCY0                   ;   only the chunks with a solid in its rows and columns
    CMP #LH
    BCS exg_r0
    LDA EXCX0
    CMP #XGW
    BCS exg_r0
    LDA #0
    STA XMKL
    STA XMKH
    STA XCOL
    STA XCOH
    LDA EXCY1
    CMP #LH
    BCC exg_y1
    LDA #LH-1
exg_y1:
    LSR A
    STA XMT
    LDA EXCY0
    LSR A
    TAX
exg_ry:
    LDA XRML,X
    ORA XMKL
    STA XMKL
    LDA XRMH,X
    ORA XMKH
    STA XMKH
    CPX XMT
    INX
    BCC exg_ry
    LDA EXCX1
    CMP #XGW
    BCC exg_x1
    LDA #XGW-1
exg_x1:
    STA XMT
    LDX EXCX0
exg_rx:
    LDA XCML,X
    ORA XCOL
    STA XCOL
    LDA XCMH,X
    ORA XCOH
    STA XCOH
    CPX XMT
    INX
    BCC exg_rx
    LDA XMKL
    AND XCOL
    STA XMKL
    LDA XMKH
    AND XCOH
    STA XMKH
    LDA XMT                     ; the columns' width (their end, clamped, less EXCX0, + 1)
    SBC EXCX0
    CLC
    ADC #1
    STA XBH
    LDA EXCY1                   ; the rows' height (the same)
    CMP #LH
    BCC exg_h1
    LDA #LH-1
exg_h1:
    SEC
    SBC EXCY0
    CLC
    ADC #1
    STA XNX
    LDA #0
    STA XMC
exg_ch:
    LDA XMKL
    ORA XMKH
    BNE exg_ch1
exg_r:
    RTS
exg_ch1:
    LSR XMKH
    ROR XMKL
    BCC exg_chn
    LDA XMC                     ; its first entry, e = 64 c: count = N - e, at most 64
    LSR A
    LSR A
    STA MT3
    LDA XMC
    ASL A
    ASL A
    ASL A
    ASL A
    ASL A
    ASL A
    STA MT2
    LDA GNSOL
    SEC
    SBC MT2
    TAY
    LDA GNSOLH
    SBC MT3
    BCC exg_r                   ; (past the last)
    BNE exg_64
    CPY #65
    BCC exg_cn
exg_64:
    LDY #64
exg_cn:
    STY XMT                     ; (its entries)
    TYA
    BEQ exg_chn
    ASL MT2                     ; GSOL + 2 e
    ROL MT3
    LDA MT2
    CLC
    ADC #<GSOL
    STA XCOL
    STA PTR2
    LDA MT3
    ADC #>GSOL
    STA XCOH
    STA PTR2+1
    LDY #0
exg_tl:                         ; in the box's columns ($FF, destroyed: no) and rows?
    LDA (PTR2),Y
    SEC
    SBC EXCX0
    CMP XBH
    BCS exg_tn
    INY
    LDA (PTR2),Y
    DEY
    SEC
    SBC EXCY0
    CMP XNX
    BCC exg_th
exg_tn:
    INY
    INY
    DEC XMT
    BNE exg_tl
exg_chn:
    INC XMC
    JMP exg_ch
exg_th:                         ; the old code for this one entry
    STY XBL
    TYA
    CLC
    ADC XCOL
    STA EXSL
    LDA XCOH
    ADC #0
    STA EXSH
    LDA #1
    STA MT2
    LDA #0
    STA MT3
    JSR exg_l
    LDA XCOL
    STA PTR2
    LDA XCOH
    STA PTR2+1
    LDY XBL
    JMP exg_tn

exg_l:
    LDA MT2
    ORA MT3
    BNE exg_one
    RTS
exg_one:
    JSR s4_exs                ; PTR2 = EXS (Y 0)
    LDA (PTR2),Y
    CMP #$FF
    BEQ exg_n
    CMP EXCX0                   ; its cell in the range
    BCC exg_n
    BEQ exg_x
    CMP EXCX1
    BEQ exg_x
    BCS exg_n
exg_x:
    STA EXQ
    INY
    LDA (PTR2),Y
    CMP EXCY0
    BCC exg_n
    BEQ exg_y
    CMP EXCY1
    BEQ exg_y
    BCS exg_n
exg_y:
    STA EXR
    TAX                         ; a push block's entry: theirs is the blocks' list
    JSR s4_mgrl               ; PTR = row X of the solids' grid (A: its high byte)
    JSR s4_cell               ; the grid's cell at column EXQ
    AND #31
    CMP #GK_PUSH
    BEQ exg_n
    LDA BLCOL                   ; (the boulder's collision: its own rule)
    BEQ exg_xs
    JSR bl_one
    JMP exg_n
exg_xs:
    JSR ex_solid
exg_n:
    LDA EXSL
    CLC
    ADC #2
    STA EXSL
    BCC exg_d
    INC EXSH
exg_d:
    LDA MT2
    BNE exg_d1
    DEC MT3
exg_d1:
    DEC MT2
    JMP exg_l

; the solid at (EXQ, EXR), entry at PTR2: the overhangs above and below go; not
; invincible: destroyed
ex_solid:
    LDA #90                    ;@PROF
    STA MARK                  ;@PROF
    LDA MT2                     ; (the loop's count, kept)
    PHA
    LDA MT3
    PHA
    LDA EXR                     ; the cell above: its overhang
    BEQ exs_nab
    SEC
    SBC #1
    JSR ex_ovh
exs_nab:
    LDA EXR                     ; the cell below
    CLC
    ADC #1
    CMP #LH
    BCS exs_nbl
    JSR ex_ovh
exs_nbl:
    JSR s4_mgr2               ; invincible: stays PTR = row X of the solids' grid (A: its high byte)
    JSR s4_cell               ; the grid's cell at column EXQ
    AND #1
    BEQ mfb_007
    JMP exs_done
mfb_007:
    LDA (PTR),Y                 ; a shop's wall: the shopkeeper's anger (oSolid's
    AND #2                      ;   destroy: a vandal)
    BEQ exs_nw
    LDX EXR
    JSR s4_mgrl               ; PTR = row X of the solids' grid (A: its high byte)
    STA PTR+1
    LDA (PTR),Y
    JSR ex_inh                  ; (not oBlock's, a sign's: their own events only)
    BNE exs_nw
    LDA #1
    JSR ex_anger
exs_nw:
    JSR s4_exs                ; destroyed: GSOL's x $FF
    LDA #$FF
    STA (PTR2),Y
    LDX EXR                     ; its kind, then the grid's cell empty
    JSR s4_mgrl               ; PTR = row X of the solids' grid (A: its high byte)
    JSR s4_cell               ; the grid's cell at column EXQ
    STA EXT
    LDA #0
    STA (PTR),Y
    LDA #91                    ;@PROF
    STA MARK                  ;@PROF
    JSR ex_rub                  ; its rubble: 12 numbers (3 pieces, 4 rand(0,8) each)
    LDA #92                    ;@PROF
    STA MARK                  ;@PROF
    LDA EXT                     ; an arrow trap: its arrow, if not fired
    AND #31
    CMP #GK_ARROWL
    BEQ exs_trap
    CMP #GK_ARROWR
    BNE exs_ntrap
exs_trap:
    JSR tt_gone
exs_ntrap:
    LDA EXT                     ; a gold brick: 3 chunks (7 numbers each); a big one a
    AND #31                     ;   nugget too
    CMP #GK_BRICK
    BNE exs_lm
    LDA EXT
    AND #$E0
    CMP #GV_GOLD
    BNE exs_gb
    JSR ex_gold3
    JMP exs_lm
exs_gb:
    CMP #GV_GOLDBIG
    BNE exs_lm
    JSR ex_gold3
    LDA #TK_NUGGET
    JSR ex_gold
exs_lm:
    LDA #93                    ;@PROF
    STA MARK                  ;@PROF
    LDX EXR                     ; the logic map: not solid
    LDA LMROWLO,X
    STA PTR
    LDA LMROWHI,X
    JSR s4_cell               ; the grid's cell at column EXQ
    AND #$FE
    STA (PTR),Y
    LDX EXQ                     ; (the loose checks' rectangle: bank 4)
    LDY EXR
    JSR br_add
    LDA EXQ
    STA CFX
    LDA EXR
    STA CFY
    JSR cell_fix
    LDA #1
    STA EXCHG
    STA TRCHK                   ; (treasure it held, or stood on: loose now?)
    LDA EXT                     ; a sacrificial altar: defiled (G3-6)
    AND #31
    CMP #GK_SACL
    BEQ exs_alt
    CMP #GK_SACR
    BNE exs_nalt
exs_alt:
    JSR ex_altar
exs_nalt:
    LDA EXR                     ; spikes on it go, a lamp under it falls
    BEQ exs_done
    SEC
    SBC #1
    TAX
    LDY EXQ
    JSR ex_spk
    JSR ex_lamp
exs_done:
    LDA #94                    ;@PROF
    STA MARK                  ;@PROF
    PLA
    STA MT3
    PLA
    STA MT2
    RTS

ex_altar:                       ; the altar's half at (EXQ, EXR), kind EXT, destroyed with
    LDA KBUSY                   ;   defile set (not the other half's): the defile (bank
    BEQ exal_go                 ;   0), then the other half destroyed, defile off
    RTS
exal_go:
    INC KBUSY
    LDA EXQ
    PHA
    LDA EXR
    PHA
    LDA EXT
    PHA
    LDA EXSL
    PHA
    LDA EXSH
    PHA
    LDA #57
    JSR b0_call
    LDA #12                     ; "with oSacAltarLeft" meets this half again (alive in its
    JSR ex_burn                 ;   own destroy event, as the twin's runtime has it): its
                                ;   destroy event once more, defile off: rubble's numbers
    LDA EXT                     ; the other half: the next column (from the left half) or
    AND #31                     ;   the one before
    LDX EXQ
    INX
    CMP #GK_SACL
    BEQ exal_c
    DEX
    DEX
exal_c:
    STX EXQ
    JSR exal_f
    PLA
    STA EXSH
    PLA
    STA EXSL
    PLA
    STA EXT
    PLA
    STA EXR
    PLA
    STA EXQ
    DEC KBUSY
exal_r:
    RTS
exal_f:                         ; the altar's half at (EXQ, EXR), if there, destroyed
    JSR s4_gsol               ; its GSOL entry (cx, cy)
    STA BLQ1
    LDA GNSOLH
    STA BLQ2
exal_l:
    LDA BLQ1
    ORA BLQ2
    BEQ exal_x
    LDY #0
    LDA (PTR2),Y
    CMP EXQ
    BNE exal_n
    INY
    LDA (PTR2),Y
    CMP EXR
    BNE exal_n
    LDX EXR                     ; (still an altar there)
    JSR s4_mgrl               ; PTR = row X of the solids' grid (A: its high byte)
    JSR s4_cell               ; the grid's cell at column EXQ
    AND #31
    CMP #GK_SACL
    BEQ exal_d
    CMP #GK_SACR
    BNE exal_x
exal_d:
    LDA PTR2                    ; (ex_solid's: the entry at EXSL/EXSH)
    STA EXSL
    LDA PTR2+1
    STA EXSH
    JMP ex_solid
exal_n:
    LDA PTR2
    CLC
    ADC #2
    STA PTR2
    BCC exal_n2
    INC PTR2+1
exal_n2:
    LDA BLQ1
    BNE exal_n3
    DEC BLQ2
exal_n3:
    DEC BLQ1
    JMP exal_l
exal_x:
    RTS

; a lamp in the cell below (EXQ, EXR + 1) falls (oSolid's destroy): off the level's list,
; its thing gone, an oLampItem (or oLampRedItem) at its x + 8, y + 12
LMQXL      = $4F0C              ; (src/items.asm's IMQXL .. IMQK)
LMQXH      = $4F0D
LMQYL      = $4F0E
LMQYH      = $4F0F
LMQK       = $4F10
ex_lamp:
    LDA EXT
    JSR ex_inh
    BNE elp_r
    LDX DKLN
elp_l:
    DEX
    BMI elp_r
    LDA DKLC,X
    CMP EXQ
    BNE elp_l
    LDA DKLR,X
    CLC                         ; (its row - EXR - 1)
    SBC EXR
    BNE elp_l
    DEC DKLN                    ; the last in its place
    LDY DKLN
    LDA DKLC,Y
    STA DKLC,X
    LDA DKLR,Y
    STA DKLR,X
    JSR s4_goff               ; its thing
    LDX GNOFF
elp_f:
    LDY #0
    LDA (PTR2),Y
    CMP #GO_LAMP
    BEQ elp_c
    CMP #GO_LAMPRED
    BNE elp_n
elp_c:
    LDY #2
    LDA (PTR2),Y
    CMP EXQ
    BNE elp_n
    INY
    LDA (PTR2),Y
    CLC
    SBC EXR
    BEQ elp_go
elp_n:
    LDA PTR2
    CLC
    ADC #6
    STA PTR2
    BCC elp_n1
    INC PTR2+1
elp_n1:
    DEX
    BNE elp_f
elp_r:
    RTS
elp_go:
    LDY #0
    LDA (PTR2),Y                ; (6, 7: IK_LAMP, IK_LAMP + 1)
    CLC
    ADC #IK_LAMP-GO_LAMP
    STA LMQK
    TYA
    STA (PTR2),Y
    LDA EXQ                     ; MT0, MT1 = 8 x column (its still sprite's), then x + 8
    STA MT0
    TYA
    LDX #3
elp_x:
    ASL MT0
    ROL A
    DEX
    BNE elp_x
    STA MT1
    STA LMQXH
    LDA MT0
    ASL A
    ROL LMQXH
    ORA #8
    STA LMQXL
    LDX EXR                     ; MT2, MT3 = 16 x row, then y + 12
    INX
    STX MT2
    TYA
    LDX #4
elp_y:
    ASL MT2
    ROL A
    DEX
    BNE elp_y
    STA MT3
    STA LMQYH
    LDA MT2
    ORA #12
    STA LMQYL
    LDA #24                     ; the still sprite hidden (bank 0's obj_hide)
    JSR b0_call
    LDA #SH_IMMAKE              ; (bank 2; no slot free: only gone)
    JSR th_call
    BCS elp_r2
    LDA BLCOL                   ; (a blast's, after the slots' steps: its own from the next
    CMP #1                      ;   step, and a mattock's; the boulder's, among them: not in
    BEQ elp_r2                  ;   this one)
    LDA #0
    STA ESTAT,X
elp_r2:
    RTS

gs_drops:                       ; the gems, then its paste (cost 0) at the same place
    JSR gs_gems
    LDA TRMXL                   ; (as the last gem's; none made: its slot full anyway)
    STA LMQXL
    LDA TRMXH
    STA LMQXH
    LDA TRMYL
    STA LMQYL
    LDA TRMYH
    STA LMQYH
    LDA #IKPASTE
    STA LMQK
    LDA #SH_IMMAKE
    JMP th_call
IKPASTE    = 23

ex_inh:                         ; A a solid's cell: Z set if its destroy event calls oSolid's
    AND #31                     ;   (oBrick, oBrickSmooth, a shop's oSolid in ice)
    CMP #GK_BRICK
    BEQ exi_r
    CMP #GK_SMOOTH
    BEQ exi_r
    CMP #GK_ICE
exi_r:
    RTS

ex_spk:                         ; spikes in the cell (column Y, row X) go
    JSR s4_mgrl               ; PTR = row X of the solids' grid (A: its high byte)
    STA PTR+1
    LDA (PTR),Y
    AND #31
    CMP #GK_SPIKES
    BNE exk_r
    LDA #0
    STA (PTR),Y
    JSR s4_lmr                ; (the logic map: no spikes)
    LDA (PTR),Y
    AND #$CF
    STA (PTR),Y
    STY CFX
    STX CFY
    JMP cell_fix
exk_r:
    RTS

ex_ovh:                         ; row A, column EXQ: its overhang goes (drawn again)
    STA CFY
    TAX
    JSR s4_mgrl               ; PTR = row X of the solids' grid (A: its high byte)
    CLC
    ADC #$0A
    JSR s4_cell               ; the grid's cell at column EXQ
    AND #$60
    BEQ exo_n
    LDA (PTR),Y
    AND #$9F
    STA (PTR),Y
    STY CFX
    JSR cell_fix
    LDA #1
    STA EXCHG
exo_n:
    RTS

; ---- a gold brick's gold (oBrick's destroy event): 3 chunks; each at (x + 8 + rand(0,4) -
; rand(0,4), y + 8 + the same), xVel rand(0,3) - rand(0,3), yVel rand(2,4) ----
ex_gold3:
    LDA #3
    STA EXN
exg3_l:
    LDA #TK_CHUNK
    JSR ex_gold
    DEC EXN
    BNE exg3_l
    RTS
ex_gold:                        ; one piece of kind A at cell (EXQ, EXR)
    STA TRMK
    LDA #0
    STA TRMXH
    STA TRMYH
    LDA EXQ                     ; x + 8
    ASL A
    ROL TRMXH
    ASL A
    ROL TRMXH
    ASL A
    ROL TRMXH
    ASL A
    ROL TRMXH
    ORA #8
    STA TRMXL
    LDA EXR
    ASL A
    ROL TRMYH
    ASL A
    ROL TRMYH
    ASL A
    ROL TRMYH
    ASL A
    ROL TRMYH
    ORA #8
    STA TRMYL
    JSR exg_d4                  ; + rand(0,4) - rand(0,4)
    CLC
    ADC TRMXL
    STA TRMXL
    TYA
    ADC TRMXH
    STA TRMXH
    JSR exg_d4
    CLC
    ADC TRMYL
    STA TRMYL
    TYA
    ADC TRMYH
    STA TRMYH
    LDA #4                      ; xVel rand(0,3) - rand(0,3)
    JSR lr_rand
    STA TRMVX
    LDA #4
    JSR lr_rand
    STA MT2
    LDA TRMVX
    SEC
    SBC MT2
    STA TRMVX
    LDA #3                      ; yVel rand(2,4)
    JSR lr_rand
    CLC
    ADC #2
    STA TRMVY
    LDA #SH_TRMAKE
    JMP th_call
exg_d4:                         ; rand(0,4) - rand(0,4): A low, Y its sign ($00/$FF)
    LDA #5
    JSR lr_rand
    STA MT2
    LDA #5
    JSR lr_rand
    STA MT3
    LDA MT2
    SEC
    SBC MT3
    LDY #0
    BCS exg_p
    LDY #$FF
exg_p:
    RTS

ex_rubp:                        ; a push block's (EXI) rubble
    LDA #GK_PUSH
    STA EXT
ex_rub:                         ; a solid's (EXQ, EXR, its kind EXT): 12 numbers, some of its
    LDA #AREA_RUB               ;   pieces made with theirs (bank 1's rub_solid), the rest
    JSR b1_call                 ;   (EXN) stepped over
    LDA EXN
    BNE ex_burn
    RTS
ex_burn:                        ; A numbers from the level stream (what the cart doesn't make):
    STA EXN                     ;   the stream stepped for all but the last (lr_rand's
    DEC EXN                     ;   range only for the last, as before)
    BEQ exbn_last
exbn_l:
    LSR LRNH
    ROR LRNL
    BCC exbn_n
    LDA LRNH
    EOR #$B4
    STA LRNH
exbn_n:
    DEC EXN
    BNE exbn_l
exbn_last:
    LDA #9
    JMP lr_rand

; ---- push blocks in it: their rubble (12 numbers), gone ----
ex_pblocks:
    LDX #0
epb_l:
    CPX NBK
    BCC epb_one
    CLC
epb_r:
    RTS
epb_one:
    STX EXI
    LDA BKXL,X
    STA OB0L
    CLC
    ADC #15
    STA OB1L
    LDA BKXH,X
    STA OB0H
    ADC #0
    STA OB1H
    LDA BKYL,X
    STA OC0L
    CLC
    ADC #15
    STA OC1L
    LDA BKYH,X
    STA OC0H
    ADC #0
    STA OC1H
    JSR ex_meet
    BCC epb_n
    LDA BLCOL                   ; (the mattock's point: only whether one is there: carry set)
    CMP #5
    BEQ epb_r
    JSR ex_rubp
    LDX EXI                     ; gone: the ones after it down a place
epb_sh:
    INX
    CPX NBK
    BCS epb_cut
    JSR s4_bkdn               ; push block X moved one place down the list
    JMP epb_sh
epb_cut:
    DEC NBK
    LDA #1
    STA EXCHG
    LDA BLCOL                   ; (the mattock: the first only)
    BNE epb_mt
    LDX EXI
    JMP epb_l
epb_mt:
    LDA #4
    STA BLCOL
    RTS
epb_n:
    LDX EXI
    INX
    JMP epb_l

ex_anger:                       ; (bank 4's sk_anger, A why; the blast's registers kept)
    PHA
    TXA
    PHA
    TYA
    PHA
    TSX
    LDA $0103,X
    TAX
    LDA #69
    JSR dm_call
    PLA
    TAY
    PLA
    TAX
    PLA
    RTS

tt_gone:                        ; the trap at (EXQ, EXR) destroyed: if it hasn't fired, its
    LDX #0                      ;   arrow at (x + 8, y + 8), still
ttg_l:
    CPX TTN
    BCC ttg_one
    RTS
ttg_one:
    LDA TTC,X
    CMP EXQ
    BNE ttg_n
    LDA TTR,X
    CMP EXR
    BNE ttg_n
    LDA TTF,X
    AND #$40
    BNE ttg_r
    LDA TTF,X
    ORA #$40
    STA TTF,X
    STX TTI
    JSR en_new
    BCS ttg_r
    LDY TTI
    LDA #ET_ARROW
    STA ETYP,X
    LDA TTC,Y                   ; the slot: x + 8 - 4, y + 8 - 4
    STA MT0
    LDA #0
    STA MT1
    STX ARI
    JSR tt_x16
    LDX ARI
    LDY TTI
    LDA MT0
    CLC
    ADC #4
    STA EXL,X
    LDA MT1
    ADC #0
    STA EXH,X
    LDA TTYL,Y
    CLC
    ADC #4
    STA EYL,X
    LDA TTYH,Y
    ADC #0
    STA EYH,X
    JMP ar_new
ttg_n:
    INX
    JMP ttg_l
ttg_r:
    RTS

ar_new:                        ; slot X: a new arrow (its speeds set): new this step,
    LDA #$FF                    ;   active (makeActive), drawn pointing right till its
    STA ESTRT,X                 ;   first step
    LDA BLCOL                   ; (the mattock's dig, 4: after the steps, so no wait)
    CMP #4
    BEQ arn_m
    LDA #$80
    BNE arn_s
arn_m:
    LDA #0
arn_s:
    STA ESTAT,X
    LDA #1
    STA EACT,X
    LDA ARGLO
    STA EN0GLO,X
    LDA #ARPW0
    STA EN0PW,X
    LDA #ARPG0
    STA EN0PG,X
    INC NITEM
    RTS
ex_meet:
    LDA EXA1L                   ; ob0 <= ex1
    CMP OB0L
    LDA EXA1H
    SBC OB0H
    BMI exm_no
    LDA OB1L                    ; ex0 <= ob1
    CMP EXA0L
    LDA OB1H
    SBC EXA0H
    BMI exm_no
    LDA EYA1L
    CMP OC0L
    LDA EYA1H
    SBC OC0H
    BMI exm_no
    LDA OC1L
    CMP EYA0L
    LDA OC1H
    SBC EYA0H
    BMI exm_no
    SEC
    RTS
exm_no:
    CLC
    RTS

ECXS       = $4F40
SGN        = $4F60
NCAVE      = $4FB1
NGSP       = $4FBB
NWEB       = $4FBF
; ==== the level's start (from bank 1, O12; the w4_ helpers copy bank 1's wb_) ====
en_einit:                       ; a level's start: the cavemen's hp, flags, xVel's run
    JSR fl_init
    JSR wb_init
    JSR xm_build                ; GSOL's chunk masks
    LDA #0
    STA SGN
    STA NCAVE
    STA NGSP
    STA NSCAR
    STA TRNL
    LDA #1                      ; the level's treasures: any loose (src/things.asm)
    STA TRCHK
    LDA #108                    ; what is in the bricks, with spectacles or the eye
    JSR b0_call
    LDA #48                     ; made in play: ranked after the level's (48 at most)
    STA TRNR
    LDX #0
eei_l:
    CPX NEN
    BCS eei_r
    LDA ETYP,X
    CMP #ET_SCAR
    BNE eei_gs
    STX EK                      ; a scarab: counter rand(10,30) from its stream (the
    JSR s4_cnt                ; original's create event drew it from the level's), speeds 0 in 8.16
    LDA #0
    STA ECFL,X
    STA ECYL,X
    STA ECYH,X
    INC NSCAR
    JMP eei_n
eei_gs:
    CMP #ET_GSPH
    BNE eei_cv
    LDA #10
    STA EHP,X
    INC NGSP
    JMP eei_n
eei_cv:
    CMP #ET_SHOP                ; the shopkeeper (bank 3)
    BNE eei_cv2
    LDA #42
    JSR dm_call
    JMP eei_n
eei_cv2:
    CMP #ET_CAVE
    BNE eei_n
    LDA #3
    STA EHP,X
    LDA #0
    STA ECYL,X
    STA ECYH,X
    LDA #64
    STA ECFL,X
    LDA #25                     ; xVel 2.5 (its create event)
    STA ECXS,X
    INC NCAVE
eei_n:
    INX
    JMP eei_l
eei_r:
    LDA SKCRIME                 ; a murderer or a thief: the shop's goods free
    BEQ eei_rr
    LDA #SH_IMFREE
    JMP th_call
eei_rr:
    RTS

wb_init:                        ; every web on the grid: its cell's bit 64 (and its row
    LDX #28                     ;   pair's WRP bit 0)
    LDA #0
wbi_z:
    DEX
    STA WRP,X
    BNE wbi_z
    STA NWEB
    STA NWB
    STA NWBW
    STA PINW
    JSR w4_first
    BEQ wbi_r
wbi_l:
    JSR w4_is
    BNE wbi_n
    INC NWEB
    JSR w4_cell
    TXA
    LSR A
    TAX
    LDA WRP,X
    ORA #1
    STA WRP,X
    LDA (PTR3),Y
    ORA #64
    STA (PTR3),Y
wbi_n:
    JSR w4_next
    BNE wbi_l
wbi_r:
    RTS

w4_first:                       ; PTR2 = the things (GOFF), EXN their count: Z set if none
    JSR s4_goff               ; PTR2 = the things
    LDA GNOFF
    STA EXN
    RTS
w4_next:                        ; the next thing: Z set past the last
    LDA PTR2
    CLC
    ADC #6
    STA PTR2
    BCC wbn_c
    INC PTR2+1
wbn_c:
    DEC EXN
    RTS
w4_is:                          ; (PTR2) a web on the grid: Z set
    LDY #0
    LDA (PTR2),Y
    CMP #GO_WEB
    BNE wbs_r
    LDY #4
    LDA (PTR2),Y
    INY
    ORA (PTR2),Y
    AND #15
wbs_r:
    RTS
w4_cell:                        ; (PTR2)'s cell: PTR3 its logic map row, Y its column
    LDY #3
    LDA (PTR2),Y
    TAX
    LDA LMROWLO,X
    STA PTR3
    LDA LMROWHI,X
    STA PTR3+1
    LDY #2
    LDA (PTR2),Y
    TAY
    RTS
; ==== the player's burning flame (from bank 1, O12) ====
pl_burnf:                       ; burning: a flame at (x - 8 + rand(4,12), y - 8 + ...)
    LDA #9                      ;   (x's number first: the level stream's)
    JSR lr_rand
    CLC
    ADC PXL
    STA DZSXL
    LDA PXH
    ADC #0
    STA DZSXH
    LDA DZSXL
    SEC
    SBC #4
    STA DZSXL
    BCS plf_x
    DEC DZSXH
plf_x:
    LDA #9
    JSR lr_rand
    CLC
    ADC PYL
    STA DZSYL
    LDA PYH
    ADC #0
    STA DZSYH
    LDA DZSYL
    SEC
    SBC #4
    STA DZSYL
    BCS plf_y
    DEC DZSYH
plf_y:
    LDA #DZ_BURN
dz_one:                         ; one particle of kind A (dz_one1: DZSK) at DZSX, DZSY
    STA DZSK
dz_one1:
    LDA #1
    STA DZSN
    JMP dz_spawn

; ==== a bomb goes (from bank 1, O12) ====
bomb_blow:
    LDA EXL,X                   ; the bomb's middle - 24 = its slot (x - 4) - 20
    SEC
    SBC #20
    STA OB0L
    LDA EXH,X
    SBC #0
    STA OB0H
    LDA EYL,X
    SEC
    SBC #20
    STA OC0L
    LDA EYH,X
    SBC #0
    STA OC0H
    LDA #ET_NONE
    STA ETYP,X
    STX EXI
    JSR en_new
    BCS bb_r
    LDA #SN_EXPLOSION               ; (sound)
    JSR sfx_req
    LDA SHAKE                   ; its create: scrShake(5)
    CMP #5
    BCS bb_sk
    LDA #5
    STA SHAKE
bb_sk:
    LDA #ET_EXPL
    STA ETYP,X
    STA EXPF
    LDA #1                      ; active at once (a new instance is: the player's step
    STA EACT,X                  ;   meets it before this step's activation pass)
    LDA OB0L
    STA EXL,X
    LDA OB0H
    STA EXH,X
    LDA OC0L
    STA EYL,X
    LDA OC0H
    STA EYH,X
    LDA #24                     ; scrCreateFlame(x, y, 3): the bomb's middle, the
    TAY                         ;   explosion's slot + 24 (particles: bank 4)
    JSR dz_at
    LDA #DZ_FLAME
    STA DZSK
    LDA #3
    STA DZSN
    JSR dz_spawn
    LDX EXI
    RTS
bb_r:
    DEC NITEM
    LDX EXI
    RTS

; ==== the player in an explosion (from bank 1, O12; exl_abs and ex_one_box copied) ====
; ---- line 1887 (AREA_BLAST, from the player's step): in an explosion's box (the
; player's x - 8 .. x + 8 by y - 8 .. y + 8): life - 10, thrown from the nearest
; (rand(4,6) away, yVel -6), stunned for 100 ----
ex_player:
    LDA NITEM
    BNE epl_go
    RTS
epl_go:
    LDA PXL                     ; the player's box
    SEC
    SBC #8
    STA OB0L
    LDA PXH
    SBC #0
    STA OB0H
    LDA PXL
    CLC
    ADC #8
    STA OB1L
    LDA PXH
    ADC #0
    STA OB1H
    LDA PYL
    SEC
    SBC #8
    STA OC0L
    LDA PYH
    SBC #0
    STA OC0H
    LDA PYL
    CLC
    ADC #8
    STA OC1L
    LDA PYH
    ADC #0
    STA OC1H
    LDA #0
    STA EXQ
    LDA #$FF                    ; the nearest so far: none
    STA EXI
    STA TRDL
    STA TRDH
    LDX #0
exl_l:
    CPX NEN
    BCC mfb_008
    JMP exl_end
mfb_008:
    STX EK
    LDA ETYP,X
    CMP #ET_EXPL
    BEQ mfb_009
    JMP exl_n
mfb_009:
    LDA EACT,X
    BNE mfb_010
    JMP exl_n
mfb_010:
    JSR ex_one_box
    JSR ex_meet
    BCC exl_d
    LDA #0                      ; met
    STA EXQ
    INC EXQ
exl_d:
    JSR s4_exl                ; its distance: dx, dy from its middle (to 159 each)
    ADC #24
    JSR s4_mtx                ; MT = A and slot X's x's high byte
    LDA PXL
    JSR s4_mtm                ; MT0 = A - MT0
    LDA PXH
    SBC MT1
    JSR exl_abs
    STA TRSL
    TAY
    LDA SQL,Y
    STA TRDX
    LDA SQH,Y
    STA TRDY
    LDA EYL,X
    CLC
    ADC #24
    JSR s4_mty                ; MT = A and slot X's y's high byte
    LDA PYL
    JSR s4_mtm                ; MT0 = A - MT0
    LDA PYH
    SBC MT1
    JSR exl_abs
    TAY
    LDA SQL,Y
    CLC
    ADC TRDX
    STA TRDX
    LDA SQH,Y
    ADC TRDY
    STA TRDY
    LDA TRDX
    CMP TRDL
    LDA TRDY
    SBC TRDH
    BCS exl_n
    LDA TRDX
    STA TRDL
    LDA TRDY
    STA TRDH
    STX EXI
exl_n:
    LDX EK
    INX
    JMP exl_l
exl_end:
    LDA EXQ                     ; none met
    CMP #1
    BNE exl_r
    LDA #0
    STA EXQ
    LDA #SN_HURT               ; (sound)
    JSR sfx_req
    LDA PLIFE                   ; life - 10
    SEC
    SBC #10
    STA PLIFE
    BEQ exl_nc                  ; (the original counts it if he lives)
    BMI exl_nc
    LDY #SX_EXPL
    JSR st_inc
exl_nc:
    LDA #3                      ; thrown: rand(4,6), away from the nearest
    JSR lr_rand
    CLC
    ADC #4
    STA MT0
    LDA #0
    STA XVL
    LDX EXI                     ; its x (slot + 24) < the player's: right
    LDA EXL,X
    CLC
    ADC #24
    STA MT1
    LDA EXH,X
    ADC #0
    STA MT2
    LDA MT1
    CMP PXL
    LDA MT2
    SBC PXH
    BMI exl_right
    LDA #0
    SEC
    SBC MT0
    STA XVH
    JMP exl_y
exl_right:
    LDA MT0
    STA XVH
exl_y:
    LDA #0
    STA YVL
    LDA #$FA                    ; yVel -6
    STA YVH
    LDA #1
    STA STUNNED
    LDA #100
    STA STUNT
    LDA #50                     ; burning = 50
    STA BURN
exl_r:
    LDA #0
    STA EXQ
    RTS
exl_abs:                        ; |A:MT0| to 159 (N: A's; MT1 lost)
    BPL exla_p
    STA MT1
    LDA #0
    JSR s4_mtm                ; MT0 = A - MT0
    LDA #0
    SBC MT1
exla_p:
    BNE exla_big
    LDA MT0
    CMP #160
    BCC exla_r
exla_big:
    LDA #159
exla_r:
    RTS
ex_one_box:                     ; slot EK's box into EXA0..EYA1
    LDX EK
    LDA EXL,X
    STA EXA0L
    CLC
    ADC #47
    STA EXA1L
    LDA EXH,X
    STA EXA0H
    ADC #0
    STA EXA1H
    LDA EYL,X
    CLC
    ADC #2
    STA EYA0L
    LDA EYH,X
    ADC #0
    STA EYA0H
    LDA EYL,X
    CLC
    ADC #45
    STA EYA1L
    LDA EYH,X
    ADC #0
    STA EYA1H
    RTS


; (from the fixed bank: only this bank calls it)
; ---- rand(1, n) == 1, from the slot's stream: carry CLEAR if s < A:Y = ceil(65536 / n)
; (the snake's 1 in 100: 656; the spider's 1 in 4: 16384) ----

; ==========================================================================
; The boulder (G3; oBoulder, an oMovingSolid): slot type 58, its slot x, y the boulder's
; less 16 (origin 16, 16). Its speeds signed 8.16 as the scarab's: xVel EVXH.EVXL.ECYL,
; yVel EVYH.EVYL.ECYH (scr_steps: n = round(65536 / F)). ESPR bounced; EFACE its look (0
; sBoulder, 1 sBoulderRotateR, 2 sBoulderRotateL); EANL/EANH its image_index (8.8, the
; frames 0-3: RotateL is RotateR backwards, sBoulder RotateR's frame 0). BLS its slot + 1.
; ==========================================================================
BL_RIGHT   = 1
BLT        = $4F1F            ; (a temporary: SCK, the scarab's; never at once)
BL_LEFT    = 2

; ---- its collision with oSolid (after every step): the solids its box (the slot ..
; + 31) meets, in GSOL's order (ex_gsol with BLCOL: bl_one each) ----
bl_col:
    LDA EK
    PHA
    LDX BLS
    DEX
    STX EK
    JSR en_load
    LDA EXCL                    ; its cells: x / 16 .. (x + 31) / 16, y alike
    STA MT0
    LDA EXCH
    BPL blc_x0
    JMP blc_r
blc_x0:
    JSR ex_div16
    STA EXCX0
    LDA EXCL
    CLC
    ADC #31
    STA MT0
    LDA EXCH
    ADC #0
    JSR ex_div16
    STA EXCX1
    LDA EYCL
    STA MT0
    LDA EYCH
    BPL blc_y0
    BMI blc_r
blc_y0:
    JSR ex_div16
    STA EXCY0
    LDA EYCL
    CLC
    ADC #31
    STA MT0
    LDA EYCH
    ADC #0
    JSR ex_div16
    STA EXCY1
    LDX EK                      ; (its y as the pass begins: EAL0/EAL1, unused by it
    LDA EYCL                    ;   here; the push blocks meet that box, as each
    STA EAL0,X                  ;   collision pass takes its box once)
    LDA EYCH
    STA EAL1,X
    LDA #1
    STA BLCOL
    LDA #0
    STA EXCHG
    JSR ex_gsol
    LDA #0
    STA BLCOL
    JSR bl_pblk                 ; then the push blocks (the blast's order)
    LDX EK
    LDA #0
    STA EAL0,X
    STA EAL1,X
    JSR en_store
    LDA EXCHG                   ; the terrain changed: the caches (as after a blast)
    BEQ blc_r
    LDA #108                    ; (what was in a brick now gone: bank 0's br_look)
    JSR b0_call
    INC ENVG
    LDA #$FF
    STA NBCX
    LDX #15
    LDA #0
blc_b:
    STA BREST,X
    DEX
    BPL blc_b
blc_r:
    PLA
    STA EK
    RTS

; ---- the push blocks its box meets (inclusive: the block x .. x + 15, the boulder's
; slot .. + 31), each as one solid, not invincible; one destroyed: the next in its place ----
bl_pblk:
    LDX #0
blp_l:
    CPX NBK
    BCC blp_one
    RTS
blp_one:
    STX EXI
    LDA EXCL                    ; x <= slot x + 31
    CLC
    ADC #31
    STA MT0
    LDA EXCH
    JSR s4_mt1c               ; MT1 = A and the carry; A = MT0
    CMP BKXL,X
    LDA MT1
    SBC BKXH,X
    BMI blp_n
    LDA BKXL,X                  ; slot x <= x + 15
    CLC
    ADC #15
    STA MT0
    LDA BKXH,X
    JSR s4_mt1c               ; MT1 = A and the carry; A = MT0
    CMP EXCL
    LDA MT1
    SBC EXCH
    BMI blp_n
    LDY EK                      ; y alike (its y as the pass began)
    LDA EAL0,Y
    CLC
    ADC #31
    STA MT0
    LDA EAL1,Y
    JSR s4_mt1c               ; MT1 = A and the carry; A = MT0
    CMP BKYL,X
    LDA MT1
    SBC BKYH,X
    BMI blp_n
    LDA BKYL,X
    CLC
    ADC #15
    STA MT0
    LDA BKYH,X
    JSR s4_mt1c               ; MT1 = A and the carry; A = MT0
    CMP EAL0,Y
    LDA MT1
    SBC EAL1,Y
    BMI blp_n
    LDA NBK
    PHA
    JSR blp_hit
    PLA
    CMP NBK
    BEQ blp_n
    LDX EXI                     ; (gone: the next one is in its place)
    JMP blp_l
blp_n:
    LDX EXI
    INX
    JMP blp_l
blp_hit:                        ; block EXI: bl_one2's rule, not invincible
    JSR scr_ldx
    LDA SCVH
    BPL blph_p
    JSR scr_neg
blph_p:
    LDA SCVH
    BNE blph_f
    JMP blo_half
blph_f:
    LDX EXI                     ; low (other.y > y + 13: the block's y > the slot + 29):
    LDA EYCL                    ;   y - 1
    CLC
    ADC #29
    JSR s4_myc                ; MT = A and EYC's high byte
    LDA MT0
    CMP BKYL,X
    LDA MT1
    SBC BKYH,X
    BCS blph_b
    LDA EYCL
    BNE blph_u
    DEC EYCH
blph_u:
    DEC EYCL
    JMP blo_slow
blph_b:
    LDA BKXL,X                  ; destroyed: the spikes at x + 8, y - 1 (their box rows
    CLC                         ;   3-15 of the cell) first
    ADC #8
    STA MT0
    LDA BKXH,X
    ADC #0
    JSR ex_div16
    STA MT2
    LDA BKYL,X
    SEC
    SBC #1
    STA MT0
    LDA BKYH,X
    SBC #0
    BMI blph_ns
    PHA
    LDA MT0
    AND #15
    CMP #3
    PLA
    BCC blph_ns
    JSR ex_div16
    TAX
    LDY MT2
    JSR ex_spk
blph_ns:
    JSR ex_rubp                 ; its rubble (12 numbers)
    LDX EXI                     ; gone: the ones after it down a place
blph_sh:
    INX
    CPX NBK
    BCS blph_cut
    JSR s4_bkdn               ; push block X moved one place down the list
    JMP blph_sh
blph_cut:
    DEC NBK
    LDA #1
    STA EXCHG
    LDA #SN_CRUNCH
    JSR sfx_req
    JMP blo_slow

; ---- the mattock's hit at its Animation End: a solid at its (x, y), or at (x, y + 9): the
; first solid made that its box meets there (instance_place), not invincible, destroyed as
; a blast's: carry set. BLCOL for ex_gsol and ex_pblocks: 2 none met yet, 3 one that
; stays, 4 one gone; 5 only looking for a block ----
mt_dig:
    LDX #0                      ; its x: the player's + 16 (WFRONT odd), or - 16; its y
    LDA WFRONT
    LSR A
    LDA #16
    BCS mtd_r
    DEX
    LDA #$F0
mtd_r:
    CLC
    ADC PXL
    STA EXA0L
    STA EXA1L
    TXA
    ADC PXH
    STA EXA0H
    STA EXA1H
    LDA PYL
    STA EYA0L
    STA EYA1L
    LDA PYH
    STA EYA0H
    STA EYA1H
    JSR mt_pt
    BCS mtd_box
    LDA EYA0L
    ADC #9
    STA EYA0L
    STA EYA1L
    LDA EYA0H
    ADC #0
    STA EYA0H
    STA EYA1H
    JSR mt_pt
    BCS mtd_box
    RTS
mtd_box:                        ; the box there: x - 8 .. x + 2 (left: x - 3 .. x + 7), y - 6 ..
    LDA WFRONT                  ;   y + 7
    LSR A
    LDA #8
    BCS mtd_b
    LDA #3
mtd_b:
    STA MT0
    LDA EXA0L
    SEC
    SBC MT0
    STA EXA0L
    LDA EXA0H
    SBC #0
    STA EXA0H
    LDA EXA0L
    CLC
    ADC #10
    STA EXA1L
    LDA EXA0H
    ADC #0
    STA EXA1H
    LDA EYA0L
    SEC
    SBC #6
    STA EYA0L
    LDA EYA0H
    SBC #0
    STA EYA0H
    LDA EYA0L
    CLC
    ADC #13
    STA EYA1L
    LDA EYA0H
    ADC #0
    STA EYA1H
    LDA #2
    STA BLCOL
    JSR ex_cells
    JSR ex_gsol                 ; (bl_one2's mt_one for each)
    LDA BLCOL
    CMP #2
    BNE mtd_e
    JSR ex_pblocks              ; (none: a push block)
mtd_e:
    LDA BLCOL
    CMP #4                      ; (one gone: carry set)
    LDA #0
    STA BLCOL
    RTS
mt_one:                         ; the solid at (EXQ, EXR): the first only
    CMP #2
    BNE mto_r
    JSR s4_mgr2               ; PTR = row X of the solids' grid (A: its high byte)
    STA PTR+1
    LDA #4
    STA BLCOL
    LDY EXQ
    LDA (PTR),Y                 ; invincible: stays
    AND #1
    BEQ mto_go
    DEC BLCOL
mto_r:
    RTS
mto_go:
    JMP ex_solid
mt_pt:                          ; a solid at the point (EXA0, EYA0)? carry set
    JSR ex_cells
    LDX EXCY0
    CPX #LH
    BCS mtp_n
    LDY EXCX0
    CPY #LW
    BCS mtp_n
    JSR s4_lmr                ; PTR = the map's row X
    LDA (PTR),Y
    LSR A
    BCS mtp_r
    LDA #5
    STA BLCOL
    JSR ex_pblocks
    LDA #0
    STA BLCOL
mtp_r:
    RTS
mtp_n:
    CLC
    RTS

; ---- one solid it meets (ex_gsol's: its cell EXQ, EXR; its GSOL entry EXSL/EXSH) ----
bl_one:                         ; (MT2/MT3: ex_gsol's loop count, kept)
    LDA MT2
    PHA
    LDA MT3
    PHA
    JSR bl_one2
    PLA
    STA MT3
    PLA
    STA MT2
    RTS
bl_one2:
    LDA BLCOL
    CMP #1
    BNE mt_one
    JSR s4_mgr2
                              ; invincible, or |xVel| < 1: xVel * -0.5 PTR = row X of the solids'
                              ;   grid (A: its high byte)
    JSR s4_cell               ; the grid's cell at column EXQ
    AND #1
    BNE blo_half
    JSR scr_ldx
    LDA SCVH
    BPL blo_p
    JSR scr_neg
blo_p:
    LDA SCVH
    BNE blo_fast
blo_half:
    JSR scr_ldx
    LDA SCVH                    ; (/ 2, signed)
    CMP #$80
    ROR SCVH
    ROR SCVM
    ROR SCVL
    JSR scr_neg
    JMP scr_stx
blo_fast:
    LDA EXR                     ; low (other.y > y + 13: 16 row > the slot + 29): y - 1
    STA MT0
    LDA #0
    ASL MT0
    ROL A
    ASL MT0
    ROL A
    ASL MT0
    ROL A
    ASL MT0
    ROL A
    STA MT1
    LDA EYCL
    CLC
    ADC #29
    STA MT2
    LDA EYCH
    ADC #0
    STA MT3
    LDA MT2
    CMP MT0
    LDA MT3
    SBC MT1
    BCS blo_brk
    LDA EYCL
    BNE blo_up1
    DEC EYCH
blo_up1:
    DEC EYCL
    JMP blo_slow
blo_brk:
    LDA EXQ                     ; destroyed (oSolid's destroy, as a blast's: ex_solid),
    PHA                         ;   sndCrunch
    LDA EXR
    PHA
    JSR ex_solid
    PLA
    STA EXR
    PLA
    STA EXQ
    LDA #SN_CRUNCH
    JSR sfx_req
blo_slow:
    JSR scr_ldx                 ; xVel 0.1 nearer 0 ($199A); |xVel| < 1: 0
    LDA SCVH
    BMI blo_sn
    LDA SCVL
    SEC
    SBC #$9A
    STA SCVL
    LDA SCVM
    SBC #$19
    STA SCVM
    LDA SCVH
    SBC #0
    STA SCVH
    JMP blo_sz
blo_sn:
    LDA SCVL
    CLC
    ADC #$9A
    STA SCVL
    LDA SCVM
    ADC #$19
    STA SCVM
    LDA SCVH
    ADC #0
    STA SCVH
blo_sz:
    LDA SCVH                    ; (|.| < 1: the high byte 0, or $FF with the rest not 0)
    BEQ blo_z
    CMP #$FF
    BNE blo_st
    LDA SCVM
    ORA SCVL
    BEQ blo_st
blo_z:
    LDA #0
    JSR s4_scv                ; SCV = A
blo_st:
    JMP scr_stx

; ---- R7: runs of instructions that stood in several places (build/harness/patch_r7.py). Each
; leaves A, X, Y and the flags as the run did ----
s4_mgrl:                      ; PTR = row X of the solids' grid (A: its high byte)
    LDA MGRL,X
    STA PTR
    LDA MGRH,X
    RTS
s4_ttyh:                      ; ET = A and the trigger's y's high byte
    STA ET0
    LDA TTYH,X
    ADC #0
    STA ET1
    RTS
s4_mtx:                       ; MT = A and slot X's x's high byte
    STA MT0
    LDA EXH,X
    ADC #0
    STA MT1
    RTS
s4_mty:                       ; MT = A and slot X's y's high byte
    STA MT0
    LDA EYH,X
    ADC #0
    STA MT1
    RTS
s4_bkdn:                      ; push block X moved one place down the list
    LDA BKXL,X
    STA BKXL-1,X
    LDA BKXH,X
    STA BKXH-1,X
    LDA BKYL,X
    STA BKYL-1,X
    LDA BKYH,X
    STA BKYH-1,X
    LDA BKV,X
    STA BKV-1,X
    RTS
s4_cell:                      ; the grid's cell at column EXQ
    STA PTR+1
    LDY EXQ
    LDA (PTR),Y
    RTS
s4_gsol:                      ; PTR2 = the solids, A their count
    LDA #<GSOL
    STA PTR2
    LDA #>GSOL
    STA PTR2+1
    LDA GNSOL
    RTS
s4_scr:                       ; slot EK's x / 2 to SX, A its y
    LDX EK
    LDA EXH,X
    LSR A
    STA SXH
    LDA EXL,X
    ROR A
    STA SXL
    LDA EYL,X
    RTS
s4_gsdie:                     ; the giant spider's end
    JSR gs_drops
    LDX EK
    LDA #KC_GIANTSPIDERS
    JSR kc_kill
    JMP dz_gsbleed
s4_lmr:                       ; PTR = the map's row X
    LDA LMROWLO,X
    STA PTR
    LDA LMROWHI,X
    STA PTR+1
    RTS
s4_dzx:                       ; the particle's x = EXC + A
    CLC
    ADC EXCL
    STA DZSXL
    LDA EXCH
    ADC #0
    STA DZSXH
    RTS
s4_dzy:                       ; the particle's y = EYC + A
    CLC
    ADC EYCL
    STA DZSYL
    LDA EYCH
    ADC #0
    STA DZSYH
    RTS
s4_cnt:                       ; slot EK's count 10 .. 30
    LDA #21
    JSR en_rand
    CLC
    ADC #10
    LDX EK
    STA ECNT,X
    RTS
s4_goff:                      ; PTR2 = the things
    LDA #<GOFF
    STA PTR2
    LDA #>GOFF
    STA PTR2+1
    RTS
s4_hp0:                       ; slot EK's life 0
    LDX EK
    LDA #0
    STA EHP,X
    RTS
s4_vx0:                       ; slot X's xVel 0 (A 0)
    LDA #0
    STA EVXL,X
    STA EVXH,X
    RTS
s4_lvpe:                      ; LVPE's bit 0 set
    LDA LVPE
    ORA #1
    STA LVPE
    RTS
s4_bk15:                      ; push block X on a cell? (Z)
    LDA BKXL,X
    ORA BKYL,X
    AND #15
    RTS

; ---- R9: more runs that stood in several places (build/harness/patch_r9.py). Each leaves A, X, Y
; and the flags as the run did ----
s4_myc:                       ; MT = A and EYC's high byte
    STA MT0
    LDA EYCH
    ADC #0
    STA MT1
    RTS
s4_scq:                       ; SCQ x 2 and the carry
    ROL SCQ1
    ROL SCQ2
    ROL SCQ3
    ROL SCQ4
    RTS
s4_blq:                       ; BLQ against MT2, ET1
    SBC #0
    STA BLQ2
    LDA BLQ1
    CMP MT2
    LDA BLQ2
    SBC ET1
    RTS
s4_blm:                       ; MT against BLQ
    ADC #0
    STA BLQ2
    LDA MT0
    CMP BLQ1
    LDA MT1
    SBC BLQ2
    RTS
s4_tty1:                      ; ET = the trigger's y + 1
    LDA TTYL,X
    CLC
    ADC #1
    JMP s4_ttyh
s4_mgr2:                      ; the solids' grid's row EXR, its second plane
    LDX EXR
    JSR s4_mgrl
    CLC
    ADC #$0A
    RTS
s4_exl:                       ; A = slot EK's x (low), C clear
    LDX EK
    LDA EXL,X
    CLC
    RTS
s4_mtm:                       ; MT0 = A - MT0
    SEC
    SBC MT0
    STA MT0
    RTS
s4_scv:                       ; SCV = A
    STA SCVH
    STA SCVM
    STA SCVL
    RTS
s4_edx:                       ; the small box's side
    JSR edd_small
    STA QY1L
    JMP edd_y
s4_et8:                       ; A:ET1 / 8
    LSR ET1
    ROR A
    LSR ET1
    ROR A
    LSR ET1
    ROR A
    RTS
s4_et4:                       ; ET x 4
    ASL ET0
    ROL ET1
    ASL ET0
    ROL ET1
    RTS
s4_mt1c:                      ; MT1 = A and the carry; A = MT0
    ADC #0
    STA MT1
    LDA MT0
    RTS
s4_exs:                       ; PTR2 = EXS (Y 0)
    LDA EXSL
    STA PTR2
    LDA EXSH
    STA PTR2+1
    LDY #0
    RTS
